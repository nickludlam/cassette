// Cassette — Music client for Subsonic/OpenSubsonic servers
// Copyright (C) 2026 Mathieu Dubart
// Licensed under the Mozilla Public License 2.0.
// See LICENSE file in the project root for full license information.

import Testing
import Foundation
import SwiftSonic
@testable import Cassette

final class PagedAlbumTestLibraryService: LibraryServiceProtocol, @unchecked Sendable {
    struct Unused: Error {}

    var pages: [AlbumSort: [[AlbumID3]]] = [:]
    var fullAlbums: [AlbumID3] = []
    var pageError: Error?
    var pageCalls: [(sort: AlbumSort, offset: Int, size: Int)] = []
    var fullCalls = 0

    func albumPage(sort: AlbumSort, offset: Int, size: Int) async throws -> [AlbumID3]? {
        pageCalls.append((sort, offset, size))
        if let pageError { throw pageError }
        guard let sortPages = pages[sort] else { return nil }
        let index = offset / size
        return index < sortPages.count ? sortPages[index] : []
    }

    func allAlbums() async throws -> [AlbumID3] {
        fullCalls += 1
        return fullAlbums
    }

    func coverArtURL(id: String, size: Int?) async -> URL? { nil }
    func streamURL(songId: String) async -> URL? { nil }
    func findArtist(byName name: String) async -> ArtistID3? { nil }
    func scrobble(songId: String, submission: Bool) async {}
    func artists() async throws -> [ArtistIndex] { throw Unused() }
    func artist(id: String) async throws -> ArtistID3 { throw Unused() }
    func album(id: String) async throws -> AlbumID3 { throw Unused() }
    func fetchAllTracks(forArtistID artistID: String) async throws -> [DisplayableSong] { throw Unused() }
    func playlists() async throws -> [Playlist] { throw Unused() }
    func playlist(id: String) async throws -> PlaylistWithSongs { throw Unused() }
    func search(_ query: String) async throws -> SearchResult3 { throw Unused() }
    func star(songIds: [String], albumIds: [String], artistIds: [String]) async throws { throw Unused() }
    func unstar(songIds: [String], albumIds: [String], artistIds: [String]) async throws { throw Unused() }
    func getStarred2() async throws -> Starred2 { throw Unused() }
    func recentlyAddedAlbums(size: Int) async throws -> [AlbumID3] { throw Unused() }
    func allSongs(offset: Int, count: Int) async throws -> [Song] { throw Unused() }
    func recentlyPlayedAlbums(size: Int) async throws -> [AlbumID3] { throw Unused() }
    func mostPlayedAlbums(size: Int) async throws -> [AlbumID3] { throw Unused() }
    func randomSongs(size: Int) async throws -> [Song] { throw Unused() }
    func songsByGenre(_ genre: String, count: Int) async throws -> [Song] { throw Unused() }
    func smartShuffleQueue(targetSize: Int) async throws -> [DisplayableSong] { throw Unused() }
    func similarBackfillQueue(targetSize: Int, excludedIds: Set<String>) async throws -> [DisplayableSong] { throw Unused() }
    func savePlayQueue(songIds: [String], currentIndex: Int, positionSeconds: Double) async throws { throw Unused() }
    func getPlayQueue() async throws -> SavedPlayQueue? { throw Unused() }
    func getArtistInfo(forArtistID artistID: String, count: Int) async throws -> ArtistInfo { throw Unused() }
    func getArtistMBID(forArtistID artistID: String) async throws -> String? { throw Unused() }
    func topSongs(artist: String, count: Int) async throws -> [DisplayableSong] { throw Unused() }
    func instantMix(from seed: InstantMixSeed, count: Int) async throws -> [DisplayableSong] { throw Unused() }
}

@Suite("AlbumListViewModel paging")
struct AlbumListViewModelPagingTests {

    private func albums(prefix: String, count: Int) -> [AlbumID3] {
        (0..<count).map { index in
            AlbumID3(id: "\(prefix)-\(index)", name: "\(prefix)-\(index)", songCount: 10, duration: 2400)
        }
    }

