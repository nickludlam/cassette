// Cassette — Music client for Subsonic/OpenSubsonic servers
// Copyright (C) 2026 Mathieu Dubart
// Licensed under the Mozilla Public License 2.0.
// See LICENSE file in the project root for full license information.

import Foundation

/// Manages MPNowPlayingInfoCenter and MPRemoteCommandCenter.
/// Active from v1: lockscreen, Control Center, AirPods, Apple Watch.
/// Designed as the direct extension point for CarPlay in v1.2 — no refactor needed.
protocol NowPlayingServiceProtocol: AnyObject, Sendable {
    /// Registers remote command handlers and begins observing PlayerState.
    func start() async

    /// Deregisters all handlers and clears now playing info.
    func stop() async

    /// Late-wired dependency for the remote like command — FavoritesService is built after this
    /// service in AppContainer.
    func setFavoritesService(_ service: any FavoritesServiceProtocol) async

    /// Pushes a full metadata + artwork update, or merges position/rate when artworkURL is nil
    /// (called from PlayerService on track change, play/pause/resume and seek — not on a timer,
    /// so MPNowPlayingInfoCenter extrapolates position between user events).
    func update(with snapshot: NowPlayingSnapshot) async

    /// Merges only the playback rate into the existing nowPlayingInfo dict. For a live stream,
    /// which has no position or duration, this is what tells the lock screen (and CarPlay) that
    /// playback paused or resumed.
    func pushPlaybackRate(_ rate: Float) async
}
