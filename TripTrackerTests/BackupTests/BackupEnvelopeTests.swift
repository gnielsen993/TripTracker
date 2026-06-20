//
//  BackupEnvelopeTests.swift
//  TripTrackerTests
//
//  TDD test file for JSON backup/restore feature (SETT-02, SETT-03, D-02, D-07).
//
//  Wave 0 TDD RED: all 7 tests written before implementation.
//  After Tasks 2-3 land: testExportProducesValidJSON, testRoundTrip,
//  testParkFlagsContainNoMetadata turn GREEN.
//  Restore tests (testRestoreInsertsNewRecords, testRestoreSkipsDuplicates,
//  testVersionMismatchThrows, testDanglingPlanIDTolerated) remain RED until 06-02.
//
//  CRITICAL: makeContainer() uses Schema(SchemaV4.models) — never a lower
//  schema version (cross-version cast crash per project memory
//  reference_swiftdata_cross_version_test_cast.md). Never pass migrationPlan:.
//

import Foundation
import Testing
import SwiftData
@testable import TripTracker

@MainActor
struct BackupEnvelopeTests {

    // In-memory container helper — never touches disk or CloudKit.
    // CRITICAL: Must use SchemaV4.models to match types fetched here (Pitfall 4).
    // Never a lower schema version; never migrationPlan: (FitnessTracker playbook).
    private func makeContainer() throws -> ModelContainer {
        let schema = Schema(SchemaV4.models)
        let config = ModelConfiguration(schema: schema, isStoredInMemoryOnly: true)
        return try ModelContainer(for: schema, configurations: [config])
    }

    // MARK: - SETT-02: Export produces valid JSON

    /// testExportProducesValidJSON (SETT-02)
    /// Insert models, export to envelope/Data, decode, assert schemaVersion == "4.0.0"
    /// and per-type array counts match inserted models.
    @Test func testExportProducesValidJSON() async throws {
        let container = try makeContainer()
        let context = ModelContext(container)

        // Insert one of each main type
        let place = SavedPlace(name: "Zion Narrows", type: .hike)
        context.insert(place)

        let record = CompletionRecord()
        record.entityKindRaw = "savedPlace"
        record.entityID = place.id
        record.visitedAt = Date()
        context.insert(record)

        let plan = TripPlan()
        plan.title = "Utah Weekend"
        plan.regionName = "Southern Utah"
        context.insert(plan)

        let item = ItineraryItem()
        item.sortIndex = 0
        item.dayNumber = 1
        item.dayLabel = "Day 1"
        item.savedPlaceID = place.id
        item.plan = plan
        context.insert(item)

        try context.save()

        // Export via BackupRestoreActor
        let actor = BackupRestoreActor(modelContainer: container)
        let url = try await actor.exportBackup()

        // Read the file and decode
        let data = try Data(contentsOf: url)
        let envelope = try JSONDecoder().decode(BackupEnvelope.self, from: data)

        #expect(envelope.schemaVersion == "4.0.0", "schemaVersion must be 4.0.0")
        #expect(envelope.savedPlaces.count == 1, "Expected 1 saved place")
        #expect(envelope.completionRecords.count == 1, "Expected 1 completion record")
        #expect(envelope.tripPlans.count == 1, "Expected 1 trip plan")
        #expect(envelope.itineraryItems.count == 1, "Expected 1 itinerary item")
    }

    // MARK: - SETT-02: Round-trip DTO field values

