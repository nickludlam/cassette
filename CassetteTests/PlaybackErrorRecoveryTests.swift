// Cassette — Music client for Subsonic/OpenSubsonic servers
// Copyright (C) 2026 Mathieu Dubart
// Licensed under the Mozilla Public License 2.0.
// See LICENSE file in the project root for full license information.

import Testing
@testable import Cassette

@Suite("PlaybackErrorRecovery")
struct PlaybackErrorRecoveryTests {

    @Test("the first error retries, the second fails")
    func retryThenFail() {
        var recovery = PlaybackErrorRecovery(maxRetries: 1)
        #expect(recovery.playbackError() == .retry)
        #expect(recovery.playbackError() == .fail)
    }

    @Test("a healthy playback start resets the retry budget")
    func playbackStartedResetsRetry() {
        var recovery = PlaybackErrorRecovery(maxRetries: 1)
        #expect(recovery.playbackError() == .retry)
        #expect(recovery.playbackError() == .fail)

        recovery.playbackStarted()

        #expect(recovery.playbackError() == .retry)
    }

    @Test("no retries configured fails immediately")
    func noRetries() {
        var recovery = PlaybackErrorRecovery(maxRetries: 0)
        #expect(recovery.playbackError() == .fail)
    }
}
