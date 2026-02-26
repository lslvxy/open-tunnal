import SwiftUI

@main
struct OpenTunnelApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) var appDelegate

    var body: some Scene {
        WindowGroup("OpenTunnel", id: "main") {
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
    static let addTunnel = Notification.Name("OpenTunnel.addTunnel")
    static let openMainWindow = Notification.Name("OpenTunnel.openMainWindow")
    static let tunnelStatusChanged = Notification.Name("OpenTunnel.tunnelStatusChanged")
}
