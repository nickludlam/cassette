// Cassette — Music client for Subsonic/OpenSubsonic servers
// Copyright (C) 2026 Mathieu Dubart
// Licensed under the Mozilla Public License 2.0.
// See LICENSE file in the project root for full license information.

#if os(macOS)
import AppKit

/// Routes a mouse's extra Back/Forward buttons to the main window's navigation stack.
///
/// AppKit reports the two thumb buttons as `otherMouseDown` with `buttonNumber` 3 and 4 (the
/// hardware's "button 4" and "button 5"). Nothing in a SwiftUI hierarchy claims those events, so
/// without a monitor they are dropped. A local event monitor runs while the app is active and sees
/// them before any view, whatever has focus.
///
/// The monitor only posts the same notifications the Back/Forward menu commands use. The root view
/// owns the navigation stack and decides whether there is anything to pop or restore; with no main
/// window open there is no observer and the event is simply consumed.
enum MouseNavigationButtons {
    private static var monitor: Any?

    private static let backButtonNumber: Int = 3
    private static let forwardButtonNumber: Int = 4

    /// Installs the monitor once per process. Safe to call repeatedly.
    static func install() {
        guard monitor == nil else { return }
        monitor = NSEvent.addLocalMonitorForEvents(matching: [.otherMouseDown, .otherMouseUp]) { event in
            let notification: Notification.Name?
            switch event.buttonNumber {
            case backButtonNumber:
                notification = .cassetteNavigateBack
            case forwardButtonNumber:
                notification = .cassetteNavigateForward
            default:
                return event
            }

            // Act on the press, not the release: one notification per click, and no wait for the
            // user to lift the button. The matching mouse-up is still swallowed so it cannot reach
            // an unrelated control, but posts nothing.
            if event.type == .otherMouseDown, let notification {
                // Carry the window so only the root view that received the click navigates. A
                // settings window, the mini player, or a sheet must not move the main stack.
                NotificationCenter.default.post(name: notification, object: event.window)
            }
            return nil
        }
    }
}
#endif
