//
//  BackupEnvelope.swift
//  TripTracker
//
//  Codable & Sendable DTO layer for JSON backup/restore (SETT-02, SETT-03).
//
//  Design rules:
//  - NEVER encode @Model types directly — DTOs are pure Codable structs.
//  - ItineraryItems are flattened into BackupEnvelope.itineraryItems (NOT nested
//    inside TripPlanDTO) to avoid the TripPlan<->ItineraryItem @Relationship cycle.
//  - ParkFlagDTO and TrailFlagDTO carry ONLY visited/completed flags + stable ID
//    + date (D-02). No NPS descriptions, coordinates, or trail difficulty metadata.
//  - schemaVersion "4.0.0" is the only accepted version for import (D-04).
//
//  NOTE: The project compiles with -default-isolation=MainActor.
//  Codable conformances on non-actor types must be marked `nonisolated` to avoid
//  compiler errors when decoding on background actors (pattern from NPSDataActor.swift).
//

import Foundation
import SwiftData

// MARK: - BackupEnvelope

/// Top-level JSON backup file wrapper.
/// Contains schemaVersion for exact-match validation on restore (D-04),
/// and per-type arrays of plain Codable DTOs.
struct BackupEnvelope: Sendable {
    let schemaVersion: String        // "4.0.0"
    let exportedAt: Date
    let savedPlaces: [SavedPlaceDTO]
    let completionRecords: [CompletionRecordDTO]
    let tripPlans: [TripPlanDTO]
    let itineraryItems: [ItineraryItemDTO]  // Flat — NOT nested inside TripPlanDTO (avoids cycle)
    let parkFlags: [ParkFlagDTO]    // D-02: visited flags only
    let trailFlags: [TrailFlagDTO]  // D-02: completed flags only
}

extension BackupEnvelope: Codable {
    nonisolated init(from decoder: any Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        self.schemaVersion = try container.decode(String.self, forKey: .schemaVersion)
        self.exportedAt = try container.decode(Date.self, forKey: .exportedAt)
        self.savedPlaces = try container.decode([SavedPlaceDTO].self, forKey: .savedPlaces)
        self.completionRecords = try container.decode([CompletionRecordDTO].self, forKey: .completionRecords)
        self.tripPlans = try container.decode([TripPlanDTO].self, forKey: .tripPlans)
        self.itineraryItems = try container.decode([ItineraryItemDTO].self, forKey: .itineraryItems)
        self.parkFlags = try container.decode([ParkFlagDTO].self, forKey: .parkFlags)
        self.trailFlags = try container.decode([TrailFlagDTO].self, forKey: .trailFlags)
    }

    nonisolated func encode(to encoder: any Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(schemaVersion, forKey: .schemaVersion)
        try container.encode(exportedAt, forKey: .exportedAt)
        try container.encode(savedPlaces, forKey: .savedPlaces)
        try container.encode(completionRecords, forKey: .completionRecords)
        try container.encode(tripPlans, forKey: .tripPlans)
        try container.encode(itineraryItems, forKey: .itineraryItems)
        try container.encode(parkFlags, forKey: .parkFlags)
        try container.encode(trailFlags, forKey: .trailFlags)
    }

    private enum CodingKeys: String, CodingKey {
        case schemaVersion, exportedAt, savedPlaces, completionRecords
        case tripPlans, itineraryItems, parkFlags, trailFlags
    }
}

// MARK: - Per-Type DTOs

/// DTO mirroring SchemaV4.SavedPlace. Raw string fields preserved as-is.
struct SavedPlaceDTO: Codable, Sendable {
    var id: UUID
    var name: String
    var typeRaw: String
    var latitude: Double?
    var longitude: Double?
    var address: String?
    var locality: String?
    var region: String?
    var country: String?
    var sourceURL: URL?
    var sourceKindRaw: String
    var notes: String
    var priorityRaw: String
    var statusRaw: String
    var createdAt: Date
    var updatedAt: Date
    var visitedAt: Date?
}

/// DTO mirroring SchemaV4.CompletionRecord.
struct CompletionRecordDTO: Codable, Sendable {
    var id: UUID
    var entityKindRaw: String
    var entityID: UUID
    var visitedAt: Date
    var ratingRaw: Int
    var notes: String
}

