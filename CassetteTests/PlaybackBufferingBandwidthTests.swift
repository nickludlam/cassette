// Cassette — Music client for Subsonic/OpenSubsonic servers
// Copyright (C) 2026 Mathieu Dubart
// Licensed under the Mozilla Public License 2.0.
// See LICENSE file in the project root for full license information.

import Testing
@testable import Cassette

@Suite("PlayerService buffering configuration")
struct PlaybackBufferingConfigurationTests {

    @Test("seek grace is the zero-data silence budget, not a pre-roll target")
    func seekGraceUsesDefaultTimeout() {
        #expect(PlayerService.streamBufferingThresholds.gracePeriodAfterSeekInSeconds == 0.5)
    }

    @Test("post-underrun refill stays well below six seconds of forced silence")
    func postUnderrunThresholdAvoidsLongDeadAir() {
        let postUnderrun = PlayerService.streamBufferingThresholds.secondsRequiredToStartPlayingAfterBufferUnderrun
        #expect(postUnderrun == 3)
        #expect(postUnderrun < 6)
        #expect(postUnderrun >= 1)
    }

    @Test("ring buffer and initial start thresholds stay intact")
    func ringBufferConfigurationUnchanged() {
        let thresholds = PlayerService.streamBufferingThresholds
        #expect(thresholds.bufferSizeInSeconds == 20)
        #expect(thresholds.secondsRequiredToStartPlaying == 1)
        #expect(thresholds.flushQueueOnSeek == true)
    }
}

@Suite("PlayerService background download gate")
struct BackgroundDownloadGateTests {

    @Test("cache and prefetch downloads only run when engine and transport both play")
    func runsOnlyWhileActivelyPlaying() {
        #expect(PlayerService.shouldRunBackgroundDownload(isEnginePlaying: true, playbackState: .playing))
    }

    @Test("engine buffering or non-playing engine blocks downloads even while transport says playing")
    func blocksWhenEngineIsNotPlaying() {
        #expect(!PlayerService.shouldRunBackgroundDownload(isEnginePlaying: false, playbackState: .playing))
    }

    @Test("paused, loading, idle and error transport states block downloads even if engine reports playing")
    func blocksWhenTransportIsNotPlaying() {
        for state: PlaybackState in [.idle, .loading, .paused, .error(.timeout)] {
            #expect(!PlayerService.shouldRunBackgroundDownload(isEnginePlaying: true, playbackState: state))
            #expect(!PlayerService.shouldRunBackgroundDownload(isEnginePlaying: false, playbackState: state))
        }
    }

    @Test("crossfade window alone cannot trigger prefetch while stream is buffering")
    func prefetchThresholdCannotOverrideBuffering() {
        let remaining = 5.0
        let crossfadeDuration = 5.0
        #expect(PlayerService.shouldSchedulePrefetch(crossfadeDuration: crossfadeDuration, remaining: remaining))
        #expect(!PlayerService.shouldRunBackgroundDownload(isEnginePlaying: false, playbackState: .playing))
    }
}
