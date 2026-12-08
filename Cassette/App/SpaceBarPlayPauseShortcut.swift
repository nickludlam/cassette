// Cassette — Music client for Subsonic/OpenSubsonic servers
// Copyright (C) 2026 Mathieu Dubart
// Licensed under the Mozilla Public License 2.0.
// See LICENSE file in the project root for full license information.

#if os(macOS)
import AppKit

/// Keeps the space-bar play/pause shortcut working no matter which view has focus — and even when no
/// window is open at all.
///
/// `CassetteCommands` declares the shortcut as `.keyboardShortcut(.space, modifiers: [])` on the
/// Playback menu. A modifierless menu key equivalent only fires while a window is key and no focused
/// control claims the key, so it stops working as soon as a list, button, or scroll view takes focus —
/// and it never fires after the last window closes. A local event monitor runs before the event is
/// dispatched to any view and still sees it while the app is active with no key window, which removes
/// both dependencies.
///
/// The monitor toggles through `NowPlayingBridge` — wired once in `AppContainer`, so it lives for the
/// whole process — instead of going through a view; the Playback menu item uses the same bridge. The
/// monitor yields to text input (search fields, text fields, editors) so the space bar still types
/// spaces there, and consumes the event everywhere else so no focused control also reacts to it.
enum SpaceBarPlayPauseShortcut {
    private static var monitor: Any?

    /// Installs the monitor once per process. Safe to call repeatedly.
    static func install() {
        guard monitor == nil else { return }
        monitor = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { event in
            guard isSpaceBar(event) else { return event }
            guard !isTyping(event) else { return event }

            // Key equivalents don't auto-repeat; mirror that so holding space doesn't rapidly toggle.
            guard !event.isARepeat else { return nil }

            // App-lifetime route, the same one the menu item uses, so this still works after the
            // main window is closed.
            Task { await NowPlayingBridge.performTogglePlayPause?() }
            return nil
        }
    }

    private static func isSpaceBar(_ event: NSEvent) -> Bool {
        event.charactersIgnoringModifiers == " "
            && event.modifierFlags.intersection([.command, .option, .control, .shift]).isEmpty
    }

    private static func isTyping(_ event: NSEvent) -> Bool {
        guard let responder = event.window?.firstResponder else { return false }
        return responder is NSTextView || responder is NSTextField
    }
}
#endif