/// DTO mirroring SchemaV4.TripPlan.
/// IMPORTANT: items array is intentionally absent — ItineraryItems are stored flat
/// in BackupEnvelope.itineraryItems with a planID back-reference to avoid encoding cycles.
struct TripPlanDTO: Codable, Sendable {
    var id: UUID
    var title: String
    var startDate: Date?
    var endDate: Date?
    var regionName: String
    var isCompleted: Bool
    var completedAt: Date?
    var createdAt: Date
    var updatedAt: Date
}

/// DTO mirroring SchemaV4.ItineraryItem.
/// planID is a UUID back-reference to the owning TripPlan (NOT a @Relationship).
struct ItineraryItemDTO: Codable, Sendable {
    var id: UUID
    var planID: UUID          // UUID of the TripPlan this item belongs to
    var sortIndex: Int
    var dayNumber: Int
    var dayLabel: String
    var savedPlaceID: UUID
    var estimatedDriveTimeSeconds: Double
    var isRefined: Bool
    var notes: String
}

/// D-02: Park flag DTO — visited/completed status + stable id + date ONLY.
/// NPS metadata (descriptionText, latitude, longitude, fullName, states) is excluded.
struct ParkFlagDTO: Codable, Sendable {
    var parkCode: String      // Stable identifier (NationalPark.parkCode)
    var isVisited: Bool
    var visitedAt: Date?
}

/// D-02: Trail flag DTO — completed status + stable id (name + region) + date ONLY.
/// Trail metadata (descriptionText, difficultyRaw) is excluded.
struct TrailFlagDTO: Codable, Sendable {
    var name: String          // Stable identifier component
    var region: String        // Stable identifier component
    var isCompleted: Bool
    var completedAt: Date?
}

// MARK: - BackupError

/// Errors thrown by backup/restore operations.
enum BackupError: Error, LocalizedError {
    case schemaMismatch(found: String, expected: String)

    var errorDescription: String? {
        switch self {
        case .schemaMismatch(let found, let expected):
            return "Backup schema version '\(found)' does not match the expected version '\(expected)'. This backup file was created with a different version of TripTracker and cannot be restored."
        }
    }
}

// MARK: - RestoreResult

/// Summary of a restore operation — counts for each entity type.
struct RestoreResult: Sendable {
    var placesInserted: Int = 0
    var placesSkipped: Int = 0
    var recordsInserted: Int = 0
    var plansInserted: Int = 0
    var itemsInserted: Int = 0
    var parkFlagsApplied: Int = 0
    var trailFlagsApplied: Int = 0
}

// MARK: - DTO <-> Model Converters (model -> DTO)

extension SavedPlaceDTO {
    /// Create a DTO from a SwiftData model instance.
    nonisolated init(_ model: SavedPlace) {
        self.id = model.id
        self.name = model.name
        self.typeRaw = model.typeRaw
        self.latitude = model.latitude
        self.longitude = model.longitude
        self.address = model.address
        self.locality = model.locality
        self.region = model.region
        self.country = model.country
        self.sourceURL = model.sourceURL
        self.sourceKindRaw = model.sourceKindRaw
        self.notes = model.notes
        self.priorityRaw = model.priorityRaw
        self.statusRaw = model.statusRaw
        self.createdAt = model.createdAt
        self.updatedAt = model.updatedAt
        self.visitedAt = model.visitedAt
    }
}

extension CompletionRecordDTO {
    /// Create a DTO from a SwiftData model instance.
    nonisolated init(_ model: CompletionRecord) {
        self.id = model.id
        self.entityKindRaw = model.entityKindRaw
        self.entityID = model.entityID
        self.visitedAt = model.visitedAt
        self.ratingRaw = model.ratingRaw
        self.notes = model.notes
    }
}

extension TripPlanDTO {
    /// Create a DTO from a SwiftData model instance.
    /// NOTE: items/@Relationship is intentionally not encoded here.
    nonisolated init(_ model: TripPlan) {
        self.id = model.id
        self.title = model.title
        self.startDate = model.startDate
        self.endDate = model.endDate
        self.regionName = model.regionName
        self.isCompleted = model.isCompleted
        self.completedAt = model.completedAt
        self.createdAt = model.createdAt
        self.updatedAt = model.updatedAt
    }
}

