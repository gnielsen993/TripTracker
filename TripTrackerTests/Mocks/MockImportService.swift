//
//  MockImportService.swift
//  TripTrackerTests
//
//  TDD RED phase — references ImportService and ImportedPlaceCandidate which do not
//  exist yet. Will compile once Plan 02 ships the service protocols.
//
//  Target membership: TripTrackerTests ONLY — never in TripTracker production target.
//

import Foundation
@testable import TripTracker

struct MockImportService: ImportService {
    var stubbedCandidate: ImportedPlaceCandidate? = nil
    var stubbedError: Error? = nil

    func extractPlace(from url: URL) async throws -> ImportedPlaceCandidate {
        if let error = stubbedError { throw error }
        return stubbedCandidate ?? ImportedPlaceCandidate(
            name: "Mock Place", coordinate: nil, sourceURL: url, confidence: .high
        )
    }
}
