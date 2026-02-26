import AppKit
import SwiftUI

class AppDelegate: NSObject, NSApplicationDelegate {
    private var statusItem: NSStatusItem?
    private var popover: NSPopover?

    func applicationDidFinishLaunching(_ notification: Notification) {
        setupMenuBar()
        setupPopover()

        // Hide the main window on launch; user opens it from the menu bar
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.1) {
            NSApp.windows
                .filter { !($0 is NSPanel) && $0.className != "NSStatusBarWindow" && $0.canBecomeKey }
                .forEach { $0.orderOut(nil) }
        }
    }

    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows: Bool) -> Bool {
        if !hasVisibleWindows {
            openMainWindow()
        }
        return true
    }

    // MARK: - Menu Bar

    private func setupMenuBar() {
        statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
        guard let button = statusItem?.button else { return }
        button.image = NSImage(systemSymbolName: "bolt.shield", accessibilityDescription: "OpenTunnel")
        button.image?.isTemplate = true
        button.action = #selector(togglePopover)
        button.target = self
    }

    private func setupPopover() {
        let popover = NSPopover()
        popover.contentSize = NSSize(width: 320, height: 460)
        popover.behavior = .transient
        popover.animates = true
        popover.contentViewController = NSHostingController(
            rootView: MenuBarView()
                .environmentObject(TunnelManager.shared)
        )
        self.popover = popover
    }

    @objc private func togglePopover() {
        guard let button = statusItem?.button else { return }
        if let popover, popover.isShown {
            popover.performClose(nil)
        } else {
            popover?.show(relativeTo: button.bounds, of: button, preferredEdge: .minY)
            popover?.contentViewController?.view.window?.makeKey()
        }
    }

    // MARK: - Menu Bar Dynamic Context Menu

    func buildMenu() -> NSMenu {
        let menu = NSMenu()
        let tunnels = TunnelManager.shared.tunnels

        if tunnels.isEmpty {
            let emptyItem = NSMenuItem(title: "暂无隧道配置", action: nil, keyEquivalent: "")
            emptyItem.isEnabled = false
            menu.addItem(emptyItem)
        } else {
            for tunnel in tunnels {
                let item = NSMenuItem(
                    title: "\(tunnel.name)  [\(tunnel.localPort)]",
                    action: #selector(toggleTunnelFromMenu(_:)),
                    keyEquivalent: ""
                )
                item.representedObject = tunnel.id
                item.target = self
                switch tunnel.status {
                case .connected:
                    item.image = NSImage(systemSymbolName: "circle.fill", accessibilityDescription: nil)
                    item.image?.isTemplate = false
                case .connecting:
                    item.image = NSImage(systemSymbolName: "ellipsis.circle.fill", accessibilityDescription: nil)
                case .disconnected:
                    item.image = NSImage(systemSymbolName: "circle", accessibilityDescription: nil)
                case .error:
                    item.image = NSImage(systemSymbolName: "exclamationmark.circle.fill", accessibilityDescription: nil)
                }
                menu.addItem(item)
            }
        }

        menu.addItem(.separator())
        menu.addItem(NSMenuItem(title: "打开主窗口", action: #selector(openMainWindow), keyEquivalent: ""))
        menu.addItem(.separator())
        menu.addItem(NSMenuItem(title: "退出 OpenTunnel", action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q"))
        return menu
    }

    @objc private func toggleTunnelFromMenu(_ sender: NSMenuItem) {
        guard let id = sender.representedObject as? UUID else { return }
        TunnelManager.shared.toggle(id: id)
    }

    @objc private func openMainWindow() {
        WindowBridge.shared.openMainWindow()
    }
}
