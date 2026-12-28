import AppKit
import SwiftUI

struct QuickAddView: View {
    @Bindable var model: QuickAddModel
    let showList: () -> Void
    let close: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            QuickAddField(text: $model.text, matched: model.parsed.matchedText) {
                if model.save() { close() }
            } onCancel: {
                close()
            } onDown: {
                showList()
            }
            if let chip = model.chip {
                Button { model.removeChip() } label: {
                    Label(chip, systemImage: "xmark.circle.fill").labelStyle(.titleAndIcon)
                }
                .buttonStyle(.glass)
                .onKeyPress(.delete) {
                    model.removeChip()
                    return .handled
                }
                .accessibilityHint(Copy.removeDate)
            }
            if model.failed { Text(Copy.couldNotSave).foregroundStyle(.red).font(.callout) }
        }
        .padding(18)
        .frame(width: 540, alignment: .leading)
        .glassEffect(in: .rect(cornerRadius: 22))
        .padding(10)
        .frame(maxHeight: .infinity, alignment: .top)
    }
}

/// A text field that marks the words understood as a date. SwiftUI's own field cannot.
private struct QuickAddField: NSViewRepresentable {
    @Binding var text: String
    var matched: String?
    var onSave: () -> Void
    var onCancel: () -> Void
    var onDown: () -> Void

    func makeCoordinator() -> Coordinator { Coordinator(self) }

    func makeNSView(context: Context) -> NSTextField {
        let field = FocusedField()
        field.delegate = context.coordinator
        field.isBordered = false
        field.drawsBackground = false
        field.focusRingType = .none
        field.font = .systemFont(ofSize: 22)
        field.placeholderString = Copy.quickAddPrompt
        field.allowsEditingTextAttributes = true
        field.usesSingleLineMode = true
        field.setAccessibilityLabel(Copy.quickAddPrompt)
        return field
    }

    func updateNSView(_ field: NSTextField, context: Context) {
        context.coordinator.parent = self
        if field.stringValue != text { field.stringValue = text }
        guard let storage = (field.currentEditor() as? NSTextView)?.textStorage else { return }
        let all = NSRange(location: 0, length: storage.length)
        storage.removeAttribute(.backgroundColor, range: all)
        guard let matched else { return }
        // The parser joins words with single spaces, so look for them with any spacing.
        // It also leaves out the personal tag, wherever that is.
        let tags = "(?:\\s+#[mM][eE])*"
        let pattern = matched.split(separator: " ").map { NSRegularExpression.escapedPattern(for: String($0)) }.joined(separator: tags + "\\s+")
        let range = (storage.string as NSString).range(of: pattern + tags + "\\s*$", options: .regularExpression)
        if range.location != NSNotFound {
            storage.addAttribute(.backgroundColor, value: NSColor.systemOrange.withAlphaComponent(0.3), range: range)
        }
    }

    @MainActor final class Coordinator: NSObject, NSTextFieldDelegate {
        var parent: QuickAddField
        init(_ parent: QuickAddField) { self.parent = parent }

        func controlTextDidChange(_ notification: Notification) {
            parent.text = (notification.object as? NSTextField)?.stringValue ?? ""
        }

        func control(_ control: NSControl, textView: NSTextView, doCommandBy command: Selector) -> Bool {
            switch command {
            case #selector(NSResponder.insertNewline(_:)): parent.onSave()
            case #selector(NSResponder.cancelOperation(_:)): parent.onCancel()
            // The way to the list without a mouse.
            case #selector(NSResponder.moveDown(_:)): parent.onDown()
            default: return false
            }
            return true
        }
    }

    /// Takes the cursor every time the box opens.
    private final class FocusedField: NSTextField {
        private var observer: (any NSObjectProtocol)?

        override func viewDidMoveToWindow() {
            super.viewDidMoveToWindow()
            if let observer { NotificationCenter.default.removeObserver(observer) }
            observer = nil
            guard let window else { return }
            observer = NotificationCenter.default.addObserver(
                forName: NSWindow.didBecomeKeyNotification, object: window, queue: .main
            ) { [weak self] _ in
                MainActor.assumeIsolated {
                    guard let self else { return }
                    self.window?.makeFirstResponder(self)
                }
            }
        }
    }
}
