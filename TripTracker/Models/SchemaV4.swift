//
//  SchemaV4.swift
//  TripTracker
//
//  V4 VersionedSchema. Adds TripPlan + ItineraryItem for Phase 5 trip planning.
//  All SchemaV3 models are FROZEN copies — identical field names + defaults + init signatures.
//  Uses plan-less additive migration — never pass migrationPlan: to ModelContainer.
//  (FitnessTracker Schema Migration Playbook in project memory)
//
//  CRITICAL RULES (CloudKit compatibility):
//  - Unique attributes incompatible with CloudKit — none used here
//  - All non-optional properties MUST have property-level defaults
//  - No .deleteRule: .deny on any relationship
//  - SavedPlace/NationalPark/Trail/CompletionRecord are FROZEN copies of SchemaV3 versions
//

import Foundation
import SwiftData

enum SchemaV4: VersionedSchema {
    static let versionIdentifier = Schema.Version(4, 0, 0)

    static var models: [any PersistentModel.Type] {
        [
            SchemaV4.SavedPlace.self,
            SchemaV4.NationalPark.self,
            SchemaV4.Trail.self,
            SchemaV4.CompletionRecord.self,
            SchemaV4.TripPlan.self,
            SchemaV4.ItineraryItem.self
        ]
    }
}

// MARK: - Frozen V3 Models

extension SchemaV4 {

    /// FROZEN copy of SchemaV3.SavedPlace.
    /// Field names, defaults, and init signature MUST remain identical to V3.
    /// This stabilizes the V4 schema checksum so plan-less migration works correctly.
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
        /// USPS 2-letter state code (e.g. "UT"). Additive optional field — plan 08-02.
        /// SchemaV4 is plan-less; NO migrationPlan: — property-level default (FitnessTracker playbook).
        var stateCode: String?
        /// ISO 3166-1 alpha-2 country code (e.g. "US"). Additive optional field — plan 08-02.
        /// SchemaV4 is plan-less; NO migrationPlan: — property-level default (FitnessTracker playbook).
        var countryCode: String?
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
            stateCode: String? = nil,
            countryCode: String? = nil,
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
            self.stateCode = stateCode
            self.countryCode = countryCode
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

    // MARK: - New Phase 5 Models

    /// A user-created trip plan containing an ordered list of itinerary items.
    /// All non-optional properties have property-level defaults (CloudKit rule).
    /// Cascade relationship: deleting a TripPlan removes all its ItineraryItems.
    @Model
    final class TripPlan {
        var id: UUID = UUID()
        var title: String = ""
        var startDate: Date?
        var endDate: Date?
        var regionName: String = ""
        var isCompleted: Bool = false
        var completedAt: Date?
        var createdAt: Date = Date.distantPast
        var updatedAt: Date = Date.distantPast

        // CloudKit requires optional array for cascade relationships.
        // Never .deleteRule: .deny (CloudKit incompatible).
        @Relationship(deleteRule: .cascade) var items: [ItineraryItem]? = []

        init() {}

        /// Returns items sorted ascending by sortIndex.
        var orderedItems: [ItineraryItem] {
            (items ?? []).sorted { $0.sortIndex < $1.sortIndex }
        }
    }

    /// A single stop in a TripPlan itinerary.
    /// savedPlaceID is a UUID reference (not a @Relationship) so deleting a SavedPlace
    /// never cascades to remove trip items — the planner handles nil-lookup gracefully.
    @Model
    final class ItineraryItem {
        var id: UUID = UUID()
        var sortIndex: Int = 0
        var dayNumber: Int = 0
        var dayLabel: String = ""
        // UUID reference only — NOT a @Relationship to SavedPlace (A5: avoids cascade on place deletion)
        var savedPlaceID: UUID = UUID()
        var estimatedDriveTimeSeconds: Double = 0
        var isRefined: Bool = false
        var notes: String = ""

        @Relationship var plan: TripPlan?

        init() {}
    }
}

// MARK: - Top-level aliases

// App code uses unqualified names — no changes required in existing Swift files.
// SchemaV3.swift's typealiases have been removed; these are the single source of truth.
typealias SavedPlace = SchemaV4.SavedPlace
typealias NationalPark = SchemaV4.NationalPark
typealias Trail = SchemaV4.Trail
typealias CompletionRecord = SchemaV4.CompletionRecord
typealias TripPlan = SchemaV4.TripPlan
typealias ItineraryItem = SchemaV4.ItineraryItem
