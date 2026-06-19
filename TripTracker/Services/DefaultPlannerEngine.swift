//
//  DefaultPlannerEngine.swift
//  TripTracker
//
//  Stub implementation of PlannerEngine.
//  Full implementation ships in Plans 05-02 (day trip) and 05-03 (multi-day clustering).
//  This file exists so PlannerTests RED files compile — methods throw to keep tests RED.
//
//  D-16: Deterministic, on-device planner — no live AI calls this phase.
//

import Foundation
import SwiftData
import CoreLocation

/// Placeholder implementation of PlannerEngine.
/// Real algorithms (nearest-neighbor NNS, k-means-lite clustering) ship in Plans 05-02 and 05-03.
struct DefaultPlannerEngine: PlannerEngine {

    /// Day trip generation — ships in Plan 05-02.
    /// Stub: always throws PlannerError.notImplemented to keep RED tests failing at runtime.
    func generateDayTrip(
        from places: [PersistentIdentifier],
        startingAt origin: CLLocationCoordinate2D
    ) async throws -> [PersistentIdentifier] {
        throw PlannerError.notImplemented
    }

    /// Multi-day trip generation — ships in Plan 05-03.
    /// Stub: always throws PlannerError.notImplemented to keep RED tests failing at runtime.
    func generateMultiDayTrip(
        from places: [PersistentIdentifier],
        numDays: Int,
        mustInclude: [PersistentIdentifier]
    ) async throws -> [[PersistentIdentifier]] {
        throw PlannerError.notImplemented
    }
}

// MARK: - Errors

enum PlannerError: Error, LocalizedError {
    case notImplemented
    case insufficientPlaces

    var errorDescription: String? {
        switch self {
        case .notImplemented:
            return "This planner feature is not yet implemented (ships in a later plan)."
        case .insufficientPlaces:
            return "Not enough valid places to generate a trip."
        }
    }
}
