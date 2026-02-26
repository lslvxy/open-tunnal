import Foundation
import Combine
import AppKit
import UserNotifications

// MARK: - TunnelManager (ObservableObject – ViewModel 根)

final class TunnelManager: ObservableObject {
    static let shared = TunnelManager()

    @Published var tunnels: [TunnelConfig] = []
    @Published var logs: [TunnelLogEntry] = []

    private var processes: [UUID: SSHTunnelProcess] = [:]
    private var cancellables = Set<AnyCancellable>()
    private let store = TunnelStore.shared
    private let maxLogEntries = 2000

    private init() {
        tunnels = store.load()
        requestNotificationPermission()
        autoConnectOnLaunch()
    }

    private func autoConnectOnLaunch() {
        // 延迟 0.5s 确保 App 完成初始化后再发起连接
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) { [weak self] in
            guard let self else { return }
            self.tunnels
                .filter { $0.connectOnLaunch }
                .forEach { self.start(id: $0.id) }
        }
    }

    // MARK: - CRUD

    func add(_ config: TunnelConfig) {
        var c = config
        c.status = .disconnected
        tunnels.append(c)
        persist()
    }

    func update(_ config: TunnelConfig) {
        guard let idx = tunnels.firstIndex(where: { $0.id == config.id }) else { return }
        let oldStatus = tunnels[idx].status
        tunnels[idx] = config
        tunnels[idx].status = oldStatus
        processes[config.id]?.update(config: tunnels[idx])
        persist()
    }

    func delete(id: UUID) {
        stop(id: id)
        processes.removeValue(forKey: id)
        tunnels.removeAll { $0.id == id }
        KeychainManager.shared.deletePassword(for: id)
        persist()
    }

    func delete(offsets: IndexSet) {
        let ids = offsets.map { tunnels[$0].id }
        ids.forEach { delete(id: $0) }
    }

    // MARK: - Lifecycle

    func start(id: UUID) {
        guard let idx = tunnels.firstIndex(where: { $0.id == id }) else { return }
        let config = tunnels[idx]
        let proc = processes[id] ?? makeProcess(for: config)
        processes[id] = proc
        proc.start()
    }

    func stop(id: UUID) {
        processes[id]?.stop()
    }

    func toggle(id: UUID) {
        guard let idx = tunnels.firstIndex(where: { $0.id == id }) else { return }
        if tunnels[idx].status.isActive {
            stop(id: id)
        } else {
            start(id: id)
        }
    }

    func startAll() {
        tunnels.forEach { start(id: $0.id) }
    }

    func stopAll() {
        tunnels.forEach { stop(id: $0.id) }
    }

    // MARK: - Process Factory

    private func makeProcess(for config: TunnelConfig) -> SSHTunnelProcess {
        let proc = SSHTunnelProcess(config: config)

        // 订阅状态更新
        proc.statusSubject
            .receive(on: DispatchQueue.main)
            .sink { [weak self] (tunnelID, status) in
                self?.applyStatus(id: tunnelID, status: status)
            }
            .store(in: &cancellables)

        // 订阅日志
        proc.logPublisher
            .receive(on: DispatchQueue.main)
            .sink { [weak self] message in
                self?.appendLog(tunnelID: config.id, name: config.name, message: message)
            }
            .store(in: &cancellables)

        return proc
    }

    private func applyStatus(id: UUID, status: TunnelStatus) {
        guard let idx = tunnels.firstIndex(where: { $0.id == id }) else { return }
        tunnels[idx].status = status

        // 系统通知（连接成功 / 错误）
        switch status {
        case .connected:
            sendNotification(title: "隧道已连接", body: tunnels[idx].name)
        case .error(let msg):
            sendNotification(title: "隧道错误", body: "\(tunnels[idx].name): \(msg)")
        default:
            break
        }
    }

    // MARK: - Logs

    private func appendLog(tunnelID: UUID, name: String, message: String) {
        logs.append(TunnelLogEntry(tunnelID: tunnelID, tunnelName: name, message: message))
        if logs.count > maxLogEntries {
            logs.removeFirst(logs.count - maxLogEntries)
        }
    }

    func clearLogs() { logs.removeAll() }

    func logs(for id: UUID) -> [TunnelLogEntry] {
        logs.filter { $0.tunnelID == id }
    }

    // MARK: - Persist

    private func persist() {
        store.save(tunnels)
    }

    // MARK: - Notifications

    private func requestNotificationPermission() {
        UNUserNotificationCenter.current()
            .requestAuthorization(options: [.alert, .sound]) { _, _ in }
    }

    private func sendNotification(title: String, body: String) {
        let content = UNMutableNotificationContent()
        content.title = title
        content.body = body
        content.sound = .default
        let request = UNNotificationRequest(
            identifier: UUID().uuidString,
            content: content,
            trigger: nil
        )
        UNUserNotificationCenter.current().add(request)
    }

    // MARK: - Export / Import

    func exportTunnels() {
        let panel = NSSavePanel()
        panel.nameFieldStringValue = "OpenTunnel-backup.json"
        panel.allowedContentTypes = [.json]
        panel.begin { [weak self] response in
            guard response == .OK, let url = panel.url, let self else { return }
            let data = (try? JSONEncoder().encode(self.tunnels)) ?? Data()
            try? data.write(to: url, options: .atomic)
        }
    }

    func importTunnels() {
        let panel = NSOpenPanel()
        panel.allowedContentTypes = [.json]
        panel.begin { [weak self] response in
            guard response == .OK, let url = panel.url, let self else { return }
            if let imported = try? self.store.importFrom(url: url) {
                // 跳过已存在的
                let existingIDs = Set(self.tunnels.map(\.id))
                let newOnes = imported.filter { !existingIDs.contains($0.id) }
                self.tunnels.append(contentsOf: newOnes)
                self.persist()
            }
        }
    }
}

// MARK: - Log Entry

struct TunnelLogEntry: Identifiable {
    let id = UUID()
    let tunnelID: UUID
    let tunnelName: String
    let message: String
    let timestamp = Date()
}
