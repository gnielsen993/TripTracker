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
}
