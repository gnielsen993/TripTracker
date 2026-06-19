//
//  FeasibilityTests.swift
//  TripTrackerTests
//
//  TDD GREEN phase — FeasibilityEngine pure functions ship in Plan 05-01 (Task 2).
//  All tests in this file pass immediately.
//  Referenced by: 05-01 PLAN.md Task 3
//

import Foundation
import Testing
import CoreLocation
@testable import TripTracker

@MainActor
struct FeasibilityTests {

    // MARK: - checkExcessiveDriving

    // Driving above the default 6h threshold should return a warning
    @Test func checkExcessiveDrivingAboveThreshold() {
        let warning = checkExcessiveDriving(totalDriveSeconds: 7 * 3600)
        #expect(warning != nil, "Expected a warning for 7h of driving")
        #expect(warning?.kind == .excessiveDriving)
    }

    // Driving exactly at the threshold should not warn
    @Test func checkExcessiveDrivingAtThresholdReturnsNil() {
        let warning = checkExcessiveDriving(totalDriveSeconds: 6 * 3600)
        #expect(warning == nil, "No warning expected for exactly 6h")
    }

    // Driving below the threshold should not warn
    @Test func checkExcessiveDrivingBelowThresholdReturnsNil() {
        let warning = checkExcessiveDriving(totalDriveSeconds: 5 * 3600)
        #expect(warning == nil, "No warning expected for 5h of driving")
    }

    // Custom threshold — 4h — should warn for 5h
    @Test func checkExcessiveDrivingCustomThreshold() {
        let warning = checkExcessiveDriving(totalDriveSeconds: 5 * 3600, thresholdSeconds: 4 * 3600)
        #expect(warning != nil, "Expected warning with custom 4h threshold")
        #expect(warning?.kind == .excessiveDriving)
    }

    // MARK: - checkOverpackedStops

    // More than the default 7 stops should produce a warning
    @Test func checkOverpackedStopsAboveThreshold() {
        let warning = checkOverpackedStops(stopCount: 8)
        #expect(warning != nil, "Expected overpack warning for 8 stops")
        #expect(warning?.kind == .overpackedStops)
    }

    // Exactly at threshold should not warn
    @Test func checkOverpackedStopsAtThresholdReturnsNil() {
        let warning = checkOverpackedStops(stopCount: 7)
        #expect(warning == nil, "No warning expected for exactly 7 stops")
    }

    // 5 stops should be fine
    @Test func checkOverpackedStopsBelowThresholdReturnsNil() {
        let warning = checkOverpackedStops(stopCount: 5)
        #expect(warning == nil, "No warning expected for 5 stops")
    }

    // MARK: - checkBacktracking

    // A straight-line route (A→B→C same direction) should not produce backtracking warnings
    @Test func checkBacktrackingNoneForStraightLine() {
        // Three stops going roughly east along the same latitude line
        let stops: [CLLocationCoordinate2D] = [
            CLLocationCoordinate2D(latitude: 37.0, longitude: -115.0),  // west
            CLLocationCoordinate2D(latitude: 37.0, longitude: -113.0),  // middle
            CLLocationCoordinate2D(latitude: 37.0, longitude: -111.0)   // east
        ]
        let warnings = checkBacktracking(stops: stops)
        #expect(warnings.isEmpty, "No backtracking expected for straight-line route")
    }

    // A stop that requires going far out of the way and back should be flagged
    @Test func checkBacktrackingFlagsOutOfWayMiddleStop() {
        // A→B→C where B is far north and A and C are co-located in south Utah
        // A and C are ~1 km apart (minimal direct distance)
        // B is 200+ km north — massive detour
        let stops: [CLLocationCoordinate2D] = [
            CLLocationCoordinate2D(latitude: 37.0, longitude: -112.5),  // A (Bryce-ish)
            CLLocationCoordinate2D(latitude: 40.0, longitude: -112.5),  // B (far north — ~330km detour)
            CLLocationCoordinate2D(latitude: 37.1, longitude: -112.5)   // C (near A)
        ]
        let warnings = checkBacktracking(stops: stops)
        #expect(!warnings.isEmpty, "Expected a backtracking warning for out-of-way stop")
        if let first = warnings.first {
            if case .backtracking(let stopIndex) = first.kind {
                #expect(stopIndex == 1, "Middle stop (index 1) should be flagged")
            } else {
                Issue.record("Expected .backtracking kind, got \(first.kind)")
            }
        }
    }

    // Fewer than 3 stops should never produce backtracking warnings (no middle stop)
    @Test func checkBacktrackingRequiresAtLeastThreeStops() {
        let stops: [CLLocationCoordinate2D] = [
            CLLocationCoordinate2D(latitude: 37.0, longitude: -112.5),
            CLLocationCoordinate2D(latitude: 38.0, longitude: -113.0)
        ]
        let warnings = checkBacktracking(stops: stops)
        #expect(warnings.isEmpty, "No backtracking warnings expected for fewer than 3 stops")
    }

    // MARK: - feasibilityWarnings(for:) — per-day aggregation

    private func makeStop(
        dayNumber: Int,
        driveTimeSeconds: TimeInterval,
        latitude: Double,
        longitude: Double
    ) -> DraftStop {
        DraftStop(
            placeID: UUID(),
            name: "Stop",
            coordinate: CLLocationCoordinate2D(latitude: latitude, longitude: longitude),
            driveTimeSeconds: driveTimeSeconds,
            dayNumber: dayNumber
        )
    }

