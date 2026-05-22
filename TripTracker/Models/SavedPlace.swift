//
//  SavedPlace.swift
//  TripTracker
//
//  v1 schema per docs/App-Triage.md §4. Keep additive; bump
//  schemaVersion in export/import when fields change.
//

import Foundation
import SwiftData

@Model
final class SavedPlace {
    @Attribute(.unique) var id: UUID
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