extension ItineraryItemDTO {
    /// Create a DTO from a SwiftData model instance.
    /// planID is read from the back-reference `item.plan?.id`.
    nonisolated init(_ model: ItineraryItem) {
        self.id = model.id
        self.planID = model.plan?.id ?? UUID()
        self.sortIndex = model.sortIndex
        self.dayNumber = model.dayNumber
        self.dayLabel = model.dayLabel
        self.savedPlaceID = model.savedPlaceID
        self.estimatedDriveTimeSeconds = model.estimatedDriveTimeSeconds
        self.isRefined = model.isRefined
        self.notes = model.notes
    }
}

extension ParkFlagDTO {
    /// Create a flag DTO from a visited NationalPark model.
    /// Only stable id + visited flag + date are captured (D-02).
    nonisolated init(_ model: NationalPark) {
        self.parkCode = model.parkCode
        self.isVisited = model.isVisited
        self.visitedAt = model.visitedAt
    }
}

extension TrailFlagDTO {
    /// Create a flag DTO from a completed Trail model.
    /// Only stable id (name+region) + completed flag + date are captured (D-02).
    nonisolated init(_ model: Trail) {
        self.name = model.name
        self.region = model.region
        self.isCompleted = model.isCompleted
        self.completedAt = model.completedAt
    }
}

// MARK: - DTO -> Model Converters (DTO -> model)

extension SavedPlace {
    /// Create a SavedPlace model from a DTO.
    /// Raw string fields are parsed back through enum inits with safe fallbacks.
    convenience init(from dto: SavedPlaceDTO) {
        self.init(
            id: dto.id,
            name: dto.name,
            type: PlaceType(rawValue: dto.typeRaw) ?? .other,
            latitude: dto.latitude,
            longitude: dto.longitude,
            address: dto.address,
            locality: dto.locality,
            region: dto.region,
            country: dto.country,
            sourceURL: dto.sourceURL,
            sourceKind: PlaceSourceKind(rawValue: dto.sourceKindRaw) ?? .manual,
            notes: dto.notes,
            priority: PlacePriority(rawValue: dto.priorityRaw) ?? .normal,
            status: PlaceStatus(rawValue: dto.statusRaw) ?? .saved,
            createdAt: dto.createdAt,
            updatedAt: dto.updatedAt,
            visitedAt: dto.visitedAt
        )
    }
}

extension CompletionRecord {
    /// Create a CompletionRecord model from a DTO.
    /// CompletionRecord only has init() — set fields individually after init.
    /// DO NOT wire @Relationship here (06-02 handles relationship wiring).
    convenience init(from dto: CompletionRecordDTO) {
        self.init()
        self.id = dto.id
        self.entityKindRaw = dto.entityKindRaw
        self.entityID = dto.entityID
        self.visitedAt = dto.visitedAt
        self.ratingRaw = dto.ratingRaw
        self.notes = dto.notes
    }
}

extension TripPlan {
    /// Create a TripPlan model from a DTO.
    /// TripPlan only has init() — set fields individually after init.
    /// DO NOT wire items @Relationship here (06-02 handles it).
    convenience init(from dto: TripPlanDTO) {
        self.init()
        self.id = dto.id
        self.title = dto.title
        self.startDate = dto.startDate
        self.endDate = dto.endDate
        self.regionName = dto.regionName
        self.isCompleted = dto.isCompleted
        self.completedAt = dto.completedAt
        self.createdAt = dto.createdAt
        self.updatedAt = dto.updatedAt
    }
}

extension ItineraryItem {
    /// Create an ItineraryItem model from a DTO.
    /// ItineraryItem only has init() — set fields individually after init.
    /// planID is stored for 06-02 to use when wiring plan @Relationship.
    /// DO NOT wire plan @Relationship here (06-02 handles it).
    convenience init(from dto: ItineraryItemDTO) {
        self.init()
        self.id = dto.id
        self.sortIndex = dto.sortIndex
        self.dayNumber = dto.dayNumber
        self.dayLabel = dto.dayLabel
        self.savedPlaceID = dto.savedPlaceID
        self.estimatedDriveTimeSeconds = dto.estimatedDriveTimeSeconds
        self.isRefined = dto.isRefined
        self.notes = dto.notes
        // plan relationship is NOT set here — 06-02 wires it during restore
    }
}
