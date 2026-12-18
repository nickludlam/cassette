// Cassette — Music client for Subsonic/OpenSubsonic servers
// Copyright (C) 2026 Mathieu Dubart
// Licensed under the Mozilla Public License 2.0.
// See LICENSE file in the project root for full license information.

import AudioStreaming
import Testing
@testable import Cassette

// A scrub while paused or stopped used to be lost on resume: AudioStreaming does not process
// a seek requested in `.paused`, and resume()'s other paths (cold restore, end of queue)
// ignored the play-bar position entirely.

@Suite("PlayerService.seekDelivery")
struct PlayerSeekDeliveryTests {

    @Test("a running engine receives the seek immediately")
    func runningEngineTakesSeekNow() {
        #expect(PlayerService.seekDelivery(
            engineState: .playing,
            stoppedAtEndOfQueue: false,
            hasPendingRestore: false
        ) == .engine)
        #expect(PlayerService.seekDelivery(
            engineState: .bufferring,
            stoppedAtEndOfQueue: false,
            hasPendingRestore: false
        ) == .engine)
    }

    @Test("a paused engine defers the seek until resume")
    func pausedEngineDefersSeek() {
        #expect(PlayerService.seekDelivery(
            engineState: .paused,
            stoppedAtEndOfQueue: false,
            hasPendingRestore: false
        ) == .deferUntilResume)
    }

    @Test("a cold-restored track moves its pending restore position")
    func coldRestoreUpdatesPendingPosition() {
        #expect(PlayerService.seekDelivery(
            engineState: .ready,
            stoppedAtEndOfQueue: false,
            hasPendingRestore: true
        ) == .updatePendingRestore)
        #expect(PlayerService.seekDelivery(
            engineState: .ready,
            stoppedAtEndOfQueue: false,
            hasPendingRestore: false
        ) == .deferUntilResume)
    }

    @Test("a queue parked at the end defers even if the engine looks ready")
    func endOfQueueAlwaysDefers() {
        #expect(PlayerService.seekDelivery(
            engineState: .ready,
            stoppedAtEndOfQueue: true,
            hasPendingRestore: true
        ) == .deferUntilResume)
        #expect(PlayerService.seekDelivery(
            engineState: .stopped,
            stoppedAtEndOfQueue: true,
            hasPendingRestore: false
        ) == .deferUntilResume)
    }
}

@Suite("PlayerService.endOfQueueResume")
struct EndOfQueueResumeTests {

    @Test("no scrub after the queue ends keeps restarting from track 0")
    func noSeekRestartsQueue() {
        #expect(PlayerService.endOfQueueResume(
            pendingSeek: nil,
            currentIndex: 2,
            queueCount: 3
        ) == .restartQueue)
    }

    @Test("a scrub after the queue ends resumes the current track at that position")
    func seekResumesCurrentTrack() {
        #expect(PlayerService.endOfQueueResume(
            pendingSeek: 42,
            currentIndex: 2,
            queueCount: 3
        ) == .resumeCurrent(trackIndex: 2, position: 42))
    }

    @Test("a scrub to the start still resumes the current track from zero")
    func seekToStartStillResumesCurrentTrack() {
        #expect(PlayerService.endOfQueueResume(
            pendingSeek: 0,
            currentIndex: 1,
            queueCount: 2
        ) == .resumeCurrent(trackIndex: 1, position: 0))
    }

    @Test("a negative target is clamped to zero")
    func negativeSeekIsClamped() {
        #expect(PlayerService.endOfQueueResume(
            pendingSeek: -5,
            currentIndex: 0,
            queueCount: 1
        ) == .resumeCurrent(trackIndex: 0, position: 0))
    }

    @Test("an empty queue or invalid index falls back to restarting")
    func invalidQueueFallsBackToRestart() {
        #expect(PlayerService.endOfQueueResume(
            pendingSeek: 10,
            currentIndex: 0,
            queueCount: 0
        ) == .restartQueue)
        #expect(PlayerService.endOfQueueResume(
            pendingSeek: 10,
            currentIndex: 3,
            queueCount: 3
        ) == .restartQueue)
    }
}
