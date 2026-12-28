import Carbon.HIToolbox
import Foundation

struct Shortcut: Codable, Equatable {
    var keyCode: UInt32
    /// Carbon modifier flags.
    var modifiers: UInt32

    /// Option+B
    static let standard = Shortcut(keyCode: UInt32(kVK_ANSI_B), modifiers: UInt32(optionKey))
}

enum HotKeyError: LocalizedError, Equatable {
    case needsModifier
    case taken

    var errorDescription: String? {
        switch self {
        case .needsModifier: Copy.shortcutNeedsModifier
        case .taken: Copy.shortcutTaken
        }
    }
}

/// One shortcut that works in every app. This macOS call needs no permission.
@MainActor final class HotKey {
    private var key: EventHotKeyRef?
    private var current: Shortcut?
    private var handler: EventHandlerRef?
    private var action: () -> Void = {}

    func register(_ s: Shortcut, action: @escaping () -> Void) throws {
        // Shift alone would swallow a capital letter in every app.
        guard s.modifiers & UInt32(controlKey | optionKey | cmdKey) != 0 else { throw HotKeyError.needsModifier }
        guard s != current else { return self.action = action }
        installHandler()
        var new: EventHotKeyRef?
        let id = EventHotKeyID(signature: 0x4245_4552, id: 1) // "BEER"
        guard RegisterEventHotKey(s.keyCode, s.modifiers, id, GetEventDispatcherTarget(), 0, &new) == noErr else {
            throw HotKeyError.taken
        }
        // The old one is only let go once the new one works.
        unregister()
        key = new
        current = s
        self.action = action
    }

    func unregister() {
        if let key { UnregisterEventHotKey(key) }
        key = nil
        current = nil
    }

    private func installHandler() {
        guard handler == nil else { return }
        var type = EventTypeSpec(eventClass: OSType(kEventClassKeyboard), eventKind: UInt32(kEventHotKeyPressed))
        InstallEventHandler(GetEventDispatcherTarget(), { _, _, context in
            let hotKey = Unmanaged<HotKey>.fromOpaque(context!).takeUnretainedValue()
            MainActor.assumeIsolated { hotKey.action() }
            return noErr
        }, 1, &type, Unmanaged.passUnretained(self).toOpaque(), &handler)
    }

    isolated deinit {
        unregister()
        if let handler { RemoveEventHandler(handler) }
    }
}
