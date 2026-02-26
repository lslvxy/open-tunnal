import SwiftUI
import ServiceManagement

struct SettingsView: View {
    @EnvironmentObject var manager: TunnelManager
    @AppStorage("launchAtLogin") private var launchAtLogin = false

    var body: some View {
        TabView {
            GeneralSettingsTab(launchAtLogin: $launchAtLogin)
                .tabItem { Label("通用", systemImage: "gearshape") }

            DataSettingsTab()
                .environmentObject(manager)
                .tabItem { Label("数据", systemImage: "externaldrive") }
        }
        .frame(width: 480, height: 320)
    }
}

// MARK: - General

struct GeneralSettingsTab: View {
    @Binding var launchAtLogin: Bool

    var body: some View {
        Form {
            Section {
                Toggle("登录时启动", isOn: $launchAtLogin)
                    .onChange(of: launchAtLogin) { newValue in
                        applyLaunchAtLogin(newValue)
                    }
            } header: {
                Text("启动")
            }

            Section {
                HStack {
                    Text("版本")
                    Spacer()
                    Text(Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "–")
                        .foregroundStyle(.secondary)
                }
                HStack {
                    Text("构建号")
                    Spacer()
                    Text(Bundle.main.infoDictionary?["CFBundleVersion"] as? String ?? "–")
                        .foregroundStyle(.secondary)
                }
            } header: {
                Text("关于")
            }
        }
        .formStyle(.grouped)
        .padding()
    }

    private func applyLaunchAtLogin(_ enable: Bool) {
        if #available(macOS 13.0, *) {
            let service = SMAppService.mainApp
            do {
                if enable {
                    try service.register()
                } else {
                    try service.unregister()
                }
            } catch {
                print("LaunchAtLogin error: \(error)")
            }
        }
    }
}

// MARK: - Data

struct DataSettingsTab: View {
    @EnvironmentObject var manager: TunnelManager
    @State private var showDeleteConfirm = false

    var body: some View {
        Form {
            Section {
                Button("导出隧道配置…") { manager.exportTunnels() }
                Button("导入隧道配置…") { manager.importTunnels() }
            } header: {
                Text("备份")
            }

            Section {
                Button("清除所有日志") { manager.clearLogs() }
                Button("删除所有隧道配置", role: .destructive) {
                    showDeleteConfirm = true
                }
            } header: {
                Text("重置")
            }
        }
        .formStyle(.grouped)
        .padding()
        .confirmationDialog("确定要删除所有隧道配置吗？此操作不可撤销。",
                            isPresented: $showDeleteConfirm,
                            titleVisibility: .visible) {
            Button("删除所有", role: .destructive) {
                manager.tunnels.forEach { manager.delete(id: $0.id) }
            }
        }
    }
}
