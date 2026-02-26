import SwiftUI

struct MenuBarView: View {
    @EnvironmentObject var manager: TunnelManager

    private var connected: Int { manager.tunnels.filter { $0.status == .connected }.count }
    private var total: Int { manager.tunnels.count }

    var body: some View {
        VStack(spacing: 0) {
            // Header
            HStack {
                Image(systemName: "network.badge.shield.half.filled")
                    .font(.title3)
                    .foregroundStyle(.blue)
                VStack(alignment: .leading, spacing: 1) {
                    Text("OpenTunnel")
                        .fontWeight(.semibold)
                    Text("\(connected) / \(total) 个隧道活跃")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                Spacer()
                Circle()
                    .fill(connected > 0 ? .green : .gray)
                    .frame(width: 10, height: 10)
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 12)
            .background(.regularMaterial)

            Divider()

            // Tunnel list
            if manager.tunnels.isEmpty {
                Text("暂无隧道，点击主窗口添加")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 24)
            } else {
                ScrollView {
                    VStack(spacing: 4) {
                        ForEach(manager.tunnels) { tunnel in
                            MenuBarTunnelRow(tunnel: tunnel)
                                .environmentObject(manager)
                        }
                    }
                    .padding(.vertical, 6)
                    .padding(.horizontal, 8)
                }
                .frame(maxHeight: 300)
            }

            Divider()

            // Footer actions
            HStack {
                Button("全部连接") { manager.startAll() }
                    .buttonStyle(.borderless)
                    .disabled(manager.tunnels.isEmpty)

                Button("全部断开") { manager.stopAll() }
                    .buttonStyle(.borderless)
                    .disabled(manager.tunnels.isEmpty)

                Spacer()

                Button("打开主窗口") {
                    WindowBridge.shared.openMainWindow()
                }
                .buttonStyle(.borderless)

                Button("退出") { NSApp.terminate(nil) }
                    .buttonStyle(.borderless)
                    .foregroundStyle(.red)
            }
            .font(.caption)
            .padding(.horizontal, 12)
            .padding(.vertical, 10)
        }
        .frame(width: 320)
    }
}

// MARK: - Single Tunnel Row in Popover

struct MenuBarTunnelRow: View {
    let tunnel: TunnelConfig
    @EnvironmentObject var manager: TunnelManager

    var body: some View {
        HStack(spacing: 10) {
            Circle()
                .fill(statusColor)
                .frame(width: 8, height: 8)

            VStack(alignment: .leading, spacing: 1) {
                Text(tunnel.name.isEmpty ? "未命名" : tunnel.name)
                    .font(.callout)
                    .lineLimit(1)
                Text("SOCKS5 :\(tunnel.localPort)  ←  \(tunnel.host)")
                    .font(.caption2)
                    .foregroundStyle(.secondary)
                    .monospacedDigit()
                    .lineLimit(1)
            }

            Spacer()

            Button {
                manager.toggle(id: tunnel.id)
            } label: {
                Image(systemName: tunnel.status.isActive ? "stop.circle" : "play.circle")
                    .font(.body)
                    .foregroundStyle(tunnel.status.isActive ? .red : .accentColor)
            }
            .buttonStyle(.borderless)
        }
        .padding(.horizontal, 6)
        .padding(.vertical, 6)
        .background(
            RoundedRectangle(cornerRadius: 8)
                .fill(Color(nsColor: .controlBackgroundColor).opacity(0.5))
        )
    }

    private var statusColor: Color {
        switch tunnel.status {
        case .connected:    return .green
        case .connecting:   return .yellow
        case .disconnected: return .gray
        case .error:        return .red
        }
    }
}
