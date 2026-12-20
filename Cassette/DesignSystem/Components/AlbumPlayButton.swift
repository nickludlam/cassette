// Cassette — Music client for Subsonic/OpenSubsonic servers
// Copyright (C) 2026 Mathieu Dubart
// Licensed under the Mozilla Public License 2.0.
// See LICENSE file in the project root for full license information.

import SwiftUI
import SwiftSonic

/// Circular play control shown over an album cover. Loads the album's tracks and starts playback
/// without opening the album detail screen.
struct AlbumPlayButton: View {
    let album: AlbumID3

    @Environment(\.appContainer) private var container
    @State private var isPreparing = false

    var body: some View {
        Button {
            guard !isPreparing else { return }
            isPreparing = true
            Task {
                defer { isPreparing = false }
                guard let c = container else { return }
                if let loaded = try? await c.libraryService.album(id: album.id),
                   let songs = loaded.song, !songs.isEmpty {
                    let tracks = songs.map { DisplayableSong(from: $0, isDownloaded: false) }
                    try? await c.playerService.play(tracks: tracks, startIndex: 0)
                }
            }
        } label: {
            Circle()
                .fill(.ultraThinMaterial)
                .frame(width: 44, height: 44)
                .overlay {
                    if isPreparing {
                        ProgressView()
                            .controlSize(.small)
                    } else {
                        Image(systemName: "play.fill")
                            .font(.system(size: 18, weight: .semibold))
                            .foregroundStyle(Color.cassetteAccent)
                    }
                }
        }
        .buttonStyle(.plain)
        .accessibilityLabel("Play \(album.name)")
        .help("Play \(album.name)")
    }
}

#Preview {
    AlbumPlayButton(album: AlbumID3(
        id: "1",
        name: "Golden Hour",
        songCount: 10,
        duration: 2400
    ))
}
