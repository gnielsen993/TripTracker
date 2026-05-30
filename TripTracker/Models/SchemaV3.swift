//
//  SchemaV3.swift
//  TripTracker
//
//  V3 VersionedSchema. Adds PlaceSourceKind.kmzImport raw value ("kmzImport").
//  SavedPlace is a FROZEN copy of SchemaV2.SavedPlace — identical field names + defaults.
//  Uses plan-less additive migration — never pass migrationPlan: to ModelContainer.
//  (FitnessTracker Schema Migration Playbook in project memory)
//
//  CRITICAL RULES (CloudKit compatibility):
//  - Unique attributes incompatible with CloudKit — none used here
//  - All non-optional properties MUST have property-level defaults
//  - No .deleteRule: .deny on any relationship
//  - SavedPlace is a FROZEN copy of SchemaV2.SavedPlace — identical field names + defaults
//

import Foundation
import SwiftData

enum SchemaV3: VersionedSchema {
    static let versionIdentifier = Schema.Version(3, 0, 0)

    static var models: [any PersistentModel.Type] {
        [
            SchemaV3.SavedPlace.self,
            SchemaV3.NationalPark.self,
            SchemaV3.Trail.self,
            SchemaV3.CompletionRecord.self
        ]
    }
}

// MARK: - Models

extension SchemaV3 {

    /// FROZEN copy of SchemaV2.SavedPlace.
    /// Field names, defaults, and init signature MUST remain identical to V2.
    /// This stabilizes the V3 schema checksum so plan-less migration works correctly.
    @Model
    final class SavedPlace {
        // CRITICAL: Unique attributes incompatible with CloudKit — none used.
        // Property-level defaults REQUIRED for CloudKit integration.
        var id: UUID = UUID()
        var name: String = ""
        var typeRaw: String = "other"
        var latitude: Double?
        var longitude: Double?
        var address: String?
        var locality: String?
        var region: String?
        var country: String?
        var sourceURL: URL?
        var sourceKindRaw: String = "manual"
        var notes: String = ""
        var priorityRaw: String = "normal"
        var statusRaw: String = "saved"
        var createdAt: Date = Date.distantPast
        var updatedAt: Date = Date.distantPast
        var visitedAt: Date?

        init(
            id: UUID = UUID(),
            name: String,
            type: PlaceType = .other,
            latitude: Double? = nil,
            longitude: Double? = nil,
            address: String? = nil,
            locality: String? = nil,
            region: String? = nil,
            country: String? = nil,
            sourceURL: URL? = nil,
            sourceKind: PlaceSourceKind = .manual,
            notes: String = "",
            priority: PlacePriority = .normal,
            status: PlaceStatus = .saved,
            createdAt: Date = .now,
            updatedAt: Date = .now,
            visitedAt: Date? = nil
        ) {
            self.id = id
            self.name = name
            self.typeRaw = type.rawValue
            self.latitude = latitude
            self.longitude = longitude
            self.address = address
            self.locality = locality
            self.region = region
            self.country = country
            self.sourceURL = sourceURL
            self.sourceKindRaw = sourceKind.rawValue
            self.notes = notes
            self.priorityRaw = priority.rawValue
            self.statusRaw = status.rawValue
            self.createdAt = createdAt
            self.updatedAt = updatedAt
            self.visitedAt = visitedAt
        }

        var type: PlaceType {
            get { PlaceType(rawValue: typeRaw) ?? .other }
            set { typeRaw = newValue.rawValue }
        }

        var sourceKind: PlaceSourceKind {
            get { PlaceSourceKind(rawValue: sourceKindRaw) ?? .manual }
            set { sourceKindRaw = newValue.rawValue }
        }

        var priority: PlacePriority {
            get { PlacePriority(rawValue: priorityRaw) ?? .normal }
            set { priorityRaw = newValue.rawValue }
        }

        var status: PlaceStatus {
            get { PlaceStatus(rawValue: statusRaw) ?? .saved }
            set { statusRaw = newValue.rawValue }
        }
    }

    /// Cached National Park from NPS API.
    /// Property-level defaults required for CloudKit. No unique attributes used.
    @Model
    final class NationalPark {
        var id: UUID = UUID()
        var parkCode: String = ""
        var name: String = ""
        var fullName: String = ""
        var descriptionText: String = ""
        var latitude: Double = 0.0
        var longitude: Double = 0.0
        var states: String = ""         // Comma-separated state codes, e.g. "CA,NV"
        var isVisited: Bool = false
        var visitedAt: Date? = nil
        var cachedAt: Date = Date.distantPast  // 30-day refresh gate

        init() {}

        init(
            parkCode: String,
            name: String,
            fullName: String,
            descriptionText: String,
            latitude: Double,
            longitude: Double,
            states: String
        ) {
            self.parkCode = parkCode
            self.name = name
            self.fullName = fullName
            self.descriptionText = descriptionText
            self.latitude = latitude
            self.longitude = longitude
            self.states = states
        }
    }

    /// A hike or trail that the user can mark as completed.
    /// Difficulty stored as raw string for CloudKit compatibility.
    @Model
    final class Trail {
        var id: UUID = UUID()
        var name: String = ""
        var region: String = ""
        var difficultyRaw: String = "moderate"
        var descriptionText: String = ""
        var isCompleted: Bool = false
        var completedAt: Date? = nil

        var difficulty: TrailDifficulty {
            get { TrailDifficulty(rawValue: difficultyRaw) ?? .moderate }
            set { difficultyRaw = newValue.rawValue }
        }

        init() {}
    }

    /// A record of a user completing or visiting an entity (SavedPlace, NationalPark, or Trail).
    /// entityKindRaw is a raw string for CloudKit compatibility.
    @Model
    final class CompletionRecord {
        var id: UUID = UUID()
        var entityKindRaw: String = "savedPlace"
        var entityID: UUID = UUID()
        var visitedAt: Date = Date.distantPast
        var ratingRaw: Int = 0          // 0 = no rating; 1–5 = rated
        var notes: String = ""

        var entityKind: CompletionEntityKind {
            get { CompletionEntityKind(rawValue: entityKindRaw) ?? .savedPlace }
            set { entityKindRaw = newValue.rawValue }
        }

        init() {}
    }
}

// MARK: - Top-level aliases

// App code uses unqualified names — no changes required in existing Swift files.
// SchemaV2.swift's typealiases have been removed; these are the single source of truth.
typealias SavedPlace = SchemaV3.SavedPlace
typealias NationalPark = SchemaV3.NationalPark
typealias Trail = SchemaV3.Trail
typealias CompletionRecord = SchemaV3.CompletionRecord
