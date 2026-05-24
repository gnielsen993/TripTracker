//
//  ImportService.swift
//  TripTracker
//
//  Protocol stub. Phase 4 (import pipeline) refines this.
//

import Foundation

/// A candidate place extracted from an imported URL (TikTok, Instagram, etc.).
///
/// Value type; `Sendable` so candidates can be passed across actor boundaries.
struct ImportedPlaceCandidate: Sendable {
    /// Human-readable name of the extracted place.
    let name: String
    /// The source URL the candidate was extracted from.
    let sourceURL: URL
    /// Extraction confidence in the range 0.0 – 1.0.
    ///
    /// Phase 4 replaces this `Double` with a typed confidence enum once
    /// the import pipeline defines its confidence tiers.
    let confidence: Double
}

/// Extracts a place candidate from a user-shared URL.
///
/// Conforming types must be `Sendable` so they can be injected into
/// `@MainActor` feature ViewModels without isolation warnings.
/// Phase 4 (import pipeline) will refine the method signature.
protocol ImportService: Sendable {
    /// Attempt to extract a place from `url`.
    ///
    /// - Parameter url: A share-sheet URL (TikTok, Instagram, Google Maps, etc.).
    /// - Returns: The best place candidate found at the URL.
    /// - Throws: If no place can be extracted or the URL is unreachable.
    func extractPlace(from url: URL) async throws -> ImportedPlaceCandidate
}
