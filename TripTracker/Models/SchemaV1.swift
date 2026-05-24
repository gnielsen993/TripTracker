//
//  SchemaV1.swift
//  TripTracker
//
//  v1 VersionedSchema. Wraps SavedPlace as a nested @Model.
//  typealias at file bottom keeps all app code using plain SavedPlace.
//  @Attribute(.unique) intentionally absent — incompatible with CloudKit
//  (ModelContainer refuses to load with cloudKitDatabase: .automatic if present).
//  Application-layer deduplication by UUID before insert handles uniqueness (Phase 2).
//

import Foundation
import SwiftData

enum SchemaV1: VersionedSchema {
    static let versionIdentifier = Schema.Version(1, 0, 0)

    static var models: [any PersistentModel.Type] {
        [SchemaV1.SavedPlace.self]
    }
}

extension SchemaV1 {
    @Model
    final class SavedPlace {
        // CRITICAL: @Attribute(.unique) REMOVED — incompatible with CloudKit.
        // ModelContainer refuses to load with cloudKitDatabase: .automatic if present.
        // Deduplication handled at the application layer before insert (Phase 2 save flow).
        //
        // Property-level default values are REQUIRED for CloudKit integration.
        // CloudKit requires all non-optional attributes to have a default value at the
        // property level (not just in init parameters). Without these defaults,
        // ModelContainer fails to load even with isStoredInMemoryOnly: true when the
        // app binary has iCloud CloudKit entitlements.
        var id: UUID = UUID()
        var name: String = ""
        var typeRaw: String = "other"       // PlaceType.other
        var latitude: Double?
        var longitude: Double?
        var address: String?
        var locality: String?
        var region: String?
        var country: String?
        var sourceURL: URL?
        var sourceKindRaw: String = "manual"  // PlaceSourceKind.manual
        var notes: String = ""
        var priorityRaw: String = "normal"    // PlacePriority.normal
        var statusRaw: String = "saved"       // PlaceStatus.saved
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
}

// Top-level alias — all app code continues to use SavedPlace unqualified.
// This preserves backward compatibility: no changes required in existing Swift files.
typealias SavedPlace = SchemaV1.SavedPlace
