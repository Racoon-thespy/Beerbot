import AppKit

/// Notices the cursor being pushed into the top-right corner of any screen.
@MainActor final class CornerWatcher {
    private let onHit: (NSScreen) -> Void
    private let onLeave: () -> Void
    private var monitors: [Any] = []
    private var wait: Timer?
    private var isInCorner = false
    private var screen: NSScreen?

    init(onHit: @escaping (NSScreen) -> Void, onLeave: @escaping () -> Void) {
        self.onHit = onHit
        self.onLeave = onLeave
    }

    func start() {
        guard monitors.isEmpty else { return }
        // Watching the mouse needs no permission. Only moves count, so dragging a file there does nothing.
        let elsewhere = NSEvent.addGlobalMonitorForEvents(matching: .mouseMoved) { [weak self] _ in
            MainActor.assumeIsolated { self?.cursorMoved() }
        }
        let here = NSEvent.addLocalMonitorForEvents(matching: .mouseMoved) { [weak self] event in
            MainActor.assumeIsolated { self?.cursorMoved() }
            return event
        }
        monitors = [elsewhere, here].compactMap { $0 }
    }

    func stop() {
        monitors.forEach(NSEvent.removeMonitor)
        monitors = []
        wait?.invalidate()
        wait = nil
    }

    private func cursorMoved() {
        let screens = NSScreen.screens
        let hit = CornerGeometry.screenIndex(cornerHitBy: NSEvent.mouseLocation, screens: screens.map(\.frame), inset: 2)
        guard let hit else {
            wait?.invalidate()
            wait = nil
            if isInCorner {
                isInCorner = false
                onLeave()
            }
            return
        }
        guard !isInCorner, wait == nil else { return }
        screen = screens[hit]
        wait = .scheduledTimer(withTimeInterval: 0.15, repeats: false) { [weak self] _ in
            MainActor.assumeIsolated {
                guard let self, let screen = self.screen else { return }
                self.wait = nil
                self.isInCorner = true
                self.onHit(screen)
            }
        }
    }
}
