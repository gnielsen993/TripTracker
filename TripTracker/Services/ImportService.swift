//
//  ImportService.swift
//  TripTracker
//
//  Import service protocol and supporting types.
//  Phase 4 replaces the Double confidence field with ImportConfidence enum
//  and adds a coordinate field to ImportedPlaceCandidate.
//

import Foundation
import CoreLocation

/// Confidence tier for URL import extraction. Replaces the former Double field.
/// String raw value for serialization compatibility.
/// Sendable so candidates can cross actor boundaries without compiler warnings.
enum ImportConfidence: String, Sendable, CaseIterable {
    case high
    case medium
    case low

    /// Human-readable label for display in the import confirmation UI.
    var localizedLabel: String {
        switch self {
        case .high:   "High confidence"
        case .medium: "Medium confidence"
        case .low:    "Low confidence — verify below"
        }
    }
}

/// A candidate place extracted from an imported URL (TikTok, Instagram, etc.).
///
/// Value type; `Sendable` so candidates can be passed across actor boundaries.
struct ImportedPlaceCandidate: Sendable {
    /// Human-readable name of the extracted place.
    let name: String
    /// Geographic coordinate resolved from the extracted place name.
    /// Nil when geocoding fails or the extraction confidence is too low to attempt geocoding.
    let coordinate: CLLocationCoordinate2D?
    /// The source URL the candidate was extracted from.
    let sourceURL: URL
    /// Extraction confidence tier.
    let confidence: ImportConfidence
}

/// Extracts a place candidate from a user-shared URL.
///
/// Conforming types must be `Sendable` so they can be injected into
/// `@MainActor` feature ViewModels without isolation warnings.
protocol ImportService: Sendable {
    /// Attempt to extract a place from `url`.
    ///
    /// - Parameter url: A share-sheet URL (TikTok, Instagram, Google Maps, etc.).
    /// - Returns: The best place candidate found at the URL.
    /// - Throws: If no place can be extracted or the URL is unreachable.
    func extractPlace(from url: URL) async throws -> ImportedPlaceCandidate
}
