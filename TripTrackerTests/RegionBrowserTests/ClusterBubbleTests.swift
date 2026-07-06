//
//  ClusterBubbleTests.swift
//  TripTrackerTests
//
//  TDD RED phase — pins cluster geometry behavior (Plan 09-01).
//  computeClusters is a RED stub (returns []) until Plan 09-03 implements the real algorithm.
//  These tests FAIL intentionally until 09-03 ships. Do not stub the assertions.
//

import Testing
import SwiftData
import CoreLocation
import MapKit
@testable import TripTracker

@MainActor
struct ClusterBubbleTests {

    // Two nearby places within a moderately wide visible region.
    // The wide span ensures both are "visible" to the clustering function.
    private func nearbyPlaces() -> [SavedPlace] {
        // Two places very close together in southern Utah
        let p1 = SavedPlace(
            name: "Zion A",
            latitude: 37.2979,
            longitude: -113.0263
        )
        let p2 = SavedPlace(
            name: "Zion B",
            latitude: 37.2999,
            longitude: -113.0283
        )
        return [p1, p2]
    }

    private func wideRegion() -> MKCoordinateRegion {
        MKCoordinateRegion(
            center: CLLocationCoordinate2D(latitude: 37.3, longitude: -113.0),
            span: MKCoordinateSpan(latitudeDelta: 5.0, longitudeDelta: 5.0)
        )
    }

    // 09-01 (a): computeClusters with two nearby places and a wide span returns
    // at least one cluster whose count is 2.
    // RED: computeClusters returns [] until 09-03.
    @Test func computeClustersReturnsSingleClusterForNearbyPair() {
        let places = nearbyPlaces()
        let region = wideRegion()

        let clusters = computeClusters(places, in: region)

        // At minimum one cluster must exist, and together all clusters
        // must account for both places.
        #expect(!clusters.isEmpty)
        let totalCount = clusters.reduce(0) { $0 + $1.count }
        #expect(totalCount == 2)
    }

    // 09-01 (b): A cluster's count equals the number of member places it represents.
    // RED: computeClusters returns [] until 09-03.
    @Test func clusterCountEqualsNumberOfMemberPlaces() {
        let places = nearbyPlaces()
        let region = wideRegion()

        let clusters = computeClusters(places, in: region)

        // If only one cluster is returned (both places in same cell), its count must be 2.
        if clusters.count == 1 {
            #expect(clusters[0].count == 2)
        } else {
            // Multiple clusters: each count must be at least 1, and their sum must be 2.
            let totalCount = clusters.reduce(0) { $0 + $1.count }
            #expect(totalCount == 2)
            for cluster in clusters {
                #expect(cluster.count >= 1)
            }
        }
    }

    // 09-01 (c): Each cluster's center falls within its bounding region.
    // RED: computeClusters returns [] until 09-03.
    @Test func clusterCenterIsWithinBoundingRegion() {
        let places = nearbyPlaces()
        let region = wideRegion()

        let clusters = computeClusters(places, in: region)

        for cluster in clusters {
            let center = cluster.center
            let boundingCenter = cluster.boundingRegion.center
            let span = cluster.boundingRegion.span

            // Center latitude must be within [boundingCenter.lat ± span.latDelta/2]
            let latMin = boundingCenter.latitude - span.latitudeDelta / 2
            let latMax = boundingCenter.latitude + span.latitudeDelta / 2
            #expect(center.latitude >= latMin)
            #expect(center.latitude <= latMax)

            // Center longitude must be within [boundingCenter.lon ± span.lonDelta/2]
            let lonMin = boundingCenter.longitude - span.longitudeDelta / 2
            let lonMax = boundingCenter.longitude + span.longitudeDelta / 2
            #expect(center.longitude >= lonMin)
            #expect(center.longitude <= lonMax)
        }
    }
}
