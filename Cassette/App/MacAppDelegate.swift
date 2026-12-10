// Cassette — Music client for Subsonic/OpenSubsonic servers
// Copyright (C) 2026 Mathieu Dubart
// Licensed under the Mozilla Public License 2.0.
// See LICENSE file in the project root for full license information.

#if os(macOS)
import AppKit

/// macOS process-lifetime hooks.
///
/// The space-bar shortcut is installed here rather than from a view's `onAppear`: it must work
/// whenever the app is active, including with no window open, and a view only exists once a window
/// has appeared. Installation is idempotent.
final class MacAppDelegate: NSObject, NSApplicationDelegate {
    func applicationDidFinishLaunching(_ notification: Notification) {
        SpaceBarPlayPauseShortcut.install()
    }
}
#endif
