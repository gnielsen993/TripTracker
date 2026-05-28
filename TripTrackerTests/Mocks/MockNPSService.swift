//
//  MockNPSService.swift
//  TripTrackerTests
//
//  Mock conforming to NPSService for unit tests.
//  Mirrors MockImportService.swift pattern.
//
//  Target membership: TripTrackerTests ONLY — never compiled into the TripTracker
//  production binary. Satisfies the FOUND-05 mockability requirement.
//

import Foundation
@testable import TripTracker

// Changed to class so callCount can be incremented without `mutating` — the NPSService
// protocol does not mark fetchAndCacheParks as mutating (WR-05).
final class MockNPSService: NPSService {
    var stubbedError: Error? = nil
    var callCount: Int = 0

    func fetchAndCacheParks(apiKey: String) async throws {
        callCount += 1
        if let error = stubbedError { throw error }
        // No-op stub — tests verify side effects via ModelContext inspection.
    }
}
