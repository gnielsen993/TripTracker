//
//  GeoJSONLoaderTests.swift
//  TripTrackerTests
//
//  TDD RED phase — pins TRACK-04 GeoJSON decode pipeline behavior.
//  GeoJSONLoader and the bundled countries-50m.geojson resource are implemented
//  in Plan 03-05. These tests fail to compile until 03-05 ships.
//  Referenced by: 03-01 PLAN.md Task 3
//

import Foundation
import Testing
import SwiftData
import MapKit
@testable import TripTracker

@MainActor
struct GeoJSONLoaderTests {

    // In-memory container helper — never touches disk or CloudKit
    private func makeContainer() throws -> ModelContainer {
        let schema = Schema(SchemaV4.models)
        let config = ModelConfiguration(schema: schema, isStoredInMemoryOnly: true)
        return try ModelContainer(for: schema, configurations: [config])
    }

    // TRACK-04: GeoJSON decode pipeline returns a non-empty overlay array from bundled file
    // RED until GeoJSONLoader + countries-50m.geojson bundled resource exist (Plan 03-05)
    @Test func loadsNonEmptyPolygonsFromBundle() async throws {
        // GeoJSONLoader is implemented in Plan 03-05
        let overlays = await GeoJSONLoader().loadAllOverlays(forResource: "countries-50m.geojson")
        #expect(overlays.isEmpty == false)
    }
}
