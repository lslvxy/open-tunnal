import SwiftUI

struct TunnelDetailView: View {
    let tunnel: TunnelConfig
    @EnvironmentObject var manager: TunnelManager
    @State private var showEditSheet = false
    @State private var showLogs = false

    var logs: [TunnelLogEntry] { manager.logs(for: tunnel.id) }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                // MARK: Header
                HStack(spacing: 14) {
                    ZStack {
                        RoundedRectangle(cornerRadius: 12)
                            .fill(.blue.gradient)
                            .frame(width: 52, height: 52)
                        Image(systemName: "shield.network")
                            .font(.title2)
                            .foregroundStyle(.white)
                    }

                    VStack(alignment: .leading, spacing: 4) {
                        Text(tunnel.name.isEmpty ? "未命名隧道" : tunnel.name)
                            .font(.title2).bold()
                        StatusBadge(status: tunnel.status)
                    }

                    Spacer()

                    Button {
                        manager.toggle(id: tunnel.id)
                    } label: {
                        Label(
                            tunnel.status.isActive ? "断开" : "连接",
                            systemImage: tunnel.status.isActive ? "stop.fill" : "play.fill"
                        )
                    }
                    .controlSize(.large)
                    .buttonStyle(.borderedProminent)
                    .tint(tunnel.status.isActive ? .red : .accentColor)

                    Button("编辑") { showEditSheet = true }
                        .controlSize(.large)
                        .buttonStyle(.bordered)
                }
                .padding()
                .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 14))

                // MARK: Connection Info
                SectionCard(title: "连接信息", icon: "network") {
                    InfoRow(label: "跳板机", value: "\(tunnel.username)@\(tunnel.host):\(tunnel.port)")
                    InfoRow(label: "SOCKS5 代理", value: tunnel.socksAddress)
                    if !tunnel.proxyJump.isEmpty {
                        InfoRow(label: "ProxyJump", value: tunnel.proxyJump)
                    }
                    InfoRow(label: "认证方式", value: tunnel.authMethod.rawValue)
                }

                // MARK: Options
                SectionCard(title: "隧道选项", icon: "gearshape") {
                    InfoRow(label: "启动自动连接", value: tunnel.connectOnLaunch ? "开启" : "关闭")
                    InfoRow(label: "自动重连", value: tunnel.autoReconnect ? "开启（\(tunnel.reconnectDelay)s）" : "关闭")
                    InfoRow(label: "KeepAlive", value: "每 \(tunnel.serverAliveInterval)s，最多 \(tunnel.serverAliveCountMax) 次")
                    InfoRow(label: "压缩", value: tunnel.compression ? "开启" : "关闭")
                    if !tunnel.extraArgs.isEmpty {
                        InfoRow(label: "附加参数", value: tunnel.extraArgs)
                    }
                }

                // MARK: SSH Command Preview
                SectionCard(title: "SSH 命令预览", icon: "terminal") {
                    let args = (["ssh"] + tunnel.buildSSHArguments()).joined(separator: " ")
                    Text(args)
                        .font(.system(.caption, design: .monospaced))
                        .foregroundStyle(.secondary)
                        .textSelection(.enabled)
                        .padding(8)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .background(Color(nsColor: .textBackgroundColor).opacity(0.6))
                        .clipShape(RoundedRectangle(cornerRadius: 6))
                }

                // MARK: Recent Logs
                SectionCard(title: "最近日志（\(logs.count) 条）", icon: "doc.text") {
                    if logs.isEmpty {
                        Text("暂无日志")
                            .foregroundStyle(.tertiary)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 8)
                    } else {
                        ScrollView {
                            VStack(alignment: .leading, spacing: 2) {
                                ForEach(logs.suffix(40).reversed()) { entry in
                                    Text(entry.message)
                                        .font(.system(.caption, design: .monospaced))
                                        .foregroundStyle(.secondary)
                                        .textSelection(.enabled)
                                }
                            }
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .padding(8)
                        }
                        .frame(maxHeight: 180)
                        .background(Color(nsColor: .textBackgroundColor).opacity(0.6))
                        .clipShape(RoundedRectangle(cornerRadius: 6))
                    }
                }

                Spacer()
            }
            .padding()
        }
        .sheet(isPresented: $showEditSheet) {
            TunnelEditView(mode: .edit(tunnel))
                .environmentObject(manager)
        }
    }
}

// MARK: - Subviews

struct StatusBadge: View {
    let status: TunnelStatus

    var body: some View {
        HStack(spacing: 5) {
            Circle().fill(color).frame(width: 7, height: 7)
            Text(status.displayText).font(.subheadline).foregroundStyle(color)
        }
        .padding(.horizontal, 8).padding(.vertical, 3)
        .background(color.opacity(0.12), in: Capsule())
    }

    private var color: Color {
        switch status {
        case .connected:    return .green
        case .connecting:   return .yellow
        case .disconnected: return .gray
        case .error:        return .red
        }
    }
}

struct InfoRow: View {
    let label: String
    let value: String

    var body: some View {
        HStack {
            Text(label)
                .foregroundStyle(.secondary)
                .frame(width: 100, alignment: .leading)
            Text(value)
                .fontWeight(.medium)
                .textSelection(.enabled)
            Spacer()
        }
        .font(.callout)
        .padding(.vertical, 2)
    }
}

struct SectionCard<Content: View>: View {
    let title: String
    let icon: String
    @ViewBuilder let content: Content

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Label(title, systemImage: icon)
                .font(.headline)
                .foregroundStyle(.primary)
            Divider()
            content
        }
        .padding()
        .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 12))
    }
}