    /// testRoundTrip (SETT-02)
    /// Insert one of each type, encode envelope, decode envelope, assert DTO
    /// field values equal original model field values.
    @Test func testRoundTrip() async throws {
        let container = try makeContainer()
        let context = ModelContext(container)

        let placeID = UUID()
        let place = SavedPlace(
            id: placeID,
            name: "Angel's Landing",
            type: .hike,
            latitude: 37.2690,
            longitude: -112.9486,
            region: "Southern Utah",
            notes: "Chains required",
            priority: .high,
            status: .saved
        )
        context.insert(place)

        let recordID = UUID()
        let record = CompletionRecord()
        record.id = recordID
        record.entityKindRaw = "savedPlace"
        record.entityID = placeID
        record.visitedAt = Date(timeIntervalSince1970: 1_700_000_000)
        record.ratingRaw = 5
        record.notes = "Amazing"
        context.insert(record)

        let planID = UUID()
        let plan = TripPlan()
        plan.id = planID
        plan.title = "Zion Trip"
        plan.regionName = "Southern Utah"
        plan.isCompleted = false
        context.insert(plan)

        let itemID = UUID()
        let item = ItineraryItem()
        item.id = itemID
        item.sortIndex = 0
        item.dayNumber = 1
        item.dayLabel = "Day 1"
        item.savedPlaceID = placeID
        item.estimatedDriveTimeSeconds = 1800
        item.plan = plan
        context.insert(item)

        try context.save()

        // Export and re-decode
        let actor = BackupRestoreActor(modelContainer: container)
        let url = try await actor.exportBackup()
        let data = try Data(contentsOf: url)
        let envelope = try JSONDecoder().decode(BackupEnvelope.self, from: data)

        // SavedPlace round-trip
        let placeDTO = try #require(envelope.savedPlaces.first(where: { $0.id == placeID }))
        #expect(placeDTO.name == "Angel's Landing")
        #expect(placeDTO.typeRaw == "hike")
        #expect(placeDTO.latitude == 37.2690)
        #expect(placeDTO.longitude == -112.9486)
        #expect(placeDTO.region == "Southern Utah")
        #expect(placeDTO.notes == "Chains required")

        // CompletionRecord round-trip
        let recordDTO = try #require(envelope.completionRecords.first(where: { $0.id == recordID }))
        #expect(recordDTO.entityKindRaw == "savedPlace")
        #expect(recordDTO.entityID == placeID)
        #expect(recordDTO.ratingRaw == 5)
        #expect(recordDTO.notes == "Amazing")

        // TripPlan round-trip
        let planDTO = try #require(envelope.tripPlans.first(where: { $0.id == planID }))
        #expect(planDTO.title == "Zion Trip")
        #expect(planDTO.regionName == "Southern Utah")
        #expect(planDTO.isCompleted == false)

        // ItineraryItem round-trip — flattened with planID (not nested inside TripPlanDTO)
        let itemDTO = try #require(envelope.itineraryItems.first(where: { $0.id == itemID }))
        #expect(itemDTO.planID == planID, "ItineraryItemDTO must carry planID as UUID back-ref")
        #expect(itemDTO.dayNumber == 1)
        #expect(itemDTO.dayLabel == "Day 1")
        #expect(itemDTO.estimatedDriveTimeSeconds == 1800)
    }

    // MARK: - D-02: Park/trail flags contain no metadata

    /// testParkFlagsContainNoMetadata (D-02)
    /// Serialize a visited NationalPark + completed Trail; assert encoded JSON for
    /// ParkFlagDTO/TrailFlagDTO contains only flag/date/stable-id keys and NOT
    /// descriptionText/latitude/longitude/fullName/states/difficultyRaw.
    @Test func testParkFlagsContainNoMetadata() async throws {
        let container = try makeContainer()
        let context = ModelContext(container)

        // Insert visited NationalPark
        let park = NationalPark()
        park.parkCode = "zion"
        park.name = "Zion National Park"
        park.fullName = "Zion National Park"
        park.descriptionText = "Beautiful canyon park"
        park.latitude = 37.2982
        park.longitude = -113.0263
        park.states = "UT"
        park.isVisited = true
        park.visitedAt = Date(timeIntervalSince1970: 1_700_000_000)
        context.insert(park)

        // Insert completed Trail
        let trail = Trail()
        trail.name = "Angels Landing Trail"
        trail.region = "Zion"
        trail.difficultyRaw = "hard"
        trail.descriptionText = "Iconic chains trail"
        trail.isCompleted = true
        trail.completedAt = Date(timeIntervalSince1970: 1_700_000_000)
        context.insert(trail)

        try context.save()

        // Export
        let actor = BackupRestoreActor(modelContainer: container)
        let url = try await actor.exportBackup()
        let data = try Data(contentsOf: url)

        // Parse as raw JSON to inspect keys
        let json = try #require(try? JSONSerialization.jsonObject(with: data) as? [String: Any])
        let parkFlags = try #require(json["parkFlags"] as? [[String: Any]])
        let trailFlags = try #require(json["trailFlags"] as? [[String: Any]])

        // Park flag must have only stable-id + flag + date keys
        #expect(parkFlags.count == 1, "Expected 1 park flag (only visited parks)")
        let parkFlag = try #require(parkFlags.first)
        #expect(parkFlag["parkCode"] as? String == "zion")
        #expect(parkFlag["isVisited"] as? Bool == true)
        // Forbidden metadata keys must NOT be present
        #expect(parkFlag["descriptionText"] == nil, "descriptionText must not be in ParkFlagDTO")
        #expect(parkFlag["latitude"] == nil, "latitude must not be in ParkFlagDTO")
        #expect(parkFlag["longitude"] == nil, "longitude must not be in ParkFlagDTO")
        #expect(parkFlag["fullName"] == nil, "fullName must not be in ParkFlagDTO")
        #expect(parkFlag["states"] == nil, "states must not be in ParkFlagDTO")

        // Trail flag must have only stable-id + flag + date keys
        #expect(trailFlags.count == 1, "Expected 1 trail flag (only completed trails)")
        let trailFlag = try #require(trailFlags.first)
        #expect(trailFlag["name"] as? String == "Angels Landing Trail")
        #expect(trailFlag["region"] as? String == "Zion")
        #expect(trailFlag["isCompleted"] as? Bool == true)
        // Forbidden metadata keys must NOT be present
        #expect(trailFlag["descriptionText"] == nil, "descriptionText must not be in TrailFlagDTO")
        #expect(trailFlag["difficultyRaw"] == nil, "difficultyRaw must not be in TrailFlagDTO")
    }

