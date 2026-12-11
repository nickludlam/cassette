// Cassette — Music client for Subsonic/OpenSubsonic servers
// Copyright (C) 2026 Mathieu Dubart
// Licensed under the Mozilla Public License 2.0.
// See LICENSE file in the project root for full license information.

/// Decides how to recover when a queue track stays in AudioStreaming's buffering state.
///
/// A stream that never delivers enough data does not produce an AudioStreaming error — the
/// player simply stays in `bufferring` forever. One fresh attempt covers the common case (a
/// stale connection or a request the server forgot about); after that the stall has to become
/// visible instead of leaving the transport pretending to play.
nonisolated struct StreamStallRecovery {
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

    /// A track actually started, so a later stall is entitled to its own retry.
    mutating func playbackStarted() {
        retriesRemaining = maxRetries
    }

    /// The stream has been buffering for too long. Returns what the player should do next.
    mutating func streamStalled() -> Action {
        guard retriesRemaining > 0 else { return .fail }
        retriesRemaining -= 1
        return .retry
    }
}