    // A 3-day trip with 2h/day each day (total 6h) should yield zero excessiveDriving warnings
    // because each individual day is under the 6h threshold.
    @Test func perDayFeasibility_threeDaysWith2hEachProducesNoExcessiveDrivingWarnings() {
        var stops: [DraftStop] = []
        for day in 1...3 {
            // 2h driving split across two stops per day
            stops.append(makeStop(dayNumber: day, driveTimeSeconds: 3600, latitude: 37.0 + Double(day) * 0.1, longitude: -112.5))
            stops.append(makeStop(dayNumber: day, driveTimeSeconds: 3600, latitude: 37.1 + Double(day) * 0.1, longitude: -112.4))
        }
        let warnings = feasibilityWarnings(for: stops)
        let drivingWarnings = warnings.filter { $0.kind == .excessiveDriving }
        #expect(drivingWarnings.isEmpty, "3-day trip with 2h/day should produce no excessiveDriving warnings; got \(drivingWarnings.count)")
    }

    // A 1-day trip with 7h driving should yield exactly one excessiveDriving warning.
    @Test func perDayFeasibility_singleDayWith7hProducesOneExcessiveDrivingWarning() {
        let stops = [
            makeStop(dayNumber: 1, driveTimeSeconds: 3.5 * 3600, latitude: 37.0, longitude: -112.5),
            makeStop(dayNumber: 1, driveTimeSeconds: 3.5 * 3600, latitude: 37.1, longitude: -112.4)
        ]
        let warnings = feasibilityWarnings(for: stops)
        let drivingWarnings = warnings.filter { $0.kind == .excessiveDriving }
        #expect(drivingWarnings.count == 1, "1-day trip with 7h driving should produce exactly one excessiveDriving warning; got \(drivingWarnings.count)")
    }

    // A day with 8 stops among multiple days gives exactly one overpackedStops warning for that day.
    @Test func perDayFeasibility_oneDayWith8StopsProducesOneOverpackedWarning() {
        var stops: [DraftStop] = []
        // Day 1: 8 stops (over the 7-stop threshold)
        for i in 0..<8 {
            stops.append(makeStop(dayNumber: 1, driveTimeSeconds: 100, latitude: 37.0 + Double(i) * 0.01, longitude: -112.5))
        }
        // Day 2: 3 stops (under threshold)
        for i in 0..<3 {
            stops.append(makeStop(dayNumber: 2, driveTimeSeconds: 100, latitude: 38.0 + Double(i) * 0.01, longitude: -112.5))
        }
        let warnings = feasibilityWarnings(for: stops)
        let overpackWarnings = warnings.filter { $0.kind == .overpackedStops }
        #expect(overpackWarnings.count == 1, "Only day 1 should trigger overpackedStops; got \(overpackWarnings.count)")
    }

    // A 2-day trip whose only apparent "backtrack" is the gap between day 1's last stop and
    // day 2's first stop should produce zero backtracking warnings (evaluated per day).
    @Test func perDayFeasibility_crossDayOnlyBacktrackProducesNoWarnings() {
        // Day 1: two stops going east A→B (straight line, no backtrack within day)
        let day1Stops = [
            makeStop(dayNumber: 1, driveTimeSeconds: 600, latitude: 37.0, longitude: -115.0),
            makeStop(dayNumber: 1, driveTimeSeconds: 600, latitude: 37.0, longitude: -113.0)
        ]
        // Day 2: one stop far north (would look like backtrack cross-day, but day 1 only has 2 stops → no middle stop)
        let day2Stops = [
            makeStop(dayNumber: 2, driveTimeSeconds: 600, latitude: 40.0, longitude: -112.5)
        ]
        let stops = day1Stops + day2Stops
        let warnings = feasibilityWarnings(for: stops)
        let backtrackWarnings = warnings.filter {
            if case .backtracking = $0.kind { return true }
            return false
        }
        #expect(backtrackWarnings.isEmpty, "Cross-day gap should not generate backtracking warnings; got \(backtrackWarnings.count)")
    }

    // A genuine within-day detour still produces a backtracking warning.
    @Test func perDayFeasibility_withinDayDetourProducesBacktrackingWarning() {
        // A→B→C where B is far north off the A→C route (day 1 only)
        let stops = [
            makeStop(dayNumber: 1, driveTimeSeconds: 600, latitude: 37.0, longitude: -112.5),  // A
            makeStop(dayNumber: 1, driveTimeSeconds: 600, latitude: 40.0, longitude: -112.5),  // B (far north detour)
            makeStop(dayNumber: 1, driveTimeSeconds: 600, latitude: 37.1, longitude: -112.5)   // C (near A)
        ]
        let warnings = feasibilityWarnings(for: stops)
        let backtrackWarnings = warnings.filter {
            if case .backtracking = $0.kind { return true }
            return false
        }
        #expect(!backtrackWarnings.isEmpty, "A massive within-day detour should generate a backtracking warning")
    }

    // Empty stops array should produce no warnings and not crash.
    @Test func perDayFeasibility_emptyStopsProducesNoWarnings() {
        let warnings = feasibilityWarnings(for: [])
        #expect(warnings.isEmpty, "Empty stops should produce no warnings")
    }
}
