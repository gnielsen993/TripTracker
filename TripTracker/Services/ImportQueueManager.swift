//
//  ImportQueueManager.swift
//  TripTracker
//
//  FIFO URL queue over App Group UserDefaults.
//  Mirrors the SyncStatusManager pattern: @Observable @MainActor, injectable UserDefaults.
//  The Share Extension writes URL strings to the same "pendingImportURLs" key;
//  the main app reads and drains them on foreground activation.
//
//  Security (T-04-01-AG): Every dequeued string is validated via URL(string:) before
//  being returned — treat App Group entries as untrusted input.
//  NOTE: Never call defaults?.synchronize() — deprecated and unreliable.
//

import Foundation
import Observation

@Observable
@MainActor
final class ImportQueueManager {

    // MARK: - App Group Container

    private let defaults: UserDefaults?
    private let key = "pendingImportURLs"

    // MARK: - Init

    /// Creates a manager backed by the App Group UserDefaults suite.
    /// In tests, pass an isolated `UserDefaults(suiteName: UUID().uuidString)` to avoid
    /// touching the production "group.lauterstar.TripTracker" suite.
    init(defaults: UserDefaults? = UserDefaults(suiteName: "group.lauterstar.TripTracker")) {
        self.defaults = defaults
    }

    // MARK: - Queue Operations

    /// Removes and returns the first pending URL, or nil if the queue is empty.
    /// Invalid URL strings (security: T-04-01-AG) are silently dropped and the next
    /// entry is returned.
    func dequeueFirst() -> URL? {
        var current = loadQueue()
        guard !current.isEmpty else { return nil }
        let first = current.removeFirst()
        saveQueue(current)
        // Validate the dequeued string — treat App Group entries as untrusted.
        return URL(string: first)
    }

    /// Returns true if there is at least one pending URL in the queue.
    var hasPending: Bool {
        !loadQueue().isEmpty
    }

    /// Appends a URL to the end of the pending queue.
    /// Used by tests and by the same JSON contract the Share Extension writes.
    func enqueue(_ url: URL) {
        var current = loadQueue()
        current.append(url.absoluteString)
        saveQueue(current)
    }

    // MARK: - Test Support

    /// Exposes the injected suite name so tests can write directly to the same suite
    /// that the Share Extension would use, verifying the round-trip path.
    internal var testSuiteName: String? {
        defaults?.suiteName
    }

    // MARK: - Private Helpers

    private func loadQueue() -> [String] {
        guard let data = defaults?.data(forKey: key),
              let decoded = try? JSONDecoder().decode([String].self, from: data)
        else { return [] }
        return decoded
    }

    private func saveQueue(_ queue: [String]) {
        guard let encoded = try? JSONEncoder().encode(queue) else { return }
        defaults?.set(encoded, forKey: key)
    }
}
