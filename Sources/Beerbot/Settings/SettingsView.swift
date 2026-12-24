import AppKit
import BeerbotStore
import Carbon.HIToolbox
import SwiftUI

func exportToFile(_ url: URL, store: Store) throws {
    try store.exportJSON().write(to: url, options: .atomic)
}

extension Shortcut {
    private static let savedKey = "shortcut"

    static func saved(in store: Store) throws -> Shortcut {
        guard let text = try store.state(savedKey) else { return .standard }
        return (try? JSONDecoder().decode(Shortcut.self, from: Data(text.utf8))) ?? .standard
    }

    func save(in store: Store) throws {
        try store.setState(Self.savedKey, String(decoding: JSONEncoder().encode(self), as: UTF8.self))
    }

    init(event: NSEvent) {
        let flags: [(NSEvent.ModifierFlags, Int)] = [(.control, controlKey), (.option, optionKey), (.shift, shiftKey), (.command, cmdKey)]
        let modifiers = flags.reduce(0) { event.modifierFlags.contains($1.0) ? $0 | $1.1 : $0 }
        self.init(keyCode: UInt32(event.keyCode), modifiers: UInt32(modifiers))
    }

    func label(key: String) -> String {
        let signs = [(controlKey, "⌃"), (optionKey, "⌥"), (shiftKey, "⇧"), (cmdKey, "⌘")]
        return signs.reduce("") { modifiers & UInt32($1.0) != 0 ? $0 + $1.1 : $0 } + key.uppercased()
    }

    /// The key's name on the keyboard in use now.
    var keyName: String {
        if keyCode == UInt32(kVK_Space) { return Copy.space }
        guard let source = TISCopyCurrentASCIICapableKeyboardLayoutInputSource()?.takeRetainedValue(),
              let pointer = TISGetInputSourceProperty(source, kTISPropertyUnicodeKeyLayoutData) else { return "?" }
        let data = Unmanaged<CFData>.fromOpaque(pointer).takeUnretainedValue() as Data
        var dead: UInt32 = 0, length = 0, chars = [UniChar](repeating: 0, count: 4)
        data.withUnsafeBytes {
            _ = UCKeyTranslate(
                $0.bindMemory(to: UCKeyboardLayout.self).baseAddress!, UInt16(keyCode), UInt16(kUCKeyActionDisplay), 0,
                UInt32(LMGetKbdType()), OptionBits(kUCKeyTranslateNoDeadKeysMask), &dead, 4, &length, &chars)
        }
        return length > 0 ? String(utf16CodeUnits: chars, count: length) : "?"
    }
}

struct SettingsView: View {
    let app: AppModel
    let store: Store
    @State var shortcut: Shortcut
    /// Tries a new shortcut and keeps the old one if it cannot be used.
    let onShortcut: (Shortcut) throws -> Void

    @State private var opensAtLogin = LoginItem.isOn
    @State private var recorder: Any?
    @State private var problem: String?

    var body: some View {
        Form {
            LabeledContent(Copy.quickAddShortcut) {
                Button(recorder == nil ? shortcut.label(key: shortcut.keyName) : Copy.pressKeys) { recorder == nil ? record() : stop() }
            }
            Toggle(Copy.openAtLogin, isOn: $opensAtLogin)
                .onChange(of: opensAtLogin) { _, on in
                    guard on != LoginItem.isOn else { return }
                    attempt { try LoginItem.set(on) }
                    opensAtLogin = LoginItem.isOn
                }
            LabeledContent(Copy.calendar) {
                if app.hasCalendarAccess {
                    Text(Copy.connected).foregroundStyle(.secondary)
                } else {
                    Button(Copy.connect) {
                        Task {
                            try? await app.connectCalendar()
                            // macOS only asks once. After a no, it has to be changed there.
                            if !app.hasCalendarAccess { problem = Copy.calendarRefused }
                        }
                    }
                }
            }
            LabeledContent(Copy.tasks) { Button(Copy.export) { export() } }
            if let problem { Text(problem).font(.callout).foregroundStyle(.red) }
            Button(Copy.quit) { NSApp.terminate(nil) }
        }
        .formStyle(.grouped)
        .frame(width: 400, height: 330)
        .onDisappear(perform: stop)
    }

    private func record() {
        problem = nil
        recorder = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { event in
            MainActor.assumeIsolated {
                stop()
                guard event.keyCode != UInt16(kVK_Escape) else { return }
                let new = Shortcut(event: event)
                attempt {
                    try onShortcut(new)
                    shortcut = new
                }
            }
            return nil
        }
    }

    private func stop() {
        if let recorder { NSEvent.removeMonitor(recorder) }
        recorder = nil
    }

    private func export() {
        let panel = NSSavePanel()
        panel.nameFieldStringValue = Copy.exportFile
        panel.allowedContentTypes = [.json]
        guard panel.runModal() == .OK, let url = panel.url else { return }
        attempt { try exportToFile(url, store: store) }
    }

    private func attempt(_ change: () throws -> Void) {
        do {
            try change()
            problem = nil
        } catch {
            problem = error.localizedDescription
        }
    }
}

@MainActor final class SettingsWindow {
    private var window: NSWindow?

    func show(_ view: SettingsView) {
        let window = window ?? NSWindow(contentRect: .zero, styleMask: [.titled, .closable], backing: .buffered, defer: false)
        window.isReleasedWhenClosed = false
        window.title = Copy.settings
        if !window.isVisible {
            window.contentViewController = NSHostingController(rootView: view)
            window.center()
        }
        self.window = window
        NSApp.activate()
        window.makeKeyAndOrderFront(nil)
    }
}
