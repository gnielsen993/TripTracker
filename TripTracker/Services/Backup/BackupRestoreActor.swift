//
//  BackupRestoreActor.swift
//  TripTracker
//
//  Background @ModelActor for JSON backup export and restore.
//
//  Export path (this plan, 06-01):
//    exportBackup() → fetches all records → converts to DTOs → JSONEncoder → temp file URL
//
//  Restore path (06-02):
//    restore(from:) is a placeholder that throws BackupError.schemaMismatch.
//    06-02 replaces the body with the full merge-by-UUID restore logic.
//
//  Pattern: mirrors ImportBatchActor.swift — @ModelActor + explicit try modelContext.save().
//  Background contexts do NOT autosave (Phase 4 Pitfall 7).
//

import Foundation
import SwiftData

/// Background ModelActor for all backup export and restore operations.
///
/// Constructed at the call site via:
///   `BackupRestoreActor(modelContainer: modelContext.container)`
///
/// All reads and writes run off the main thread. Call via:
///   `Task { let url = try await actor.exportBackup() }`
@ModelActor
actor BackupRestoreActor {

    // MARK: - Export

    /// Fetch all user data, encode to a BackupEnvelope JSON file in the temp directory.
    ///
    /// - Returns: URL of the written JSON file in FileManager.default.temporaryDirectory.
    /// - Throws: If any SwiftData fetch fails or if JSON encoding / file write fails.
    ///
    /// Parks and trails export as flags only (D-02): visited parks and completed trails,
    /// keyed by stable identifier, with no NPS or bundled trail metadata.
    func exportBackup() throws -> URL {
        // Fetch all records — unsorted, full set
        let places = try modelContext.fetch(FetchDescriptor<SavedPlace>())
        let records = try modelContext.fetch(FetchDescriptor<CompletionRecord>())
        let plans = try modelContext.fetch(FetchDescriptor<TripPlan>())
        let items = try modelContext.fetch(FetchDescriptor<ItineraryItem>())
        let parks = try modelContext.fetch(FetchDescriptor<NationalPark>())
        let trails = try modelContext.fetch(FetchDescriptor<Trail>())

        // Build envelope — ItineraryItems flattened (not nested in TripPlanDTO)
        let envelope = BackupEnvelope(
            schemaVersion: "4.0.0",
            exportedAt: Date.now,
            savedPlaces: places.map(SavedPlaceDTO.init),
            completionRecords: records.map(CompletionRecordDTO.init),
            tripPlans: plans.map(TripPlanDTO.init),
            itineraryItems: items.map(ItineraryItemDTO.init),
            // D-02: flags only for visited parks / completed trails
            parkFlags: parks.filter(\.isVisited).map(ParkFlagDTO.init),
            trailFlags: trails.filter(\.isCompleted).map(TrailFlagDTO.init)
        )

        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601
        let data = try encoder.encode(envelope)

        // Write to a uniquely-named temp file
        let timestamp = Date.now.ISO8601Format()
        let fileName = "TripTracker-Backup-\(timestamp).json"
        let url = FileManager.default.temporaryDirectory
            .appendingPathComponent(fileName)
        try data.write(to: url)

        return url
    }

    // MARK: - Restore (placeholder — implemented in 06-02)

    /// Restore user data from a backup JSON Data object.
    ///
    /// PLACEHOLDER — implemented in 06-02.
    /// This body exists only so the four restore tests in BackupEnvelopeTests.swift
    /// compile and remain RED until plan 06-02 replaces this implementation.
    ///
    /// 06-02 will implement full merge-by-UUID logic per Pattern 6 in 06-RESEARCH.md:
    ///   - Exact-match schemaVersion guard (D-04)
    ///   - Merge-by-UUID: skip existing IDs, insert absent IDs (D-05)
    ///   - Tolerate dangling references (D-07)
    ///   - Apply park/trail flags to existing records (D-02)
    ///   - Explicit try modelContext.save() (Phase 4 Pitfall 7)
    func restore(from data: Data) throws -> RestoreResult {
        // 06-02 replaces this body. Placeholder throws to keep restore tests RED.
        throw BackupError.schemaMismatch(found: "", expected: "4.0.0")
    }
}
