// Cassette — Music client for Subsonic/OpenSubsonic servers
// Copyright (C) 2026 Mathieu Dubart
// Licensed under the Mozilla Public License 2.0.
// See LICENSE file in the project root for full license information.

import Testing
@testable import Cassette

@Suite("BackForwardHistory")
struct BackForwardHistoryTests {

    @Test("a fresh history has nowhere to go forward")
    func freshHistory() {
        let history = BackForwardHistory<[String]>()
        #expect(history.canGoForward == false)
    }

    @Test("Forward restores a path popped by the native back button")
    func nativeBackThenForward() {
        var history = BackForwardHistory<[String]>()
        history.recordChange(current: ["album"], from: 0, to: 1)

        // The detail view's own back chevron pops the path without going through Back.
        history.recordChange(current: [], from: 1, to: 0)

        #expect(history.canGoForward)
        #expect(history.prepareForward() == ["album"])
    }

    @Test("a Back command can be followed by Forward")
    func backThenForward() {
        var history = BackForwardHistory<[String]>()
        history.recordChange(current: ["artist"], from: 0, to: 1)
        history.recordChange(current: ["artist", "album"], from: 1, to: 2)

        history.prepareBack(from: ["artist", "album"])
        // The path change caused by Back itself is ignored.
        history.recordChange(current: ["artist"], from: 2, to: 1)

        #expect(history.prepareForward() == ["artist", "album"])
    }

    @Test("Forward steps through every level Back removed")
    func multipleSteps() {
        var history = BackForwardHistory<[String]>()
        history.recordChange(current: ["a"], from: 0, to: 1)
        history.recordChange(current: ["a", "b"], from: 1, to: 2)
        history.recordChange(current: ["a", "b", "c"], from: 2, to: 3)

        history.prepareBack(from: ["a", "b", "c"])
        history.recordChange(current: ["a", "b"], from: 3, to: 2)
        history.prepareBack(from: ["a", "b"])
        history.recordChange(current: ["a"], from: 2, to: 1)

        #expect(history.prepareForward() == ["a", "b"])
        history.recordChange(current: ["a", "b"], from: 1, to: 2)
        #expect(history.prepareForward() == ["a", "b", "c"])
    }

    @Test("a new push after Back discards the forward trail")
    func newPushClearsForward() {
        var history = BackForwardHistory<[String]>()
        history.recordChange(current: ["album"], from: 0, to: 1)
        history.recordChange(current: [], from: 1, to: 0)
        #expect(history.canGoForward)

        history.recordChange(current: ["artist"], from: 0, to: 1)

        #expect(history.canGoForward == false)
        #expect(history.prepareForward() == nil)
    }

    @Test("Forward at the front of the history does nothing")
    func forwardAtFront() {
        var history = BackForwardHistory<[String]>()
        #expect(history.prepareForward() == nil)
    }
}
