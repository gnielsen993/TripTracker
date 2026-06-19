//
//  MapExportTests.swift
//  TripTrackerTests
//
//  TDD GREEN phase — MapExportService pure functions ship in Plan 05-01 (Task 2).
//  All tests in this file pass immediately.
//  PLAN-05: User can export a trip as a route to Apple Maps or Google Maps.
//  Referenced by: 05-01 PLAN.md Task 3
//

import Foundation
import Testing
import CoreLocation
@testable import TripTracker

@MainActor
struct MapExportTests {

    // MARK: - googleMapsURL

    // A URL for 1 stop returns nil (no route possible)
    @Test func googleMapsURLReturnsNilForOneStop() {
        let stops = [CLLocationCoordinate2D(latitude: 37.0, longitude: -112.5)]
        let url = MapExportService.googleMapsURL(stops: stops)
        #expect(url == nil, "Expected nil URL for single stop")
    }

    // A URL for 0 stops returns nil
    @Test func googleMapsURLReturnsNilForNoStops() {
        let url = MapExportService.googleMapsURL(stops: [])
        #expect(url == nil, "Expected nil URL for zero stops")
    }

    // A URL for 2 stops should contain origin and destination query items
    @Test func googleMapsURLForTwoStopsContainsOriginAndDestination() throws {
        let stops: [CLLocationCoordinate2D] = [
            CLLocationCoordinate2D(latitude: 37.0, longitude: -112.5),
            CLLocationCoordinate2D(latitude: 38.0, longitude: -113.0)
        ]
        let url = try #require(MapExportService.googleMapsURL(stops: stops),
                               "Expected non-nil URL for 2 stops")
        let urlString = url.absoluteString
        #expect(urlString.contains("origin="), "URL should contain origin parameter")
        #expect(urlString.contains("destination="), "URL should contain destination parameter")
        #expect(urlString.contains("travelmode=driving"), "URL should specify driving mode")
    }

    // A URL for 3 stops should contain origin, destination, and a waypoints item for the middle stop.
    // Pipe-delimiter only appears when there are 2+ intermediate stops (4+ total stops).
    @Test func googleMapsURLForThreeStopsContainsWaypoints() throws {
        let stops: [CLLocationCoordinate2D] = [
            CLLocationCoordinate2D(latitude: 37.0, longitude: -112.5),
            CLLocationCoordinate2D(latitude: 37.5, longitude: -113.0),  // single middle stop
            CLLocationCoordinate2D(latitude: 38.0, longitude: -113.5)
        ]
        let url = try #require(MapExportService.googleMapsURL(stops: stops),
                               "Expected non-nil URL for 3 stops")
        let urlString = url.absoluteString
        #expect(urlString.contains("origin="), "URL should contain origin")
        #expect(urlString.contains("destination="), "URL should contain destination")
        #expect(urlString.contains("waypoints="), "URL should contain waypoints for 3 stops")
        // With only 1 intermediate stop there is no pipe. Verify for 4 stops instead:
        let fourStops: [CLLocationCoordinate2D] = [
            CLLocationCoordinate2D(latitude: 37.0, longitude: -112.5),
            CLLocationCoordinate2D(latitude: 37.3, longitude: -112.7),
            CLLocationCoordinate2D(latitude: 37.6, longitude: -113.0),
            CLLocationCoordinate2D(latitude: 38.0, longitude: -113.5)
        ]
        let url4 = try #require(MapExportService.googleMapsURL(stops: fourStops),
                                "Expected non-nil URL for 4 stops")
        let url4String = url4.absoluteString
        let hasPipe = url4String.contains("|") || url4String.contains("%7C")
        #expect(hasPipe, "Two intermediate stops must be pipe-delimited: \(url4String)")
    }

    // The URL should be a valid URL (not nil, parseable)
    @Test func googleMapsURLProducesValidURL() throws {
        let stops: [CLLocationCoordinate2D] = [
            CLLocationCoordinate2D(latitude: 37.2, longitude: -112.8),
            CLLocationCoordinate2D(latitude: 37.9, longitude: -113.1)
        ]
        let url = try #require(MapExportService.googleMapsURL(stops: stops))
        // Verify it's a valid HTTPS URL
        #expect(url.scheme == "https", "URL scheme should be https")
        #expect(url.host?.contains("google.com") == true, "URL host should be google.com")
    }

    // The URL should NOT be constructed via string concatenation — verify percent-encoding works
    @Test func googleMapsURLHandlesNegativeCoordinatesCorrectly() throws {
        // Negative longitude is common for US locations; ensure it appears correctly encoded
        let stops: [CLLocationCoordinate2D] = [
            CLLocationCoordinate2D(latitude: 37.1997, longitude: -113.0263),
            CLLocationCoordinate2D(latitude: 37.6283, longitude: -112.1662)
        ]
        let url = try #require(MapExportService.googleMapsURL(stops: stops))
        let urlString = url.absoluteString
        // The minus sign should be present (either as-is or percent-encoded)
        #expect(urlString.contains("-"), "Negative coordinates must be preserved in URL")
    }

    // MARK: - appleMapItems

    // appleMapItems returns MKMapItem for each coordinate
    @Test func appleMapItemsCountMatchesCoordinateCount() {
        let stops: [CLLocationCoordinate2D] = [
            CLLocationCoordinate2D(latitude: 37.0, longitude: -112.5),
            CLLocationCoordinate2D(latitude: 38.0, longitude: -113.0),
            CLLocationCoordinate2D(latitude: 39.0, longitude: -113.5)
        ]
        let items = MapExportService.appleMapItems(from: stops)
        #expect(items.count == 3, "Expected 3 MKMapItem, got \(items.count)")
    }

    // Empty input produces empty result
    @Test func appleMapItemsForEmptyCoordinatesReturnsEmpty() {
        let items = MapExportService.appleMapItems(from: [])
        #expect(items.isEmpty, "Expected empty array for empty input")
    }
}
