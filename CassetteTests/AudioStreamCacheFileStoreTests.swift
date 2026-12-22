// Cassette — Music client for Subsonic/OpenSubsonic servers
// Copyright (C) 2026 Mathieu Dubart
// Licensed under the Mozilla Public License 2.0.
// See LICENSE file in the project root for full license information.

import Testing
import Foundation
import SwiftData
@testable import Cassette

@Suite("AudioStreamCache file-backed storage")
@MainActor
struct AudioStreamCacheFileStoreTests {

    private struct Fixture {
        let root: URL
        let cacheDir: URL
        let incomingDir: URL
        let cache: AudioStreamCache
        let container: ModelContainer
    }

    private func makeFixture(maxTracks: Int = 10) throws -> Fixture {
        let root = FileManager.default.temporaryDirectory
            .appendingPathComponent("cassette-cache-tests-\(UUID().uuidString)", isDirectory: true)
        let cacheDir = root.appendingPathComponent("cache", isDirectory: true)
        let incomingDir = root.appendingPathComponent("incoming", isDirectory: true)
        try FileManager.default.createDirectory(at: incomingDir, withIntermediateDirectories: true)
        let container = try ModelContainer.cassette(inMemory: true)
        let cache = AudioStreamCache(modelContainer: container, maxTracks: maxTracks, cacheDirectory: cacheDir)
        return Fixture(root: root, cacheDir: cacheDir, incomingDir: incomingDir, cache: cache, container: container)
    }

    private func writeTempFile(_ fixture: Fixture, name: String, bytes: Int) throws -> (url: URL, inode: Int64) {
        let url = fixture.incomingDir.appendingPathComponent(name)
        var bytesArray = [UInt8](repeating: 0xA5, count: bytes)
        bytesArray[0] = 0x49
        try Data(bytesArray).write(to: url)
        let inode = (try FileManager.default.attributesOfItem(atPath: url.path)[.systemFileNumber] as? NSNumber)?.int64Value ?? -1
        #expect(inode > 0)
        return (url, inode)
    }

    private func inode(of url: URL) throws -> Int64 {
        ((try FileManager.default.attributesOfItem(atPath: url.path)[.systemFileNumber] as? NSNumber)?.int64Value) ?? -1
    }

    @Test("stores a downloaded file by moving it, without rewriting or duplicating it")
    func movesTempFileIntoCache() async throws {
        let fixture = try makeFixture()
        defer { try? FileManager.default.removeItem(at: fixture.root) }

        let source = try writeTempFile(fixture, name: "download-1.tmp", bytes: 512 * 1024)
        let serverId = UUID()

        let storedURL = try await fixture.cache.store(
            fileAt: source.url,
            forSongId: "song-1",
            serverId: serverId,
            mimeType: "audio/mp4"
        )

        #expect(!FileManager.default.fileExists(atPath: source.url.path))
        #expect(storedURL.pathExtension == "m4a")
        let storedInode = try inode(of: storedURL)
        #expect(storedInode == source.inode)

        let cachedURL = await fixture.cache.cachedURL(forSongId: "song-1", serverId: serverId)
        #expect(cachedURL == storedURL)
        #expect(await fixture.cache.trackCount == 1)
        #expect(await fixture.cache.usedBytes == Int64(512 * 1024))
    }

    @Test("storing the same song twice upserts one record and replaces file contents")
    func repeatedStoreUpsertsSingleRecord() async throws {
        let fixture = try makeFixture()
        defer { try? FileManager.default.removeItem(at: fixture.root) }

        let serverId = UUID()
        let first = try writeTempFile(fixture, name: "download-a.tmp", bytes: 10_000)
        let second = try writeTempFile(fixture, name: "download-b.tmp", bytes: 25_000)

        _ = try await fixture.cache.store(fileAt: first.url, forSongId: "song-a", serverId: serverId, mimeType: "audio/mpeg")
        let finalURL = try await fixture.cache.store(fileAt: second.url, forSongId: "song-a", serverId: serverId, mimeType: "audio/mpeg")

        #expect(await fixture.cache.trackCount == 1)
        #expect(await fixture.cache.usedBytes == 25_000)
        #expect(await fixture.cache.cachedURL(forSongId: "song-a", serverId: serverId) == finalURL)
        let fileBytes = try Data(contentsOf: finalURL).count
        #expect(fileBytes == 25_000)
    }

    @Test("FIFO eviction removes the oldest moved file from disk as well as the store")
    func fifoEvictionRemovesMovedFiles() async throws {
        let fixture = try makeFixture(maxTracks: 1)
        defer { try? FileManager.default.removeItem(at: fixture.root) }

        let serverId = UUID()
        let first = try writeTempFile(fixture, name: "first.tmp", bytes: 4_000)
        let second = try writeTempFile(fixture, name: "second.tmp", bytes: 8_000)

        let firstURL = try await fixture.cache.store(fileAt: first.url, forSongId: "old-song", serverId: serverId, mimeType: "audio/flac")
        _ = try await fixture.cache.store(fileAt: second.url, forSongId: "new-song", serverId: serverId, mimeType: "audio/flac")

        #expect(await fixture.cache.trackCount == 1)
        #expect(await fixture.cache.cachedURL(forSongId: "old-song", serverId: serverId) == nil)
        #expect(!FileManager.default.fileExists(atPath: firstURL.path))
        #expect(await fixture.cache.cachedURL(forSongId: "new-song", serverId: serverId) != nil)
    }

    @Test("data-based store continues to round-trip and share the same cache directory")
    func dataStoreStillWorksAlongsideFileStore() async throws {
        let fixture = try makeFixture()
        defer { try? FileManager.default.removeItem(at: fixture.root) }

        let serverId = UUID()
        let dataURL = try await fixture.cache.store(data: Data(repeating: 1, count: 2_048), forSongId: "data-song", serverId: serverId, mimeType: "audio/mpeg")
        #expect(dataURL.deletingLastPathComponent() == fixture.cacheDir.standardizedFileURL || dataURL.deletingLastPathComponent().path == fixture.cacheDir.path)

        let source = try writeTempFile(fixture, name: "third.tmp", bytes: 6_000)
        _ = try await fixture.cache.store(fileAt: source.url, forSongId: "file-song", serverId: serverId, mimeType: "audio/ogg")

        #expect(await fixture.cache.trackCount == 2)
        #expect(await fixture.cache.cachedURL(forSongId: "data-song", serverId: serverId) != nil)
        #expect(await fixture.cache.cachedURL(forSongId: "file-song", serverId: serverId) != nil)
    }
}