    @Test("loads only the first page, then appends on demand")
    func loadsPagesOnDemand() async throws {
        let service = PagedAlbumTestLibraryService()
        let firstPage = albums(prefix: "a", count: AlbumListViewModel.pageSize)
        let secondPage = albums(prefix: "b", count: 20)
        service.pages[.recentlyAdded] = [firstPage, secondPage]
        let vm = AlbumListViewModel(libraryService: service)

        await vm.load(sort: .recentlyAdded)
        #expect(vm.albums.map(\.id) == firstPage.map(\.id))
        #expect(vm.hasMore)
        #expect(!vm.requiresClientSorting)
        #expect(service.pageCalls.count == 1)
        #expect(service.pageCalls.last?.offset == 0)
        #expect(service.pageCalls.last?.size == AlbumListViewModel.pageSize)
        #expect(service.fullCalls == 0)

        await vm.loadNextPage(sort: .recentlyAdded)
        #expect(vm.albums.map(\.id) == (firstPage + secondPage).map(\.id))
        #expect(!vm.hasMore)
        #expect(service.pageCalls.count == 2)
        #expect(service.pageCalls.last?.offset == AlbumListViewModel.pageSize)
    }

    @Test("changing sort resets the list and asks the server for the new ordering")
    func sortChangeResetsPages() async throws {
        let service = PagedAlbumTestLibraryService()
        let recent = albums(prefix: "recent", count: 2)
        let named = albums(prefix: "name", count: 3)
        service.pages[.recentlyAdded] = [recent]
        service.pages[.name] = [named]
        let vm = AlbumListViewModel(libraryService: service)

        await vm.load(sort: .recentlyAdded)
        await vm.load(sort: .name)
        #expect(vm.albums.map(\.id) == named.map(\.id))
        #expect(!vm.hasMore)
        #expect(service.pageCalls.map(\.sort) == [.recentlyAdded, .name])
        #expect(service.pageCalls.last?.offset == 0)
    }

    @Test("falls back to the full library when a sort cannot be paged")
    func fallsBackToFullLibrary() async throws {
        let service = PagedAlbumTestLibraryService()
        let all = albums(prefix: "all", count: 5)
        service.fullAlbums = all
        let vm = AlbumListViewModel(libraryService: service)

        await vm.load(sort: .genre)
        #expect(vm.albums.map(\.id) == all.map(\.id))
        #expect(vm.requiresClientSorting)
        #expect(!vm.hasMore)
        #expect(service.fullCalls == 1)
    }

    @Test("a failed next page keeps loaded albums and surfaces the error")
    func nextPageFailureKeepsAlbums() async throws {
        let service = PagedAlbumTestLibraryService()
        let firstPage = albums(prefix: "a", count: AlbumListViewModel.pageSize)
        service.pages[.recentlyAdded] = [firstPage, albums(prefix: "b", count: 1)]
        let vm = AlbumListViewModel(libraryService: service)

        await vm.load(sort: .recentlyAdded)
        service.pageError = PagedAlbumTestLibraryService.Unused()
        await vm.loadNextPage(sort: .recentlyAdded)
        #expect(vm.albums.count == AlbumListViewModel.pageSize)
        #expect(vm.loadMoreError != nil)
        #expect(vm.hasMore)

        service.pageError = nil
        await vm.loadNextPage(sort: .recentlyAdded)
        #expect(vm.albums.count == AlbumListViewModel.pageSize + 1)
        #expect(vm.loadMoreError == nil)
        #expect(!vm.hasMore)
    }

    @Test("a cancelled load clears loading instead of leaving the spinner up")
    func cancelledLoadClearsLoading() async throws {
        let service = PagedAlbumTestLibraryService()
        service.pageError = CancellationError()
        let vm = AlbumListViewModel(libraryService: service)

        await vm.load(sort: .recentlyAdded)
        #expect(!vm.isLoading)
        #expect(vm.error == nil)
        #expect(vm.albums.isEmpty)
    }
}
