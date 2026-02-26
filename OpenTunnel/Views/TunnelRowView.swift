import SwiftUI

struct TunnelRowView: View {
    let tunnel: TunnelConfig
    @EnvironmentObject var manager: TunnelManager

    var body: some View {
        HStack(spacing: 10) {
            // Status indicator
            Circle()
                .fill(statusColor)
                .frame(width: 10, height: 10)
                .overlay {
                    if tunnel.status == .connecting {
                        Circle().stroke(statusColor.opacity(0.4), lineWidth: 2)
                            .scaleEffect(1.8)
                            .opacity(0.7)
                    }
                }

            VStack(alignment: .leading, spacing: 2) {
                Text(tunnel.name.isEmpty ? "未命名隧道" : tunnel.name)
                    .fontWeight(.medium)
                    .lineLimit(1)
                HStack(spacing: 4) {
                    Text(tunnel.host)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                    Text("→")
                        .font(.caption2)
                        .foregroundStyle(.tertiary)
                    Text("SOCKS5 :\(tunnel.localPort)")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .monospacedDigit()
                }
            }

            Spacer()

            // Toggle button
            Button {
                manager.toggle(id: tunnel.id)
            } label: {
                Image(systemName: tunnel.status.isActive ? "stop.circle.fill" : "play.circle.fill")
                    .font(.title3)
                    .foregroundStyle(tunnel.status.isActive ? .red : .green)
            }
            .buttonStyle(.borderless)
            .help(tunnel.status.isActive ? "断开连接" : "建立连接")
        }
        .padding(.vertical, 4)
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
