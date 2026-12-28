import BeerbotStore
import Foundation
import ServiceManagement

@MainActor enum LoginItem {
    private static let askedKey = "openAtLoginSet"

    static var isOn: Bool { SMAppService.mainApp.status == .enabled }

    static func set(_ on: Bool) throws {
        if on { try SMAppService.mainApp.register() } else { try SMAppService.mainApp.unregister() }
    }

    /// Switches it on once. After that the choice belongs to the owner.
    static func turnOnFirstTime(store: Store) {
        do {
            guard isInstalled(at: Bundle.main.bundlePath, home: NSHomeDirectory()),
                  try store.state(askedKey) == nil else { return }
            try set(true)
            try store.setState(askedKey, "yes")
        } catch {
            NSLog("Beerbot could not open at login: \(error)")
        }
    }

    /// A test build must not add itself to the login items.
    nonisolated static func isInstalled(at path: String, home: String) -> Bool {
        path.hasPrefix("/Applications/") || path.hasPrefix(home + "/Applications/")
    }
}
