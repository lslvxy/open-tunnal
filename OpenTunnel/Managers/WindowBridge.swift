import AppKit
import SwiftUI

/// Bridge that lets non-SwiftUI code (AppDelegate, MenuBarView) reopen the main window.
final class WindowBridge {
    static let shared = WindowBridge()
    private init() {}

    /// Stored by ContentView.onAppear — used when no window is alive at all.
    var openMain: (() -> Void)?

    func openMainWindow() {
        DispatchQueue.main.async {
            NSApp.activate(ignoringOtherApps: true)

            // Case 1: window exists but is hidden (orderOut) — bring it back
            let existing = NSApp.windows.first(where: { win in
                !(win is NSPanel) &&
                win.className != "NSStatusBarWindow" &&
                win.canBecomeKey
            })
            if let win = existing {
                win.makeKeyAndOrderFront(nil)
                return
            }

            // Case 2: window was fully released — recreate via SwiftUI openWindow
            self.openMain?()
        }
    }
}
