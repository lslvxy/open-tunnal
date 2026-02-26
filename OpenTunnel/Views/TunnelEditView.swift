import SwiftUI

enum EditMode {
    case add
    case edit(TunnelConfig)
}

struct TunnelEditView: View {
    let mode: EditMode
    @EnvironmentObject var manager: TunnelManager
    @Environment(\.dismiss) private var dismiss

    // Form state
    @State private var name = ""
    @State private var host = ""
    @State private var port = "22"
    @State private var username = ""
    @State private var authMethod: AuthMethod = .password
    @State private var privateKeyPath = ""
    @State private var password = ""
    @State private var localPort = "1080"
    @State private var bindAddress = "127.0.0.1"
    @State private var proxyJump = ""
    @State private var autoReconnect = true
    @State private var reconnectDelay = "5"
    @State private var serverAliveInterval = "30"
    @State private var serverAliveCountMax = "3"
    @State private var compression = false
    @State private var strictHostKeyChecking = false
    @State private var extraArgs = ""
    @State private var connectOnLaunch = false
    @State private var showValidation = false

    private var editingConfig: TunnelConfig? {
        if case .edit(let c) = mode { return c }
        return nil
    }

    // MARK: - Validation

    private var validationErrors: [String] {
        var errors: [String] = []
        if name.trimmingCharacters(in: .whitespaces).isEmpty { errors.append("名称不能为空") }
        if host.trimmingCharacters(in: .whitespaces).isEmpty { errors.append("主机地址不能为空") }
        if username.trimmingCharacters(in: .whitespaces).isEmpty { errors.append("SSH 用户名不能为空") }
        if Int(port) == nil || Int(port)! < 1 || Int(port)! > 65535 { errors.append("SSH 端口无效 (1–65535)") }
        if Int(localPort) == nil || Int(localPort)! < 1 || Int(localPort)! > 65535 { errors.append("本地端口无效 (1–65535)") }
        return errors
    }

