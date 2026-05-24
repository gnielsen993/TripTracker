//
//  PlaceLookupService.swift
//  TripTracker
//
//  Protocol stub. Phase 2 refines async signatures and return types once the
//  capture flow defines what it needs.
//

import Foundation

/// Result of a place search query.
///
/// Value type; `Sendable` so results can cross actor boundaries safely.
struct PlaceLookupResult: Sendable {
    /// Display name of the matching place.
    let name: String
    /// WGS-84 latitude, if resolved.
    let latitude: Double?
    /// WGS-84 longitude, if resolved.
    let longitude: Double?
}

/// Resolves free-text place queries to geographic results.
///
/// Conforming types must be `Sendable` so they can be injected into
/// `@MainActor` feature ViewModels without isolation warnings.
/// Phase 2 will narrow the method signature once the capture flow is defined.
protocol PlaceLookupService: Sendable {
    /// Search for places matching `query`.
    ///
    /// - Parameter query: Free-text place name or address.
    /// - Returns: Zero or more matching results, ranked by relevance.
    func search(query: String) async throws -> [PlaceLookupResult]
}
