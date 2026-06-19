//
//  MockRoutingService.swift
//  TripTrackerTests
//
//  Test double for RoutingService — returns configurable stub values.
//  No live MKDirections calls; safe for unit test execution without network.
//
//  Target membership: TripTrackerTests ONLY — never in TripTracker production target.
//

import Foundation
import CoreLocation
@testable import TripTracker

struct MockRoutingService: RoutingService {
    var stubbedEstimate: TimeInterval = 0
    var stubbedRefined: TimeInterval = 0
    var stubbedError: Error? = nil

    func estimatedDriveTime(from: CLLocationCoordinate2D, to: CLLocationCoordinate2D) -> TimeInterval {
        stubbedEstimate
    }

    func refinedDriveTime(from: CLLocationCoordinate2D, to: CLLocationCoordinate2D) async throws -> TimeInterval {
        if let error = stubbedError { throw error }
        return stubbedRefined
    }
}
