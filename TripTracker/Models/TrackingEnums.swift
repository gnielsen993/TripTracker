//
//  TrackingEnums.swift
//  TripTracker
//
//  Raw-string enums for adventure tracking models.
//  Mirrors PlaceEnums.swift pattern: String, CaseIterable, Codable, Sendable.
//  Raw values are stored in @Model fields; computed properties expose typed accessors.
//

import Foundation

/// Difficulty level for a hike or trail.
/// Stored as a raw string on Trail.difficultyRaw for CloudKit compatibility.
enum TrailDifficulty: String, CaseIterable, Codable, Sendable {
    case easy
    case moderate
    case hard
    case strenuous

    var displayName: String {
        switch self {
        case .easy: "Easy"
        case .moderate: "Moderate"
        case .hard: "Hard"
        case .strenuous: "Strenuous"
        }
    }
}

/// The kind of entity a CompletionRecord references.
/// Stored as a raw string on CompletionRecord.entityKindRaw for CloudKit compatibility.
enum CompletionEntityKind: String, CaseIterable, Codable, Sendable {
    case savedPlace
    case nationalPark
    case trail
}
