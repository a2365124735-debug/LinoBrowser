import AppKit
import WebKit

/// Transparent window overlay that captures Finder → page file drops.
///
/// Pattern (cmux `FileDropOverlayView` / SkimDown `DragOverlayView`):
/// - `hitTest` always returns `nil` so clicks, scrolls, and cursor rects fall through.
/// - `registerForDraggedTypes` + top Z-order make AppKit deliver the drag lifecycle here
///   (DnD routing uses registered types, not hitTest).
/// - Forward `draggingEntered/Updated/…` to the `WKWebView` under the cursor so HTML5
///   `dragenter` / `drop` fire on the page.
///
/// This replaces the fragile PassThrough pasteboard / session bypass that was blocking
/// overlay buttons after stale `.drag` pasteboard data.
@MainActor
final class FileDropOverlayView: NSView {
    private weak var activeWebView: WKWebView?
    private weak var preparedWebView: WKWebView?
    private(set) var isDragging = false
    /// Called after an active drag session ends so the shell can safely hide this overlay.
    var onDragSessionEnded: (() -> Void)?
    /// Optional fallback resolver when a non-modal overlay sits above the active WKWebView.
    var activeWebViewProvider: (() -> WKWebView?)?

    private static let fileTypes: [NSPasteboard.PasteboardType] = [
        .fileURL,
        NSPasteboard.PasteboardType("public.file-url"),
        NSPasteboard.PasteboardType("NSFilenamesPboardType"),
        NSPasteboard.PasteboardType("com.apple.pasteboard.promised-file-url"),
        NSPasteboard.PasteboardType("com.apple.pasteboard.promised-file-content-type"),
        NSPasteboard.PasteboardType("com.apple.NSFilePromiseItemMetaData"),
        NSPasteboard.PasteboardType("com.apple.pasteboard.promised-file-name"),
    ]

    override init(frame frameRect: NSRect) {
        super.init(frame: frameRect)
        autoresizingMask = [.width, .height]
        wantsLayer = true
        layer?.backgroundColor = NSColor.clear.cgColor
        registerForDraggedTypes(Self.fileTypes)
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    override var acceptsFirstResponder: Bool { false }

    /// Self-heal stale drag state or missing drag-type registration when no mouse button is held.
    /// Never touches drag registrations mid-drag (which can wedge macOS CoreDrag).
    func recoverIfIdle() {
        guard NSEvent.pressedMouseButtons == 0 else { return }
        if isDragging || activeWebView != nil || preparedWebView != nil {
            exitActiveWebView(nil)
            preparedWebView = nil
            isDragging = false
        }
        if !registeredDraggedTypes.contains(.fileURL) {
            registerForDraggedTypes(Self.fileTypes)
        }
    }

    /// Clicks / scrolls must never land here — only registered drag types.
    override func hitTest(_ point: NSPoint) -> NSView? { nil }

    override func resetCursorRects() {}

    // MARK: - NSDraggingDestination

    override func draggingEntered(_ sender: any NSDraggingInfo) -> NSDragOperation {
        isDragging = true
        return updateDragTarget(sender)
    }

    override func draggingUpdated(_ sender: any NSDraggingInfo) -> NSDragOperation {
        updateDragTarget(sender)
    }

    override func draggingExited(_ sender: (any NSDraggingInfo)?) {
        exitActiveWebView(sender)
        preparedWebView = nil
        finishDragSession()
    }

    override func prepareForDragOperation(_ sender: any NSDraggingInfo) -> Bool {
        let webView = activeWebView ?? webViewUnderPoint(sender.draggingLocation)
        guard let webView else {
            preparedWebView = nil
            exitActiveWebView(sender)
            return false
        }
        if activeWebView !== webView {
            exitActiveWebView(sender)
        }
        let accepted = webView.prepareForDragOperation(sender)
        preparedWebView = accepted ? webView : nil
        return accepted
    }

    override func performDragOperation(_ sender: any NSDraggingInfo) -> Bool {
        let webView = preparedWebView ?? activeWebView ?? webViewUnderPoint(sender.draggingLocation)
        guard let webView else {
            preparedWebView = nil
            exitActiveWebView(sender)
            return false
        }
        let handled = webView.performDragOperation(sender)
        if !handled {
            preparedWebView = nil
            activeWebView = nil
        }
        return handled
    }

    override func concludeDragOperation(_ sender: (any NSDraggingInfo)?) {
        defer {
            preparedWebView = nil
            activeWebView = nil
            finishDragSession()
        }
        if let webView = preparedWebView ?? activeWebView {
            webView.concludeDragOperation(sender)
        }
    }

    override func draggingEnded(_ sender: any NSDraggingInfo) {
        preparedWebView = nil
        activeWebView = nil
        finishDragSession()
    }

    private func finishDragSession() {
        guard isDragging else { return }
        isDragging = false
        onDragSessionEnded?()
    }

    // MARK: - Routing

    private func updateDragTarget(_ sender: any NSDraggingInfo) -> NSDragOperation {
        let webView = webViewUnderPoint(sender.draggingLocation)
        if let previous = activeWebView, previous !== webView {
            previous.draggingExited(sender)
            activeWebView = nil
        }
        guard let webView else { return [] }
        if activeWebView !== webView {
            activeWebView = webView
            return webView.draggingEntered(sender)
        }
        return webView.draggingUpdated(sender)
    }

    private func exitActiveWebView(_ sender: (any NSDraggingInfo)?) {
        if let previous = activeWebView {
            previous.draggingExited(sender)
            activeWebView = nil
        }
    }

    /// Resolve the page web view under a window-space drag location.
    /// Never toggles `isHidden` mid-drag (hiding the active NSDraggingDestination can abort
    /// AppKit's drag session; `hitTest` already returns `nil` so this view is transparent to hit-testing).
    func webViewUnderPoint(_ windowPoint: NSPoint) -> WKWebView? {
        guard let window, let contentView = window.contentView else { return nil }

        // hitTest(_:) expects a point in the receiver's superview coordinates (unflipped NSThemeFrame),
        // not contentView's own coordinates (SwiftUI's root NSHostingView is flipped).
        let pointInSuperview = contentView.superview?.convert(windowPoint, from: nil) ?? windowPoint
        var current: NSView? = contentView.hitTest(pointInSuperview)
        while let view = current {
            if let webView = view as? WKWebView, !webView.isHiddenOrHasHiddenAncestor, webView.window != nil {
                return webView
            }
            current = view.superview
        }

        if let active = activeWebViewProvider?(),
           !active.isHiddenOrHasHiddenAncestor,
           active.window === window
        {
            let rectInWindow = active.convert(active.bounds, to: nil)
            if rectInWindow.contains(windowPoint) {
                return active
            }
        }
        return nil
    }
}
