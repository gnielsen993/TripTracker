//
//  MockPlannerEngine.swift
//  TripTrackerTests
//
//  Test double for PlannerEngine — returns configurable stub values.
//  Extended in Phase 5 (05-01) to conform to the widened protocol with generateMultiDayTrip.
//
//  Target membership: TripTrackerTests ONLY — never in TripTracker production target.
//

import Foundation
import SwiftData
import CoreLocation
@testable import TripTracker

struct MockPlannerEngine: PlannerEngine {
    var stubbedResult: [PersistentIdentifier] = []
    var stubbedMultiDayResult: [[PersistentIdentifier]] = []
    var stubbedError: Error? = nil

    func generateDayTrip(
        from places: [PersistentIdentifier],
        startingAt origin: CLLocationCoordinate2D
    ) async throws -> [PersistentIdentifier] {
        if let error = stubbedError { throw error }
        return stubbedResult
    }

    func generateMultiDayTrip(
        from places: [PersistentIdentifier],
        numDays: Int,
        mustInclude: [PersistentIdentifier]
    ) async throws -> [[PersistentIdentifier]] {
        if let error = stubbedError { throw error }
        return stubbedMultiDayResult
    }
}
