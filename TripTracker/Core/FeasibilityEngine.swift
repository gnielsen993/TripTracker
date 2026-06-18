//
//  FeasibilityEngine.swift
//  TripTracker
//
//  Pure free functions for trip feasibility analysis.
//  No SwiftData dependency — all inputs are value types.
//  Accessible via @testable import TripTracker in unit tests.
//
//  D-03: Default "too much driving" threshold is 6 hours/day.
//  D-04: Warnings are warn-only, never blocking.
//  D-05: Simple backtracking heuristic flags a stop that adds significant detour.
//

import Foundation
import CoreLocation

// MARK: - FeasibilityWarning

/// A warning about a potential feasibility issue in a trip itinerary.
/// Warnings are informational only — they never block trip generation (D-04).
struct FeasibilityWarning: Equatable {
    /// The kind of feasibility issue detected.
    enum Kind: Equatable {
        /// Total driving time for the day exceeds the threshold (D-03).
        case excessiveDriving
        /// Too many stops in a single day may make the itinerary feel rushed.
        case overpackedStops
        /// A stop adds a significant backtrack relative to the route's overall direction (D-05).
        case backtracking(stopIndex: Int)
    }

    let kind: Kind
    let message: String
}

// MARK: - Feasibility Check Functions

/// Checks whether the total drive time for a trip day exceeds the threshold.
///
/// - Parameters:
///   - totalDriveSeconds: Summed estimated drive time across all legs (seconds).
///   - thresholdSeconds: Warning threshold (default 6 hours per D-03).
///     The Settings UI can pass a user-configured value here — no schema change needed.
/// - Returns: A `FeasibilityWarning` if the threshold is exceeded, otherwise `nil`.
func checkExcessiveDriving(
    totalDriveSeconds: Double,
    thresholdSeconds: Double = 6 * 3600
) -> FeasibilityWarning? {
    guard totalDriveSeconds > thresholdSeconds else { return nil }
    let hours = totalDriveSeconds / 3600
    let formatted = String(format: "%.0f", hours)
    return FeasibilityWarning(
        kind: .excessiveDriving,
        message: "~\(formatted)h driving — long day"
    )
}

/// Checks whether a day has too many stops to complete comfortably.
///
/// - Parameters:
///   - stopCount: Number of stops in the day's itinerary.
///   - threshold: Warning threshold (default 7 stops).
/// - Returns: A `FeasibilityWarning` if the stop count exceeds the threshold, otherwise `nil`.
func checkOverpackedStops(
    stopCount: Int,
    threshold: Int = 7
) -> FeasibilityWarning? {
    guard stopCount > threshold else { return nil }
    return FeasibilityWarning(
        kind: .overpackedStops,
        message: "\(stopCount) stops may be tight"
    )
}

/// Checks for stops that add significant backtracking relative to the overall route direction.
///
/// A stop is flagged when the cumulative distance of going to it and back to the route
/// exceeds the detour threshold times the direct leg distance (D-05).
///
/// - Parameters:
///   - stops: Ordered coordinates of all stops in the itinerary.
///   - detourThreshold: Fractional overhead above which a stop is considered backtracking.
///     Default 0.4 means flagged when overhead > 0.4 × 2 = 80% of direct distance.
/// - Returns: Array of warnings (one per flagged stop, zero for straight-line routes).
func checkBacktracking(
    stops: [CLLocationCoordinate2D],
    detourThreshold: Double = 0.4
) -> [FeasibilityWarning] {
    guard stops.count >= 3 else { return [] }
    var warnings: [FeasibilityWarning] = []

    // For each middle stop (index 1..<count-1), compare the two-leg detour
    // distance against going directly from the prior to the next stop.
    for i in 1..<(stops.count - 1) {
        let prev = stops[i - 1]
        let current = stops[i]
        let next = stops[i + 1]

        let directDistance = haversineMeters(from: prev, to: next)
        let detourDistance = haversineMeters(from: prev, to: current)
            + haversineMeters(from: current, to: next)

        // Overhead fraction: how much longer the detour is versus going direct.
        // Flag when overhead > detourThreshold * 2 (i.e. 80% more distance by default).
        let overhead = directDistance > 0
            ? (detourDistance - directDistance) / directDistance
            : 0

        if overhead > detourThreshold * 2 {
            let stopNumber = i + 1  // 1-based for display
            warnings.append(FeasibilityWarning(
                kind: .backtracking(stopIndex: i),
                message: "Stop \(stopNumber) adds significant backtrack"
            ))
        }
    }

    return warnings
}
