import SwiftUI

extension View {
    /// Keeps `isOnScreen` true while this view's window is visible on screen. The
    /// menu-bar popover's window is kept while the popover is closed, so onAppear
    /// and onDisappear can't tell whether it is open.
    func trackingWhetherOnScreen(_ isOnScreen: Binding<Bool>) -> some View {
        background(OnScreenReader(isOnScreen: isOnScreen))
    }
}

private struct OnScreenReader: NSViewRepresentable {
    @Binding var isOnScreen: Bool

    func makeNSView(context: Context) -> ReaderView {
        ReaderView()
    }

    func updateNSView(_ view: ReaderView, context: Context) {
        view.report = { isOnScreen in
            if self.isOnScreen != isOnScreen { self.isOnScreen = isOnScreen }
        }
    }

    /// An empty view that watches its window's occlusion state, which macOS updates
    /// when the window is shown, hidden or covered.
    final class ReaderView: NSView {
        var report: (Bool) -> Void = { _ in }

        override func viewDidMoveToWindow() {
            super.viewDidMoveToWindow()
            NotificationCenter.default.removeObserver(self)
            if let window {
                NotificationCenter.default.addObserver(
                    self, selector: #selector(occlusionChanged),
                    name: NSWindow.didChangeOcclusionStateNotification, object: window
                )
            }
            reportSoon()
        }

        @objc private func occlusionChanged(_ notification: Notification) {
            reportSoon()
        }

        /// After the current view update, because reporting changes SwiftUI state.
        private func reportSoon() {
            DispatchQueue.main.async { [weak self] in
                guard let self else { return }
                report(window?.occlusionState.contains(.visible) ?? false)
            }
        }
    }
}
