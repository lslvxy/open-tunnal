import SwiftUI

struct ContentView: View {
    @EnvironmentObject var manager: TunnelManager
    @Environment(\.openWindow) private var openWindow
    @State private var selectedID: UUID?
    @State private var showAddSheet = false
    @State private var showLogPanel = false
    @State private var searchText = ""

    var filteredTunnels: [TunnelConfig] {
        if searchText.isEmpty { return manager.tunnels }
        return manager.tunnels.filter {
            $0.name.localizedCaseInsensitiveContains(searchText) ||
            $0.host.localizedCaseInsensitiveContains(searchText)
        }
    }

    var body: some View {
        NavigationSplitView {
            // MARK: Sidebar – Tunnel List
            VStack(spacing: 0) {
                List(filteredTunnels, selection: $selectedID) { tunnel in
                    TunnelRowView(tunnel: tunnel)
                        .tag(tunnel.id)
                        .contextMenu { tunnelContextMenu(tunnel) }
                }
                .listStyle(.sidebar)
                .searchable(text: $searchText, prompt: "搜索隧道…")

                Divider()

                // Bottom toolbar
                HStack {
                    Button(action: { showAddSheet = true }) {
                        Image(systemName: "plus")
                    }
                    .buttonStyle(.borderless)
                    .help("添加隧道")

                    Button(action: {
                        if let id = selectedID { manager.delete(id: id) }
                    }) {
                        Image(systemName: "minus")
                    }
                    .buttonStyle(.borderless)
                    .disabled(selectedID == nil)
                    .help("删除选中隧道")

                    Spacer()

                    Button(action: manager.startAll) {
                        Label("全部连接", systemImage: "play.fill")
                    }
                    .buttonStyle(.borderless)
                    .help("启动所有隧道")

                    Button(action: manager.stopAll) {
                        Label("全部断开", systemImage: "stop.fill")
                    }
                    .buttonStyle(.borderless)
                    .help("停止所有隧道")
                }
                .padding(.horizontal, 8)
                .padding(.vertical, 6)
            }
            .frame(minWidth: 220)
            .navigationSplitViewColumnWidth(min: 220, ideal: 260)

        } detail: {
            // MARK: Detail / Log Panel
            if let id = selectedID,
               let tunnel = manager.tunnels.first(where: { $0.id == id }) {
                TunnelDetailView(tunnel: tunnel)
            } else {
                EmptyDetailView()
            }
        }
        .sheet(isPresented: $showAddSheet) {
            TunnelEditView(mode: .add)
                .environmentObject(manager)
        }
        .toolbar {
            ToolbarItemGroup(placement: .primaryAction) {
                Button(action: { showLogPanel.toggle() }) {
                    Label("日志", systemImage: "text.alignleft")
                }
                .help("查看连接日志")
            }
        }
        .sheet(isPresented: $showLogPanel) {
            LogPanelView()
                .environmentObject(manager)
                .frame(minWidth: 600, minHeight: 400)
        }
        .onReceive(NotificationCenter.default.publisher(for: .addTunnel)) { _ in
            showAddSheet = true
        }
        .onAppear {
            // Store openWindow so AppDelegate can reopen this window even after it's closed
            WindowBridge.shared.openMain = { openWindow(id: "main") }
        }
    }

    @ViewBuilder
    private func tunnelContextMenu(_ tunnel: TunnelConfig) -> some View {
        if tunnel.status.isActive {
            Button("断开连接") { manager.stop(id: tunnel.id) }
        } else {
            Button("连接") { manager.start(id: tunnel.id) }
        }
        Divider()
        Button("编辑…") { selectedID = tunnel.id }
        Button("复制配置") {
            var copy = tunnel
            copy.id = UUID()
            copy.name = "\(tunnel.name) 副本"
            manager.add(copy)
        }
        Divider()
        Button("删除", role: .destructive) { manager.delete(id: tunnel.id) }
    }
}

// MARK: - Empty Placeholder

struct EmptyDetailView: View {
    var body: some View {
        VStack(spacing: 16) {
            Image(systemName: "network.badge.shield.half.filled")
                .font(.system(size: 56))
                .foregroundStyle(.secondary)
            Text("选择一个隧道查看详情")
                .foregroundStyle(.secondary)
            Text("或点击 ＋ 添加新隧道")
                .font(.caption)
                .foregroundStyle(.tertiary)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}
