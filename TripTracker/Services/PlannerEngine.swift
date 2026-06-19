//
//  PlannerEngine.swift
//  TripTracker
//
//  Protocol for on-device trip generation. Phase 5 refines this.
//  CLLocationCoordinate2D verified Sendable under Swift 6 strict concurrency
//  with iOS 26.2 SDK — no Coordinate wrapper struct needed (RESEARCH.md §Research Area 1).
//
//  D-16: Deterministic, on-device planner — no live AI calls this phase.
//  Protocol boundary is clean so an AI-backed implementation can slot in later.
//

import Foundation
import SwiftData
import CoreLocation

/// Generates ordered trip itineraries from a set of saved places.
///
/// Conforming types must be `Sendable` so they can be injected into
/// `@MainActor` feature ViewModels without isolation warnings.
protocol PlannerEngine: Sendable {
    /// Produce an ordered day-trip itinerary from the given saved places.
    ///
    /// - Parameters:
    ///   - places: Persistent identifiers of the `SavedPlace` models to include.
    ///   - origin: The trip start coordinate (e.g., hotel or home).
    /// - Returns: Ordered persistent identifiers representing the day-trip route.
    /// - Throws: If a valid itinerary cannot be generated.
    func generateDayTrip(
        from places: [PersistentIdentifier],
        startingAt origin: CLLocationCoordinate2D
    ) async throws -> [PersistentIdentifier]

    /// Cluster saved places into a multi-day itinerary.
    ///
    /// - Parameters:
    ///   - places: Persistent identifiers of the `SavedPlace` models to include.
    ///   - numDays: Target number of days; determines cluster count.
    ///   - mustInclude: Places anchored to their nearest cluster (D-11).
    /// - Returns: Array of days; each inner array is ordered PersistentIdentifiers for that day.
    /// - Throws: If a valid itinerary cannot be generated.
    func generateMultiDayTrip(
        from places: [PersistentIdentifier],
        numDays: Int,
        mustInclude: [PersistentIdentifier]
    ) async throws -> [[PersistentIdentifier]]
}