    var body: some View {
        VStack(spacing: 0) {
            // Title bar
            HStack {
                Text(editingConfig == nil ? "添加隧道" : "编辑隧道")
                    .font(.title3).bold()
                Spacer()
                Button("取消") { dismiss() }
                    .keyboardShortcut(.escape)
                Button("保存") { save() }
                    .keyboardShortcut(.return, modifiers: .command)
                    .buttonStyle(.borderedProminent)
                    .disabled(!validationErrors.isEmpty && showValidation)
            }
            .padding()

            Divider()

            // Form
            Form {
                // --- 基本信息 ---
                Section {
                    TextField("例如：公司 VPN 跳板机", text: $name)
                        .textFieldStyle(.roundedBorder)
                }  header: {
                    Label("名称", systemImage: "tag")
                }

                Section {
                    HStack {
                        TextField("主机名或IP", text: $host)
                            .textFieldStyle(.roundedBorder)
                        Text(":")
                        TextField("端口", text: $port)
                            .textFieldStyle(.roundedBorder)
                            .frame(width: 72)
                    }
                    TextField("SSH 用户名", text: $username)
                        .textFieldStyle(.roundedBorder)
                } header: {
                    Label("跳板机", systemImage: "server.rack")
                }

                // --- 认证 ---
                Section {
                    Picker("认证方式", selection: $authMethod) {
                        ForEach(AuthMethod.allCases) { m in
                            Text(m.rawValue).tag(m)
                        }
                    }
                    .pickerStyle(.segmented)

                    switch authMethod {
                    case .password, .keychain:
                        SecureField("密码（存入钥匙串）", text: $password)
                            .textFieldStyle(.roundedBorder)

                    case .privateKey:
                        HStack {
                            TextField("私钥路径，例如 ~/.ssh/id_ed25519", text: $privateKeyPath)
                                .textFieldStyle(.roundedBorder)
                            Button("浏览…") { pickPrivateKey() }
                                .buttonStyle(.bordered)
                        }
                        SecureField("私钥密码（可选，存入钥匙串）", text: $password)
                            .textFieldStyle(.roundedBorder)
                    }
                } header: {
                    Label("认证", systemImage: "key.fill")
                }

                // --- 动态端口转发 ---
                Section {
                    HStack {
                        TextField("绑定地址", text: $bindAddress)
                            .textFieldStyle(.roundedBorder)
                        Text(":")
                        TextField("本地端口", text: $localPort)
                            .textFieldStyle(.roundedBorder)
                            .frame(width: 90)
                    }
                    HStack {
                        Image(systemName: "info.circle")
                            .foregroundStyle(.secondary)
                        Text("SOCKS5 代理将监听 \(bindAddress):\(localPort)")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                } header: {
                    Label("动态端口转发 (-D)", systemImage: "arrow.left.arrow.right")
                }

                // --- 高级 ---
                Section {
                    Toggle("启动时自动连接", isOn: $connectOnLaunch)
                    TextField("ProxyJump (多跳，例如 user@bastion1)", text: $proxyJump)
                        .textFieldStyle(.roundedBorder)

                    Toggle("自动重连", isOn: $autoReconnect)
                    if autoReconnect {
                        HStack {
                            Text("重连延迟")
                            Spacer()
                            TextField("秒", text: $reconnectDelay)
                                .textFieldStyle(.roundedBorder)
                                .frame(width: 60)
                            Text("秒")
                        }
                    }

                    HStack {
                        Text("KeepAlive 间隔")
                        Spacer()
                        TextField("", text: $serverAliveInterval)
                            .textFieldStyle(.roundedBorder)
                            .frame(width: 60)
                        Text("秒 / 最多")
                        TextField("", text: $serverAliveCountMax)
                            .textFieldStyle(.roundedBorder)
                            .frame(width: 50)
                        Text("次")
                    }

                    Toggle("传输压缩 (-C)", isOn: $compression)
                    Toggle("跳过主机密钥验证（不推荐）", isOn: $strictHostKeyChecking)

                    TextField("附加 SSH 参数", text: $extraArgs)
                        .textFieldStyle(.roundedBorder)
                        .font(.system(.callout, design: .monospaced))
                } header: {
                    Label("高级选项", systemImage: "gearshape.2")
                }

                // --- 验证错误 ---
                if showValidation && !validationErrors.isEmpty {
                    Section {
                        ForEach(validationErrors, id: \.self) { err in
                            Label(err, systemImage: "exclamationmark.triangle.fill")
                                .foregroundStyle(.red)
                                .font(.caption)
                        }
                    }
                }
            }
            .formStyle(.grouped)
        }
        .frame(minWidth: 480, minHeight: 600)
        .onAppear { populateFromConfig() }
    }

    // MARK: - Actions

    private func save() {
        showValidation = true
        guard validationErrors.isEmpty else { return }

        var config = editingConfig ?? TunnelConfig()
        config.name = name
        config.host = host
        config.port = Int(port) ?? 22
        config.username = username
        config.authMethod = authMethod
        config.privateKeyPath = privateKeyPath
        config.localPort = Int(localPort) ?? 1080
        config.bindAddress = bindAddress
        config.proxyJump = proxyJump
        config.connectOnLaunch = connectOnLaunch
        config.autoReconnect = autoReconnect
        config.reconnectDelay = Int(reconnectDelay) ?? 5
        config.serverAliveInterval = Int(serverAliveInterval) ?? 30
        config.serverAliveCountMax = Int(serverAliveCountMax) ?? 3
        config.compression = compression
        config.strictHostKeyChecking = strictHostKeyChecking
        config.extraArgs = extraArgs

        // 保存凭据至钥匙串
        if !password.isEmpty {
            KeychainManager.shared.savePassword(password, for: config.id)
        }

        if editingConfig != nil {
            manager.update(config)
        } else {
            manager.add(config)
        }
        dismiss()
    }

    private func populateFromConfig() {
        guard let c = editingConfig else { return }
        name = c.name
        host = c.host
        port = String(c.port)
        username = c.username
        authMethod = c.authMethod
        privateKeyPath = c.privateKeyPath
        localPort = String(c.localPort)
        bindAddress = c.bindAddress
        proxyJump = c.proxyJump
        connectOnLaunch = c.connectOnLaunch
        autoReconnect = c.autoReconnect
        reconnectDelay = String(c.reconnectDelay)
        serverAliveInterval = String(c.serverAliveInterval)
        serverAliveCountMax = String(c.serverAliveCountMax)
        compression = c.compression
        strictHostKeyChecking = c.strictHostKeyChecking
        extraArgs = c.extraArgs
        // 从钥匙串加载密码（仅显示占位符）
        if KeychainManager.shared.loadPassword(for: c.id) != nil {
            password = ""  // 不回填；若为空则不覆盖钥匙串
        }
    }

    private func pickPrivateKey() {
        let panel = NSOpenPanel()
        panel.message = "选择 SSH 私钥文件"
        panel.canChooseDirectories = false
        panel.allowsMultipleSelection = false
        guard panel.runModal() == .OK, let url = panel.url else { return }

        // Copy immediately while NSOpenPanel access grant is still active
        let dest = KeyFileStore.copyKey(from: url)
        privateKeyPath = dest ?? url.path
    }
}
