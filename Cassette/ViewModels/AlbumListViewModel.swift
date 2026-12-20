// Cassette — Music client for Subsonic/OpenSubsonic servers
// Copyright (C) 2026 Mathieu Dubart
// Licensed under the Mozilla Public License 2.0.
// See LICENSE file in the project root for full license information.

import Observation
import OSLog
import SwiftSonic

@Observable
@MainActor
final class AlbumListViewModel {
    static let pageSize = 100

    private(set) var albums: [AlbumID3] = []
    private(set) var isLoading = false
    private(set) var isLoadingMore = false
    private(set) var hasMore = false
    /// True when the selected sort has no complete server ordering and had to be sorted client-side.
    private(set) var requiresClientSorting = false
    var error: UserFacingError?
    var loadMoreError: UserFacingError?

    private let libraryService: any LibraryServiceProtocol
    private var loadedSort: AlbumSort?
    private var generation = 0
    private var nextOffset = 0

    init(libraryService: any LibraryServiceProtocol) {
        self.libraryService = libraryService
    }

    func load(sort: AlbumSort) async {
        Logger.boot.notice("🟣 AlbumListViewModel.load(sort: \(sort.rawValue, privacy: .public)) called")
        generation += 1
        let currentGeneration = generation
        let sortChanged = loadedSort != sort
        loadedSort = sort

        if sortChanged {
            albums = []
            hasMore = false
            requiresClientSorting = false
            loadMoreError = nil
            nextOffset = 0
        }
        isLoading = true
        isLoadingMore = false
        error = nil
        defer {
            if currentGeneration == generation {
                isLoading = false
            }
        }
        do {
            if let page = try await libraryService.albumPage(sort: sort, offset: 0, size: Self.pageSize) {
                guard currentGeneration == generation else { return }
                Logger.boot.notice("🟣 albumPage(\(sort.rawValue, privacy: .public)) returned \(page.count, privacy: .public) items")
                albums = page
                hasMore = page.count == Self.pageSize
                requiresClientSorting = false
                nextOffset = page.count
            } else {
                let result = try await libraryService.allAlbums()
                guard currentGeneration == generation else { return }
                Logger.boot.notice("🟣 allAlbums() returned \(result.count, privacy: .public) items")
                albums = result
                hasMore = false
                requiresClientSorting = true
                nextOffset = result.count
            }
        } catch {
            guard currentGeneration == generation else { return }
            if error is CancellationError || Task.isCancelled { return }
            Logger.boot.error("🔴 AlbumListViewModel load failed: \(error, privacy: .public)")
            self.error = UserFacingError.from(error)
            albums = []
            hasMore = false
        }
    }

    func loadNextPage(sort: AlbumSort) async {
        guard loadedSort == sort, hasMore, !isLoading, !isLoadingMore else { return }
        isLoadingMore = true
        loadMoreError = nil
        let currentGeneration = generation
        defer {
            if currentGeneration == generation {
                isLoadingMore = false
            }
        }
        do {
            guard let page = try await libraryService.albumPage(
                sort: sort,
                offset: nextOffset,
                size: Self.pageSize
            ) else {
                guard currentGeneration == generation else { return }
                hasMore = false
                return
            }
            guard currentGeneration == generation else { return }
            let existing = Set(albums.map(\.id))
            let newAlbums = page.filter { !existing.contains($0.id) }
            albums.append(contentsOf: newAlbums)
            nextOffset += page.count
            hasMore = page.count == Self.pageSize && !newAlbums.isEmpty
        } catch {
            guard currentGeneration == generation else { return }
            if error is CancellationError || Task.isCancelled { return }
            Logger.boot.error("🔴 AlbumListViewModel load-next-page failed: \(error, privacy: .public)")
            loadMoreError = UserFacingError.from(error)
        }
    }
}
