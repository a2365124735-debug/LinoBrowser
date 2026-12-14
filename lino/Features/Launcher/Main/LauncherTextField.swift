import SwiftUI

struct LauncherTextField: NSViewRepresentable {
    @Binding var text: String
    var font: NSFont
    let onTab: () -> Void
    let onSubmit: () -> Void
    let onDelete: () -> Bool
    let onMoveUp: () -> Void
    let onMoveDown: () -> Void
    var cursorColor: Color
    var textColor: Color?
    var placeholder: String
    var shouldFocus: Bool = false
    var onFocusChange: ((Bool) -> Void)? = nil

    class CustomTextField: NSTextField {
        var cursorColor: NSColor?

        private func configureEditorIfNeeded() {
            guard let textView = currentEditor() as? NSTextView else { return }
            if let color = cursorColor {
                textView.insertionPointColor = color
            }
            textView.isHorizontallyResizable = true
            textView.isVerticallyResizable = false
            textView.textContainerInset = .zero
            textView.textContainer?.widthTracksTextView = false
            textView.textContainer?.containerSize = NSSize(
                width: .greatestFiniteMagnitude,
                height: bounds.height
            )
            textView.textContainer?.lineBreakMode = .byClipping
            textView.textContainer?.maximumNumberOfLines = 1
        }

        override func becomeFirstResponder() -> Bool {
            let didBecome = super.becomeFirstResponder()
            if didBecome {
                configureEditorIfNeeded()
            }
            return didBecome
        }

        override func textDidBeginEditing(_ notification: Notification) {
            super.textDidBeginEditing(notification)
            configureEditorIfNeeded()
        }
    }

    func makeCoordinator() -> Coordinator {
        Coordinator(self)
    }

    func makeNSView(context: Context) -> CustomTextField {
        let textField = CustomTextField()
        textField.delegate = context.coordinator
        textField.font = font
        textField.bezelStyle = .roundedBezel
        textField.isBordered = false
        textField.focusRingType = .none
        textField.drawsBackground = false
        textField.placeholderString = placeholder
        textField.lineBreakMode = .byClipping
        textField.maximumNumberOfLines = 1
        textField.usesSingleLineMode = true
        textField.cell?.wraps = false
        textField.cell?.isScrollable = true
        if let textColor {
            textField.textColor = NSColor(textColor)
        }
        return textField
    }

    func updateNSView(_ nsView: CustomTextField, context: Context) {
        context.coordinator.parent = self
        let editor = nsView.currentEditor() as? NSTextView
        let hasMarkedText = editor?.hasMarkedText() ?? false

        if !hasMarkedText, nsView.stringValue != text {
            // Prevent the AppKit delegate callback from bouncing this write
            // straight back into SwiftUI during the same update pass.
            context.coordinator.isProgrammaticUpdate = true
            nsView.stringValue = text
            context.coordinator.isProgrammaticUpdate = false
        }
        nsView.cursorColor = NSColor(cursorColor)
        if shouldFocus, !context.coordinator.lastShouldFocus {
            context.coordinator.pendingFocus = true
        } else if !shouldFocus {
            context.coordinator.pendingFocus = false
        }
        context.coordinator.lastShouldFocus = shouldFocus
        if context.coordinator.pendingFocus {
            tryFocusIfNeeded(in: nsView, coordinator: context.coordinator)
        }
        if nsView.placeholderString != placeholder {
            nsView.placeholderString = placeholder
        }
        if let textColor {
            nsView.textColor = NSColor(textColor)
        }
        if let textView = editor {
            textView.insertionPointColor = nsView.cursorColor
            if !hasMarkedText {
                textView.isHorizontallyResizable = true
                textView.isVerticallyResizable = false
                textView.textContainerInset = .zero
                textView.textContainer?.widthTracksTextView = false
                textView.textContainer?.containerSize = NSSize(
                    width: .greatestFiniteMagnitude,
                    height: nsView.bounds.height
                )
                textView.textContainer?.lineBreakMode = .byClipping
                textView.textContainer?.maximumNumberOfLines = 1
            }
        }
    }

    private func tryFocusIfNeeded(in textField: CustomTextField, coordinator: Coordinator, attempt: Int = 0) {
        guard coordinator.pendingFocus else { return }
        if let window = textField.window, !textField.isHiddenOrHasHiddenAncestor {
            if window.firstResponder === textField || window.firstResponder === textField.currentEditor() {
                coordinator.pendingFocus = false
                return
            }
            if window.makeFirstResponder(textField) {
                coordinator.pendingFocus = false
                return
            }
        }
        guard attempt < 10 else { return }
        DispatchQueue.main.asyncAfter(deadline: .now() + (attempt == 0 ? 0 : 0.03)) {
            tryFocusIfNeeded(in: textField, coordinator: coordinator, attempt: attempt + 1)
        }
    }

    class Coordinator: NSObject, NSTextFieldDelegate {
        var parent: LauncherTextField
        var isProgrammaticUpdate = false
        var lastShouldFocus = false
        var pendingFocus = false

        init(_ parent: LauncherTextField) {
            self.parent = parent
        }

        func controlTextDidBeginEditing(_ obj: Notification) {
            parent.onFocusChange?(true)
        }

        func controlTextDidChange(_ obj: Notification) {
            guard !isProgrammaticUpdate, let textField = obj.object as? NSTextField else { return }
            if let textView = textField.currentEditor() as? NSTextView, textView.hasMarkedText() {
                return
            }
            if parent.text != textField.stringValue {
                parent.text = textField.stringValue
            }
        }

        func control(_ control: NSControl, textView: NSTextView, doCommandBy selector: Selector) -> Bool {
            if textView.hasMarkedText() {
                return false
            }
            if selector == #selector(NSResponder.insertTab(_:)) {
                parent.onTab()
                return true
            } else if selector == #selector(NSResponder.insertNewline(_:)) {
                parent.onSubmit()
                return true
            } else if selector == #selector(NSResponder.deleteBackward(_:)) {
                return parent.onDelete()
            } else if selector == #selector(NSResponder.moveUp(_:)) || selector ==
                #selector(NSResponder.moveToBeginningOfParagraph(_:))
            {
                parent.onMoveUp()
                return true
            } else if selector == #selector(NSResponder.moveDown(_:)) || selector ==
                #selector(NSResponder.moveToEndOfParagraph(_:))
            {
                parent.onMoveDown()
                return true
            }

            return false
        }
    }
}
