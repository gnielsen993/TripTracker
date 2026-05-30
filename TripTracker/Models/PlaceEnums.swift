//
//  PlaceEnums.swift
//  TripTracker
//
//  Enum cases stored as raw strings on SavedPlace so that
//  schema migrations stay additive and CloudKit-friendly.
//

import Foundation

enum PlaceType: String, CaseIterable, Codable, Sendable {
    case hike
    case restaurant
    case lodging
    case viewpoint
    case activity
    case city
    case park
    case pullOff
    case other

    var displayName: String {
        switch self {
        case .hike: "Hike"
        case .restaurant: "Restaurant"
        case .lodging: "Lodging"
        case .viewpoint: "Viewpoint"
        case .activity: "Activity"
        case .city: "City / Region"
        case .park: "Park / Nature"
        case .pullOff: "Pull-off"
        case .other: "Other"
        }
    }

    var symbolName: String {
        switch self {
        case .hike: "figure.hiking"
        case .restaurant: "fork.knife"
        case .lodging: "bed.double"
        case .viewpoint: "binoculars"
        case .activity: "ticket"
        case .city: "building.2"
        case .park: "tree"
        case .pullOff: "car.side.and.exclamationmark"
        case .other: "mappin"
        }
    }
}

enum PlaceSourceKind: String, CaseIterable, Codable, Sendable {
    case manual
    case shareSheet
    case url
    case screenshot
    case googleMaps
    case tiktok
    case instagram
    case youtube
    case blog
    case unknown
    case kmzImport   // Added in SchemaV3 for KMZ/KML file import
}

enum PlacePriority: String, CaseIterable, Codable, Sendable {
    case low
    case normal
    case high
    case mustDo

    var displayName: String {
        switch self {
        case .low: "Low"
        case .normal: "Normal"
        case .high: "High"
        case .mustDo: "Must do"
        }
    }
}

enum PlaceStatus: String, CaseIterable, Codable, Sendable {
    case saved
    case planned
    case visited
    case archived
}
