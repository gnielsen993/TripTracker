//
//  MockPlaceLookupService.swift
//  TripTrackerTests
//
//  TDD RED phase — references PlaceLookupService and PlaceLookupResult protocols
//  which do not exist yet. Will compile once Plan 02 ships the service protocols.
//
//  Target membership: TripTrackerTests ONLY — never in TripTracker production target.
//

import Foundation
@testable import TripTracker

struct MockPlaceLookupService: PlaceLookupService {
    var stubbedResults: [PlaceLookupResult] = []
    var stubbedError: Error? = nil

    func search(query: String) async throws -> [PlaceLookupResult] {
        if let error = stubbedError { throw error }
        return stubbedResults
    }
}