    // MARK: - SETT-03: Restore tests (RED until 06-02)

    /// testRestoreInsertsNewRecords (SETT-03 — RED until 06-02)
    /// Restore an envelope into an empty container; assert RestoreResult counts
    /// and fetched model counts match.
    @Test func testRestoreInsertsNewRecords() async throws {
        let container = try makeContainer()
        let context = ModelContext(container)

        // Build an envelope with one saved place
        let placeDTO = SavedPlaceDTO(
            id: UUID(),
            name: "Bryce Canyon",
            typeRaw: "hike",
            latitude: 37.5930,
            longitude: -112.1871,
            address: nil,
            locality: "Bryce Canyon City",
            region: "Southern Utah",
            country: "US",
            sourceURL: nil,
            sourceKindRaw: "manual",
            notes: "",
            priorityRaw: "normal",
            statusRaw: "saved",
            createdAt: Date(),
            updatedAt: Date(),
            visitedAt: nil
        )
        let envelope = BackupEnvelope(
            schemaVersion: "4.0.0",
            exportedAt: Date(),
            savedPlaces: [placeDTO],
            completionRecords: [],
            tripPlans: [],
            itineraryItems: [],
            parkFlags: [],
            trailFlags: []
        )
        let data = try JSONEncoder().encode(envelope)

        // Restore into empty container
        let actor = BackupRestoreActor(modelContainer: container)
        let result = try await actor.restore(from: data)

        #expect(result.placesInserted == 1, "Expected 1 place inserted")
        #expect(result.placesSkipped == 0, "Expected 0 places skipped")

        let fetched = try context.fetch(FetchDescriptor<SavedPlace>())
        #expect(fetched.count == 1, "Expected 1 SavedPlace in store after restore")
        #expect(fetched.first?.name == "Bryce Canyon")
    }

