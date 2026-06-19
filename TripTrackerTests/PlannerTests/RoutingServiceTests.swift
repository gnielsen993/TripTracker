//
//  RoutingServiceTests.swift
//  TripTrackerTests
//
//  TDD GREEN phase — haversine distance and drive-time estimate are pure functions
//  that ship in Plan 05-01 (Task 2). These tests pass immediately.
//  Referenced by: 05-01 PLAN.md Task 3
//

import Foundation
import Testing
import CoreLocation
@testable import TripTracker

@MainActor
struct RoutingServiceTests {

    // MARK: - haversine

    // haversine distance between two well-known coordinates (Zion ↔ Bryce) should be ~89.7 km.
    @Test func haversineDistanceBetweenKnownCoordinates() {
        // Zion Visitor Center: 37.1997, -113.0263
        // Bryce Canyon Visitor Center: 37.6283, -112.1662
        let zion = CLLocationCoordinate2D(latitude: 37.1997, longitude: -113.0263)
        let bryce = CLLocationCoordinate2D(latitude: 37.6283, longitude: -112.1662)

        let distanceMeters = haversineMeters(from: zion, to: bryce)

        // ~89.7 km (89,674 m) — computed from haversine with R=6,371,000 m; allow ±1%
        let expectedMeters = 89_674.0
        let tolerance = expectedMeters * 0.01
        #expect(abs(distanceMeters - expectedMeters) < tolerance,
                "Expected ~\(expectedMeters) m, got \(distanceMeters) m")
    }

    // haversine between the same coordinate should be zero
    @Test func haversineZeroForSameCoordinate() {
        let coord = CLLocationCoordinate2D(latitude: 37.2, longitude: -113.0)
        let distance = haversineMeters(from: coord, to: coord)
        #expect(distance == 0, "Distance to same coordinate must be 0, got \(distance)")
    }

    // MARK: - DefaultRoutingService.estimatedDriveTime

    // estimatedDriveTime should equal haversineMeters / avgSpeedMPS
    @Test func estimatedDriveTimeEqualsHaversineOverSpeed() {
        let service = DefaultRoutingService()
        let origin = CLLocationCoordinate2D(latitude: 37.1997, longitude: -113.0263)
        let destination = CLLocationCoordinate2D(latitude: 37.6283, longitude: -112.1662)

        let estimatedTime = service.estimatedDriveTime(from: origin, to: destination)
        let meters = haversineMeters(from: origin, to: destination)
        let expectedTime = meters / RoutingConstants.avgSpeedMPS

        #expect(abs(estimatedTime - expectedTime) < 1.0,
                "Expected \(expectedTime) s, got \(estimatedTime) s")
    }

    // estimatedDriveTime for zero distance should be ~0
    @Test func estimatedDriveTimeZeroForZeroDistance() {
        let service = DefaultRoutingService()
        let coord = CLLocationCoordinate2D(latitude: 37.2, longitude: -113.0)
        let time = service.estimatedDriveTime(from: coord, to: coord)
        #expect(time == 0, "Zero-distance estimate should be 0, got \(time)")
    }

    // MockRoutingService returns the stubbed estimate value
    @Test func mockRoutingServiceReturnsStubbedEstimate() {
        var mock = MockRoutingService()
        mock.stubbedEstimate = 3600
        let coord = CLLocationCoordinate2D(latitude: 0, longitude: 0)
        let result = mock.estimatedDriveTime(from: coord, to: coord)
        #expect(result == 3600, "Mock should return stubbed estimate, got \(result)")
    }

    // MockRoutingService throws stubbedError in refinedDriveTime when set
    @Test func mockRoutingServiceThrowsStubbedError() async {
        var mock = MockRoutingService()
        mock.stubbedError = RoutingError.noRoute
        let coord = CLLocationCoordinate2D(latitude: 0, longitude: 0)
        do {
            _ = try await mock.refinedDriveTime(from: coord, to: coord)
            Issue.record("Expected RoutingError.noRoute but got a result")
        } catch let error as RoutingError {
            #expect(error == .noRoute)
        } catch {
            Issue.record("Unexpected error type: \(error)")
        }
    }

    // MockRoutingService returns stubbedRefined when no error
    @Test func mockRoutingServiceReturnsStubbedRefined() async throws {
        var mock = MockRoutingService()
        mock.stubbedRefined = 7200
        let coord = CLLocationCoordinate2D(latitude: 0, longitude: 0)
        let result = try await mock.refinedDriveTime(from: coord, to: coord)
        #expect(result == 7200, "Mock should return stubbed refined, got \(result)")
    }
}
