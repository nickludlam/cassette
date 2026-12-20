// Cassette — Music client for Subsonic/OpenSubsonic servers
// Copyright (C) 2026 Mathieu Dubart
// Licensed under the Mozilla Public License 2.0.
// See LICENSE file in the project root for full license information.

import Testing
import Foundation
import SwiftSonic
@testable import Cassette

// MARK: - normalizeArtistName

@Suite("LibraryService — normalizeArtistName")
struct LibraryServiceNormalizationTests {

    @Test("strips leading and trailing whitespace")
    func stripsWhitespace() {
        #expect(LibraryService.normalizeArtistName("  Beatles  ") == "beatles")
    }

    @Test("lowercases ASCII")
    func lowercases() {
        #expect(LibraryService.normalizeArtistName("JAY-Z") == "jay-z")
    }

    @Test("folds diacritics")
    func foldsDiacritics() {
        #expect(LibraryService.normalizeArtistName("Stromaë") == "stromae")
        #expect(LibraryService.normalizeArtistName("Sigur Rós") == "sigur ros")
    }

    @Test("combines lowercasing, diacritics folding and trimming")
    func combined() {
        #expect(LibraryService.normalizeArtistName(" Sigur Rós ") == "sigur ros")
        #expect(LibraryService.normalizeArtistName("  Björk  ") == "bjork")
    }

    @Test("already-normalized string is unchanged")
    func idempotent() {
        let normalized = "the beatles"
        #expect(LibraryService.normalizeArtistName(normalized) == normalized)
    }
}

@Suite("LibraryService — album paging")
struct LibraryServiceAlbumPagingTests {

    private func album(_ id: String) -> AlbumID3 {
        AlbumID3(id: id, name: id, songCount: 10, duration: 2400)
    }

    @Test("only complete orderings page server-side")
    func serverListTypeMapping() {
        #expect(LibraryService.serverListType(for: .recentlyAdded)?.rawValue == "newest")
        #expect(LibraryService.serverListType(for: .name)?.rawValue == "alphabeticalByName")
        #expect(LibraryService.serverListType(for: .artist)?.rawValue == "alphabeticalByArtist")
        for sort in [AlbumSort.releaseYear, .mostPlayed, .recentlyPlayed, .genre, .starred, .rating] {
            #expect(LibraryService.serverListType(for: sort) == nil, "\(sort) should use the full-library path")
        }
    }

    @Test("collects every page in server order and advances by actual page size")
    func collectsAllPages() async throws {
        let first = [album("a"), album("b")]
        let second = [album("c")]
        var offsets: [Int] = []
        let albums = try await LibraryService.collectAllPages { offset in
            offsets.append(offset)
            // Emulate a server that caps pages at two albums despite the requested size.
            switch offset {
            case 0: return first
            case 2: return second
            default: return []
            }
        }
        #expect(albums.map(\.id) == ["a", "b", "c"])
        #expect(offsets == [0, 2, 3])
    }

    @Test("stops when a server ignores offset and repeats a page")
    func stopsOnRepeatedPage() async throws {
        let repeated = [album("a")]
        var calls = 0
        let albums = try await LibraryService.collectAllPages { _ in
            calls += 1
            return repeated
        }
        #expect(albums.map(\.id) == ["a"])
        #expect(calls == 2)
    }

    @Test("skips albums repeated across page boundaries")
    func deduplicatesAcrossPages() async throws {
        let first = [album("a"), album("b")]
        let second = [album("b"), album("c")]
        let albums = try await LibraryService.collectAllPages { offset in
            switch offset {
            case 0: return first
            case 2: return second
            default: return []
            }
        }
        #expect(albums.map(\.id) == ["a", "b", "c"])
    }
}

@Suite("Playback report")
struct PlaybackReportTests {

    @Test("keeps OpenSubsonic playback state names stable")
    func stateNames() {
        #expect(PlaybackReportState.allCases.map(\.rawValue) == ["starting", "playing", "paused", "stopped"])
        #expect(PlaybackReportState.allCases.map { LibraryService.swiftSonicPlaybackReportState(for: $0).rawValue } == PlaybackReportState.allCases.map(\.rawValue))
    }

    @Test("converts finite playback positions to non-negative milliseconds")
    func positionMilliseconds() {
        #expect(PlayerService.playbackReportPositionMilliseconds(263.964) == 263_964)
        #expect(PlayerService.playbackReportPositionMilliseconds(-1) == 0)
        #expect(PlayerService.playbackReportPositionMilliseconds(.infinity) == 0)
        #expect(PlayerService.playbackReportPositionMilliseconds(.nan) == 0)
        #expect(PlayerService.playbackReportPositionMilliseconds(.greatestFiniteMagnitude) == Int.max)
    }
}
