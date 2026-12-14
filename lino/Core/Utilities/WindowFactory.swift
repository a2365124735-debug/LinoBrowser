import AppKit
import SwiftUI

enum WindowFactory {
    static func makeMainWindow(
        rootView: some View,
        size: CGSize = CGSize(width: 1440, height: 900)
    ) -> NSWindow {
        makeMainWindow(
            contentViewController: NSHostingController(rootView: rootView),
            size: size
        )
    }

    static func makeMainWindow(
        contentViewController: NSViewController,
        size: CGSize = CGSize(width: 1440, height: 900),
        minSize: NSSize? = nil
    ) -> NSWindow {
        let window = NSWindow(
            contentRect: NSRect(x: 0, y: 0, width: size.width, height: size.height),
            styleMask: [.titled, .closable, .miniaturizable, .resizable, .fullSizeContentView],
            backing: .buffered,
            defer: false
        )
        window.titleVisibility = .hidden
        window.titlebarAppearsTransparent = true
        window.isReleasedWhenClosed = false
        window.acceptsMouseMovedEvents = true
        if let minSize {
            window.minSize = minSize
        }

        window.contentViewController = contentViewController
        window.setContentSize(size)
        window.center()
        window.makeKeyAndOrderFront(nil)
        NSApp.activate(ignoringOtherApps: true)
        return window
    }
}
