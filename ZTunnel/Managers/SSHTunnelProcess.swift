import Foundation
import Combine

// MARK: - SSH Process Manager
// 每个 TunnelConfig 对应一个 SSHTunnelProcess 实例

final class SSHTunnelProcess {
    let tunnelID: UUID
    private(set) var status: TunnelStatus = .disconnected {
        didSet { statusSubject.send((tunnelID, status)) }
    }

    // 外部可订阅的状态流
    let statusSubject = PassthroughSubject<(UUID, TunnelStatus), Never>()

    private var process: Process?
    private var stdErrPipe: Pipe = Pipe()
    private var reconnectTask: Task<Void, Never>?
    private var tempKeyPath: String?        // temp copy of private key, deleted after use
    private var config: TunnelConfig
    private let logSubject = PassthroughSubject<String, Never>()

    var logPublisher: AnyPublisher<String, Never> {
        logSubject.eraseToAnyPublisher()
    }

    init(config: TunnelConfig) {
        self.config = config
        self.tunnelID = config.id
    }

    // MARK: - Update config (reconnect if active)

    func update(config: TunnelConfig) {
        let wasActive = status.isActive
        self.config = config
        if wasActive {
            stop()
            start()
        }
    }

    // MARK: - Start

    func start() {
        guard !status.isActive else { return }
        status = .connecting
        log("▶ 启动隧道: \(config.name)  \(config.connectionString) → socks5://\(config.bindAddress):\(config.localPort)")
        launchProcess()
    }

    // MARK: - Stop

    func stop() {
        reconnectTask?.cancel()
        reconnectTask = nil
        terminateProcess()
        status = .disconnected
        log("■ 隧道已停止: \(config.name)")
    }

    // MARK: - Private: Launch

    private func launchProcess() {
        let proc = Process()
        proc.executableURL = URL(fileURLWithPath: "/usr/bin/ssh")

        // Build environment: start from current process env so HOME, PATH etc. are inherited
        var env = ProcessInfo.processInfo.environment
        if env["HOME"] == nil {
            env["HOME"] = NSHomeDirectory()
        }

        // Password / keychain auth via SSH_ASKPASS
        if config.authMethod == .password || config.authMethod == .keychain {
            if let pwd = KeychainManager.shared.loadPassword(for: config.id),
               let askpassURL = writeAskpassScript(password: pwd) {
                env["SSH_ASKPASS"] = askpassURL.path
                env["SSH_ASKPASS_REQUIRE"] = "force"
                env["DISPLAY"] = ":0"
            }
        }

        // Private key: copy to an isolated temp file with chmod 600 each launch
        if config.authMethod == .privateKey, !config.privateKeyPath.isEmpty,
           let tmpKey = copyKeyToTemp(originalPath: config.privateKeyPath) {
            proc.arguments = config.buildSSHArguments(privateKeyOverride: tmpKey)
        } else {
            proc.arguments = config.buildSSHArguments()
        }

        proc.environment = env

        // 捕获 stderr
        stdErrPipe = Pipe()
        proc.standardError = stdErrPipe
        proc.standardOutput = Pipe()  // discard stdout

        stdErrPipe.fileHandleForReading.readabilityHandler = { [weak self] handle in
            let data = handle.availableData
            if !data.isEmpty, let line = String(data: data, encoding: .utf8) {
                self?.log("[stderr] \(line.trimmingCharacters(in: .whitespacesAndNewlines))")
            }
        }

        proc.terminationHandler = { [weak self] p in
            DispatchQueue.main.async {
                self?.handleTermination(exitCode: p.terminationStatus)
            }
        }

        do {
            try proc.run()
            process = proc
            // 给 SSH 短暂启动时间后标记为 connected
            DispatchQueue.main.asyncAfter(deadline: .now() + 1.5) { [weak self] in
                guard let self, self.process?.isRunning == true else { return }
                self.status = .connected
                self.log("✓ 隧道已连接: \(self.config.name)")
            }
        } catch {
            status = .error(error.localizedDescription)
            log("✗ 启动失败: \(error.localizedDescription)")
            scheduleReconnectIfNeeded()
        }
    }

    // MARK: - Private: Termination

    private func handleTermination(exitCode: Int32) {
        stdErrPipe.fileHandleForReading.readabilityHandler = nil
        process = nil
        cleanupTempKey()

        guard status != .disconnected else { return }  // 已主动停止

        let msg = "连接中断 (exit \(exitCode))"
        status = .error(msg)
        log("✗ \(msg): \(config.name)")
        scheduleReconnectIfNeeded()
    }

    // MARK: - Private: Reconnect

    private func scheduleReconnectIfNeeded() {
        guard config.autoReconnect, status != .disconnected else { return }
        let delay = config.reconnectDelay
        log("↺ \(delay)s 后自动重连…")
        reconnectTask = Task { [weak self] in
            try? await Task.sleep(nanoseconds: UInt64(delay) * 1_000_000_000)
            guard !Task.isCancelled else { return }
            await MainActor.run { self?.launchProcess() }
        }
    }

    // MARK: - Private: Terminate

    private func terminateProcess() {
        process?.terminate()
        process = nil
        cleanupTempKey()
    }

    private func cleanupTempKey() {
        if let path = tempKeyPath {
            try? FileManager.default.removeItem(atPath: path)
            tempKeyPath = nil
        }
    }

    // MARK: - Log helper

    private func log(_ message: String) {
        let timestamp = DateFormatter.localizedString(from: Date(), dateStyle: .none, timeStyle: .medium)
        logSubject.send("[\(timestamp)] \(message)")
    }

    // MARK: - SSH_ASKPASS helper

    private func writeAskpassScript(password: String) -> URL? {
        let dir = FileManager.default.temporaryDirectory
            .appendingPathComponent("ZTunnel-\(tunnelID.uuidString)")
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        let url = dir.appendingPathComponent("askpass.sh")
        let escaped = password.replacingOccurrences(of: "'", with: "'\\''")
        let script = "#!/bin/sh\necho '\(escaped)'\n"
        guard let data = script.data(using: .utf8),
              (try? data.write(to: url)) != nil else { return nil }
        try? FileManager.default.setAttributes([.posixPermissions: 0o700], ofItemAtPath: url.path)
        return url
    }

    // MARK: - Private key temp copy

    /// Copies the private key to an isolated temp file with strict 600 permissions.
    /// Returns the temp path, or nil if copy fails.
    private func copyKeyToTemp(originalPath: String) -> String? {
        let expanded = (originalPath as NSString).expandingTildeInPath
        guard FileManager.default.fileExists(atPath: expanded) else {
            log("✗ 私钥文件不存在: \(expanded)")
            return nil
        }
        // Use NSTemporaryDirectory() — always writable, no sandbox restriction
        let destPath = (NSTemporaryDirectory() as NSString)
            .appendingPathComponent("ztunnel_key_\(UUID().uuidString)")
        do {
            try? FileManager.default.removeItem(atPath: destPath)
            try FileManager.default.copyItem(atPath: expanded, toPath: destPath)
            try FileManager.default.setAttributes(
                [.posixPermissions: 0o600],
                ofItemAtPath: destPath
            )
            tempKeyPath = destPath
            log("🔑 私钥已复制到临时路径")
            return destPath
        } catch {
            log("✗ 私钥复制失败: \(error.localizedDescription)")
            return nil
        }
    }

}
