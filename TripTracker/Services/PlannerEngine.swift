//
//  PlannerEngine.swift
//  TripTracker
//
//  Protocol stub. Phase 5 (trip planning) refines this.
//  CLLocationCoordinate2D is a C struct — verify Sendable conformance at
//  implementation time; if the compiler rejects it, wrap in a Sendable struct
//  named Coordinate with lat: Double, lon: Double and update MockPlannerEngine.
//

import Foundation
import SwiftData
import CoreLocation

/// Generates ordered day-trip itineraries from a set of saved places.
///
/// Conforming types must be `Sendable` so they can be injected into
/// `@MainActor` feature ViewModels without isolation warnings.
/// Phase 5 (trip planning) will refine the method signature.
protocol PlannerEngine: Sendable {
    /// Produce an ordered itinerary from the given saved places.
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
}
