import SwiftUI

struct LogPanelView: View {
    @EnvironmentObject var manager: TunnelManager
    @State private var selectedTunnelID: UUID?
    @State private var searchText = ""
    @Environment(\.dismiss) private var dismiss

    private var visibleLogs: [TunnelLogEntry] {
        let base = selectedTunnelID == nil
            ? manager.logs
            : manager.logs.filter { $0.tunnelID == selectedTunnelID }
        if searchText.isEmpty { return base }
        return base.filter { $0.message.localizedCaseInsensitiveContains(searchText) }
    }

    var body: some View {
        VStack(spacing: 0) {
            // Toolbar
            HStack {
                Text("连接日志")
                    .font(.headline)

                Picker("隧道", selection: $selectedTunnelID) {
                    Text("全部").tag(UUID?.none)
                    ForEach(manager.tunnels) { t in
                        Text(t.name).tag(Optional(t.id))
                    }
                }
                .frame(maxWidth: 180)

                TextField("过滤…", text: $searchText)
                    .textFieldStyle(.roundedBorder)
                    .frame(maxWidth: 200)

                Spacer()

                Button(role: .destructive) {
                    manager.clearLogs()
                } label: {
                    Label("清除", systemImage: "trash")
                }
                .buttonStyle(.bordered)

                Button("关闭") { dismiss() }
                    .buttonStyle(.bordered)
            }
            .padding()

            Divider()

            // Log content
            ScrollViewReader { proxy in
                ScrollView {
                    LazyVStack(alignment: .leading, spacing: 2) {
                        ForEach(visibleLogs) { entry in
                            HStack(alignment: .top, spacing: 8) {
                                Text(entry.tunnelName)
                                    .font(.system(.caption2, design: .monospaced))
                                    .foregroundStyle(.blue)
                                    .frame(width: 100, alignment: .leading)
                                    .lineLimit(1)
                                Text(entry.message)
                                    .font(.system(.caption, design: .monospaced))
                                    .foregroundStyle(logColor(entry.message))
                                    .textSelection(.enabled)
                            }
                            .padding(.horizontal, 12)
                            .padding(.vertical, 1)
                            .id(entry.id)
                        }
                    }
                    .padding(.vertical, 6)
                }
                .background(Color(nsColor: .textBackgroundColor))
                .onChange(of: manager.logs.count) { _ in
                    if let last = visibleLogs.last {
                        withAnimation { proxy.scrollTo(last.id, anchor: .bottom) }
                    }
                }
            }
        }
    }

    private func logColor(_ message: String) -> Color {
        if message.contains("✗") || message.lowercased().contains("error") || message.lowercased().contains("错误") {
            return .red
        } else if message.contains("✓") || message.contains("已连接") {
            return .green
        } else if message.contains("↺") || message.contains("重连") {
            return .orange
        }
        return .primary
    }
}
