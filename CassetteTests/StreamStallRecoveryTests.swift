// Cassette — Music client for Subsonic/OpenSubsonic servers
// Copyright (C) 2026 Mathieu Dubart
// Licensed under the Mozilla Public License 2.0.
// See LICENSE file in the project root for full license information.

import Testing
@testable import Cassette

@Suite("StreamStallRecovery")
struct StreamStallRecoveryTests {

    @Test("the first stall retries, the second fails")
    func retryThenFail() {
        var recovery = StreamStallRecovery(maxRetries: 1)
        #expect(recovery.streamStalled() == .retry)
        #expect(recovery.streamStalled() == .fail)
    }

    @Test("a track that starts gets its retry back")
    func playbackStartedResetsRetry() {
        var recovery = StreamStallRecovery(maxRetries: 1)
        #expect(recovery.streamStalled() == .retry)
        #expect(recovery.streamStalled() == .fail)

        recovery.playbackStarted()

        #expect(recovery.streamStalled() == .retry)
    }

    @Test("no retries configured fails immediately")
    func noRetries() {
        var recovery = StreamStallRecovery(maxRetries: 0)
        #expect(recovery.streamStalled() == .fail)
    }
}
