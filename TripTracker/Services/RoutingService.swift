//
//  RoutingService.swift
//  TripTracker
//
//  Mockable boundary for all drive-time computation.
//  Unit tests inject MockRoutingService — no live MKDirections calls.
//
//  D-06: Hybrid drive times — haversine estimate (synchronous) + MKDirections refinement (async).
//  D-07: When MKDirections is unavailable, fall back to haversine estimate.
//  T-05-02: Coordinates clamped to valid range before use.
//

import Foundation
import CoreLocation
import MapKit

// MARK: - Haversine (pure function — accessible via @testable import TripTracker)

/// Computes the great-circle distance in meters between two coordinates using the haversine formula.
func haversineMeters(from: CLLocationCoordinate2D, to: CLLocationCoordinate2D) -> Double {
    let earthRadiusMeters: Double = 6_371_000
    let lat1 = from.latitude * .pi / 180
    let lat2 = to.latitude * .pi / 180
    let deltaLat = (to.latitude - from.latitude) * .pi / 180
    let deltaLon = (to.longitude - from.longitude) * .pi / 180
    let a = sin(deltaLat / 2) * sin(deltaLat / 2)
        + cos(lat1) * cos(lat2)
        * sin(deltaLon / 2) * sin(deltaLon / 2)
    let c = 2 * atan2(sqrt(a), sqrt(1 - a))
    return earthRadiusMeters * c
}

// MARK: - Routing Constants

/// Shared constants for drive-time estimation.
enum RoutingConstants {
    /// Average driving speed in meters per second (55 km/h converted to m/s).
    /// Used for the haversine-based instant estimate (D-06, D-07 fallback).
    static let avgSpeedMPS: Double = 55_000 / 3600
}

// MARK: - Routing Error

enum RoutingError: Error, LocalizedError {
    case noRoute

    var errorDescription: String? {
        switch self {
        case .noRoute:
            return "No driving route could be calculated for the requested leg."
        }
    }
}

// MARK: - Protocol

/// Mockable boundary for all drive-time computation.
/// Unit tests inject MockRoutingService — no live MKDirections calls.
/// Conforming types must be Sendable so they can be injected across actor boundaries.
protocol RoutingService: Sendable {
    /// Haversine estimate — synchronous, instant, always available.
    /// Clamps coordinates before use (T-05-02).
    func estimatedDriveTime(from: CLLocationCoordinate2D, to: CLLocationCoordinate2D) -> TimeInterval

    /// MKDirections-refined drive time — async, may throw if unavailable.
    /// Callers must handle failure and fall back to estimatedDriveTime.
    func refinedDriveTime(from: CLLocationCoordinate2D, to: CLLocationCoordinate2D) async throws -> TimeInterval
}

// MARK: - Default Implementation

/// Production routing service. Uses MKDirections for refined times, haversine for estimates.
struct DefaultRoutingService: RoutingService {

    func estimatedDriveTime(from: CLLocationCoordinate2D, to: CLLocationCoordinate2D) -> TimeInterval {
        let clampedFrom = clamp(from)
        let clampedTo = clamp(to)
        let meters = haversineMeters(from: clampedFrom, to: clampedTo)
        return meters / RoutingConstants.avgSpeedMPS
    }

    func refinedDriveTime(from: CLLocationCoordinate2D, to: CLLocationCoordinate2D) async throws -> TimeInterval {
        let clampedFrom = clamp(from)
        let clampedTo = clamp(to)

        // iOS 26: MKMapItem(location:address:) — MKPlacemark(coordinate:) is deprecated iOS 26.
        let sourceItem = MKMapItem(
            location: CLLocation(latitude: clampedFrom.latitude, longitude: clampedFrom.longitude),
            address: nil
        )
        let destinationItem = MKMapItem(
            location: CLLocation(latitude: clampedTo.latitude, longitude: clampedTo.longitude),
            address: nil
        )

        let request = MKDirections.Request()
        request.source = sourceItem
        request.destination = destinationItem
        request.transportType = .automobile

        let directions = MKDirections(request: request)
        let response = try await directions.calculate()

        guard let travelTime = response.routes.first?.expectedTravelTime else {
            throw RoutingError.noRoute
        }
        return travelTime
    }

    // MARK: - Private

    /// Clamps a coordinate to valid lat[-90,90]/lon[-180,180] range (T-05-02).
    private func clamp(_ coordinate: CLLocationCoordinate2D) -> CLLocationCoordinate2D {
        CLLocationCoordinate2D(
            latitude: min(max(coordinate.latitude, -90), 90),
            longitude: min(max(coordinate.longitude, -180), 180)
        )
    }
}
