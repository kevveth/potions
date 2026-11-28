import AppKit

extension ReadingStore {
    /// Recomputes the display model every minute and whenever the Mac wakes, so a
    /// Refill or a Reading turning Stale shows up on time without a new Reading.
    /// Call once, at launch. Tests pass their own notification center.
    func startUpdatingDisplay(
        wakeNotifications: NotificationCenter = NSWorkspace.shared.notificationCenter
    ) {
        // The observation lasts as long as the notification center: for the app's
        // lifetime, so its token isn't kept.
        _ = wakeNotifications.addObserver(
            forName: NSWorkspace.didWakeNotification, object: nil, queue: .main
        ) { [weak self] _ in
            MainActor.assumeIsolated { self?.updateDisplay() }
        }
        Task { [weak self] in
            while true {
                try? await Task.sleep(for: .seconds(60))
                guard let self else { return }
                updateDisplay()
            }
        }
    }
}
