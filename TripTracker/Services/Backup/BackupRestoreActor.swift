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

        // Use the DEFAULT date strategy (deferredToDate). This MUST stay in sync
        // with restore()'s plain JSONDecoder so a backup round-trips — a mismatched
        // strategy (e.g. .iso8601 here only) makes exported files un-restorable.
        let encoder = JSONEncoder()
        let data = try encoder.encode(envelope)

        // Write into a per-export unique temp subdirectory so two exports in the
        // same second never collide on the timestamped filename (the user-facing
        // name stays clean; colons are stripped for filesystem friendliness).
        let exportDir = FileManager.default.temporaryDirectory
            .appendingPathComponent(UUID().uuidString, isDirectory: true)
        try FileManager.default.createDirectory(at: exportDir, withIntermediateDirectories: true)
        let timestamp = Date.now.ISO8601Format().replacingOccurrences(of: ":", with: "-")
        let fileName = "TripTracker-Backup-\(timestamp).json"
        let url = exportDir.appendingPathComponent(fileName)
        try data.write(to: url)

        return url
    }

    // MARK: - Restore

    /// Restore user data from a backup JSON `Data` object.
    ///
    /// Merge-by-UUID, non-destructive (Pattern 6 in 06-RESEARCH.md):
    ///   - Exact-match schemaVersion guard BEFORE any write (D-04, no partial apply)
    ///   - Merge-by-UUID: existing IDs skipped, absent IDs inserted (D-05, D-06)
    ///   - Dangling references tolerated — items/records import even if the
    ///     referenced place/plan is absent (D-07)
    ///   - Park/Trail flags applied only to EXISTING records by stable id; never
    ///     creates new park/trail records (D-02)
    ///   - Single terminal explicit save (Phase 4 Pitfall 7)
    ///
    /// - Parameter data: Raw JSON bytes already read on @MainActor inside the
    ///   caller's security-scoped resource block (Pitfall 2). NEVER a URL.
    /// - Returns: A `RestoreResult` with per-type inserted / skipped / applied counts.
    /// - Throws: `BackupError.schemaMismatch` if the version does not match, or any
    ///   decode / save error. On a version mismatch nothing is written.
    func restore(from data: Data) throws -> RestoreResult {
        let envelope = try JSONDecoder().decode(BackupEnvelope.self, from: data)

        // D-04: exact-version guard BEFORE any insert — a mismatch leaves zero writes.
        guard envelope.schemaVersion == "4.0.0" else {
            throw BackupError.schemaMismatch(found: envelope.schemaVersion, expected: "4.0.0")
        }

        var result = RestoreResult()

        // Existing id sets for O(1) merge-by-UUID dedup (D-05).
        let existingPlaceIDs = Set(try modelContext.fetch(FetchDescriptor<SavedPlace>()).map(\.id))
        let existingRecordIDs = Set(try modelContext.fetch(FetchDescriptor<CompletionRecord>()).map(\.id))
        let existingPlanIDs = Set(try modelContext.fetch(FetchDescriptor<TripPlan>()).map(\.id))
        let existingItemIDs = Set(try modelContext.fetch(FetchDescriptor<ItineraryItem>()).map(\.id))

        // SavedPlaces — insert absent ids, skip present ids.
        for dto in envelope.savedPlaces {
            if existingPlaceIDs.contains(dto.id) {
                result.placesSkipped += 1
            } else {
                modelContext.insert(SavedPlace(from: dto))
                result.placesInserted += 1
            }
        }

        // CompletionRecords — skip existing ids; D-07 tolerate dangling entityID
        // (insert regardless of whether the referenced place is present).
        for dto in envelope.completionRecords where !existingRecordIDs.contains(dto.id) {
            modelContext.insert(CompletionRecord(from: dto))
            result.recordsInserted += 1
        }

        // TripPlans first — keep a map so ItineraryItems can wire their plan relationship.
        var insertedPlans: [UUID: TripPlan] = [:]
        for dto in envelope.tripPlans where !existingPlanIDs.contains(dto.id) {
            let plan = TripPlan(from: dto)
            modelContext.insert(plan)
            insertedPlans[dto.id] = plan
            result.plansInserted += 1
        }

        // ItineraryItems — wire plan only when present; D-07 leaves dangling planID nil.
        for dto in envelope.itineraryItems where !existingItemIDs.contains(dto.id) {
            let item = ItineraryItem(from: dto)
            item.plan = insertedPlans[dto.planID]  // nil-tolerant: dangling planID stays unlinked
            modelContext.insert(item)
            result.itemsInserted += 1
        }

        // Park flags (D-02) — update EXISTING parks only, keyed by parkCode.
        if !envelope.parkFlags.isEmpty {
            let parksByCode = Dictionary(
                try modelContext.fetch(FetchDescriptor<NationalPark>()).map { ($0.parkCode, $0) },
                uniquingKeysWith: { first, _ in first }
            )
            for flag in envelope.parkFlags where flag.isVisited {
                if let park = parksByCode[flag.parkCode] {
                    park.isVisited = true
                    park.visitedAt = flag.visitedAt
                    result.parkFlagsApplied += 1
                }
            }
        }

        // Trail flags (D-02) — update EXISTING trails only, keyed by name + region.
        if !envelope.trailFlags.isEmpty {
            let trailsByKey = Dictionary(
                try modelContext.fetch(FetchDescriptor<Trail>()).map { ("\($0.name)\u{1F}\($0.region)", $0) },
                uniquingKeysWith: { first, _ in first }
            )
            for flag in envelope.trailFlags where flag.isCompleted {
                if let trail = trailsByKey["\(flag.name)\u{1F}\(flag.region)"] {
                    trail.isCompleted = true
                    trail.completedAt = flag.completedAt
                    result.trailFlagsApplied += 1
                }
            }
        }

        // REQUIRED: background ModelActor contexts do not autosave (Pitfall 7).
        try modelContext.save()

        return result
    }
}