    /// testRestoreSkipsDuplicates (SETT-03 — RED until 06-02)
    /// Pre-insert SavedPlace id X; restore envelope with id X plus new id Y;
    /// assert placesSkipped == 1, placesInserted == 1.
    @Test func testRestoreSkipsDuplicates() async throws {
        let container = try makeContainer()
        let context = ModelContext(container)

        // Pre-insert place with known id
        let existingID = UUID()
        let existing = SavedPlace(id: existingID, name: "Existing Place", type: .other)
        context.insert(existing)
        try context.save()

        // Build envelope with the existing id + a new id
        let newID = UUID()
        let envelope = BackupEnvelope(
            schemaVersion: "4.0.0",
            exportedAt: Date(),
            savedPlaces: [
                SavedPlaceDTO(
                    id: existingID,
                    name: "Existing Place",
                    typeRaw: "other",
                    latitude: nil,
                    longitude: nil,
                    address: nil,
                    locality: nil,
                    region: nil,
                    country: nil,
                    sourceURL: nil,
                    sourceKindRaw: "manual",
                    notes: "",
                    priorityRaw: "normal",
                    statusRaw: "saved",
                    createdAt: Date(),
                    updatedAt: Date(),
                    visitedAt: nil
                ),
                SavedPlaceDTO(
                    id: newID,
                    name: "New Place",
                    typeRaw: "viewpoint",
                    latitude: 37.0,
                    longitude: -112.0,
                    address: nil,
                    locality: nil,
                    region: nil,
                    country: nil,
                    sourceURL: nil,
                    sourceKindRaw: "manual",
                    notes: "",
                    priorityRaw: "normal",
                    statusRaw: "saved",
                    createdAt: Date(),
                    updatedAt: Date(),
                    visitedAt: nil
                )
            ],
            completionRecords: [],
            tripPlans: [],
            itineraryItems: [],
            parkFlags: [],
            trailFlags: []
        )
        let data = try JSONEncoder().encode(envelope)

        let actor = BackupRestoreActor(modelContainer: container)
        let result = try await actor.restore(from: data)

        #expect(result.placesInserted == 1, "Expected 1 new place inserted")
        #expect(result.placesSkipped == 1, "Expected 1 duplicate skipped")
    }

    /// testVersionMismatchThrows (SETT-03 / T-06-02 — RED until 06-02)
    /// Restore envelope Data with schemaVersion "3.0.0"; assert it throws
    /// BackupError.schemaMismatch AND container has zero inserted records afterward
    /// (no partial write).
    @Test func testVersionMismatchThrows() async throws {
        let container = try makeContainer()
        let context = ModelContext(container)

        let envelope = BackupEnvelope(
            schemaVersion: "3.0.0",
            exportedAt: Date(),
            savedPlaces: [
                SavedPlaceDTO(
                    id: UUID(),
                    name: "Should Not Be Inserted",
                    typeRaw: "other",
                    latitude: nil,
                    longitude: nil,
                    address: nil,
                    locality: nil,
                    region: nil,
                    country: nil,
                    sourceURL: nil,
                    sourceKindRaw: "manual",
                    notes: "",
                    priorityRaw: "normal",
                    statusRaw: "saved",
                    createdAt: Date(),
                    updatedAt: Date(),
                    visitedAt: nil
                )
            ],
            completionRecords: [],
            tripPlans: [],
            itineraryItems: [],
            parkFlags: [],
            trailFlags: []
        )
        let data = try JSONEncoder().encode(envelope)

        let actor = BackupRestoreActor(modelContainer: container)

        // Must throw BackupError.schemaMismatch
        await #expect(throws: BackupError.self) {
            try await actor.restore(from: data)
        }

        // No partial write: container must still be empty
        let fetched = try context.fetch(FetchDescriptor<SavedPlace>())
        #expect(fetched.isEmpty, "No records should be inserted after schemaMismatch error")
    }

    /// testDanglingPlanIDTolerated (D-07 — RED until 06-02)
    /// Restore envelope whose ItineraryItem.planID references a TripPlan id not present;
    /// assert the item is still inserted and restore does not throw.
    @Test func testDanglingPlanIDTolerated() async throws {
        let container = try makeContainer()

        let danglingPlanID = UUID()
        let item = ItineraryItemDTO(
            id: UUID(),
            planID: danglingPlanID,   // references a plan NOT in the envelope
            sortIndex: 0,
            dayNumber: 1,
            dayLabel: "Day 1",
            savedPlaceID: UUID(),
            estimatedDriveTimeSeconds: 900,
            isRefined: false,
            notes: "Dangling reference"
        )

        let envelope = BackupEnvelope(
            schemaVersion: "4.0.0",
            exportedAt: Date(),
            savedPlaces: [],
            completionRecords: [],
            tripPlans: [],           // No TripPlan with danglingPlanID
            itineraryItems: [item],
            parkFlags: [],
            trailFlags: []
        )
        let data = try JSONEncoder().encode(envelope)

        let actor = BackupRestoreActor(modelContainer: container)

        // Must not throw — dangling reference is tolerated (D-07)
        let result = try await actor.restore(from: data)

        #expect(result.itemsInserted == 1, "Dangling-planID item must still be inserted")
    }
}
