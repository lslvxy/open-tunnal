import SwiftUI

@main
struct ZTunnelApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) var appDelegate

    var body: some Scene {
        WindowGroup("ZTunnel", id: "main") {
            ContentView()
                .environmentObject(TunnelManager.shared)
                .frame(minWidth: 700, minHeight: 480)
        }
        .windowStyle(.titleBar)
        .commands {
            CommandGroup(after: .newItem) {
                Button("添加隧道") {
                    NotificationCenter.default.post(name: .addTunnel, object: nil)
                }
                .keyboardShortcut("n", modifiers: [.command])
            }
        }

        Settings {
            SettingsView()
                .environmentObject(TunnelManager.shared)
        }
    }
}

extension Notification.Name {
    static let addTunnel = Notification.Name("ZTunnel.addTunnel")
    static let openMainWindow = Notification.Name("ZTunnel.openMainWindow")
    static let tunnelStatusChanged = Notification.Name("ZTunnel.tunnelStatusChanged")
}
