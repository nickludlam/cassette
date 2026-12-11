// Cassette — Music client for Subsonic/OpenSubsonic servers
// Copyright (C) 2026 Mathieu Dubart
// Licensed under the Mozilla Public License 2.0.
// See LICENSE file in the project root for full license information.

/// Remembers the navigation stacks that Back removed, so Forward can restore them.
///
/// A `NavigationPath` cannot be inspected one element at a time, and SwiftUI pushes and pops it
/// itself for `NavigationLink` and `dismiss()`. The history therefore stores whole path snapshots:
/// one per level, appended when the path shrinks and replayed in reverse when the user goes forward.
struct BackForwardHistory<Snapshot> {
    private var forward: [Snapshot] = []
    private var previous: Snapshot?
    /// Set while Back or Forward itself mutates the path, so the change observer does not mistake
    /// the programmatic mutation for a user push or pop.
    private var isApplying = false

    var canGoForward: Bool { !forward.isEmpty }

    /// Call immediately before a Back command mutates the path.
    mutating func prepareBack(from current: Snapshot) {
        forward.append(current)
        isApplying = true
    }

    /// Call immediately before a Forward command mutates the path. Returns the snapshot to restore,
    /// or `nil` when there is nothing to go forward to.
    mutating func prepareForward() -> Snapshot? {
        guard let snapshot = forward.popLast() else { return nil }
        isApplying = true
        return snapshot
    }

    /// Records every change to the path, including pushes and pops SwiftUI performs itself.
    /// `current` is the path after the change; `previous` is kept from the last recorded change.
    mutating func recordChange(current: Snapshot, from oldCount: Int, to newCount: Int) {
        defer {
            previous = current
            isApplying = false
        }
        guard !isApplying else { return }
        if newCount > oldCount {
            // A new branch of history makes the old forward trail unreachable.
            forward.removeAll()
        } else if newCount < oldCount, let previous {
            // A pop made outside Back — the native back chevron, or `dismiss()` in a detail view.
            forward.append(previous)
        }
    }
}
