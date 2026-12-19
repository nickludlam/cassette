// Cassette — Music client for Subsonic/OpenSubsonic servers
// Copyright (C) 2026 Mathieu Dubart
// Licensed under the Mozilla Public License 2.0.
// See LICENSE file in the project root for full license information.

/// Decides how to recover when AudioStreaming reports a playback error.
///
/// Seeking a compressed stream can make the decoder reject a partial frame; reopening the
/// source at the last position recovers from that without bothering the user. The attempt is
/// bounded to one per playback start so a broken source still surfaces an error instead of
/// looping.
nonisolated struct PlaybackErrorRecovery {
    nonisolated enum Action: Equatable {
        case retry
        case fail
    }

    private let maxRetries: Int
    private var retriesRemaining: Int

    init(maxRetries: Int = 1) {
        self.maxRetries = maxRetries
        self.retriesRemaining = maxRetries
    }

    /// Playback reached `.playing`, so a later error gets its own retry.
    mutating func playbackStarted() {
        retriesRemaining = maxRetries
    }

    /// AudioStreaming reported an error. Returns what the player should do next.
    mutating func playbackError() -> Action {
        guard retriesRemaining > 0 else { return .fail }
        retriesRemaining -= 1
        return .retry
    }
}
