//
//  MockPlannerEngine.swift
//  TripTrackerTests
//
//  TDD RED phase — references PlannerEngine which does not exist yet.
//  Will compile once Plan 02/03 ships the service protocols.
//
//  Target membership: TripTrackerTests ONLY — never in TripTracker production target.
//

import Foundation
import SwiftData
import CoreLocation
@testable import TripTracker

struct MockPlannerEngine: PlannerEngine {
    var stubbedResult: [PersistentIdentifier] = []
    var stubbedError: Error? = nil

    func generateDayTrip(
        from places: [PersistentIdentifier],
        startingAt origin: CLLocationCoordinate2D
    ) async throws -> [PersistentIdentifier] {
        if let error = stubbedError { throw error }
        return stubbedResult
    }
}
