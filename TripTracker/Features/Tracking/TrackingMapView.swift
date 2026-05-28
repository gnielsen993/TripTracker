//
//  TrackingMapView.swift
//  TripTracker
//
//  UIViewRepresentable wrapping MKMapView for the Tracking tab globe hero (TRACK-03).
//
//  Key contracts:
//    1. Camera is set ONCE in makeUIView — NEVER in updateUIView (Pitfall 1: resetting the
//       camera in updateUIView destroys the user's pan/zoom state on every SwiftUI redraw).
//    2. Uses MKHybridMapConfiguration(elevationStyle: .realistic) — the modern API
//       (the pre-iOS-16 mapType setter is deprecated and must not be used).
//    3. updateUIView swaps overlays and swaps annotations based on showAllParks without
//       touching the camera.
//    4. No SwiftUI declarative Map view — UIKit MKMapView is required for MKMapViewDelegate
//       polygon renderer callbacks (declarative Map does not expose delegate-level renderers).
//    5. Gestures: all standard MKMapView gestures remain enabled (D-02).
//
//  Accessibility: accessibilityLabel "Adventure tracking map. Visited regions shown in teal."
//  per UI-SPEC §2.
//
//  Initial camera:
//    center: 39°N 98°W (geographic center of the contiguous USA — US is fully visible)
//    altitude: 15,000,000 m (~15,000 km)
//    pitch: 0, heading: 0
//
//  The coordinator's accentColor is updated in updateUIView so park pin tints always reflect
//  the currently selected theme preset without recreating the coordinator.
//

import SwiftUI
import MapKit

// MARK: - TrackingMapView

/// `UIViewRepresentable` wrapping `MKMapView` that renders the adventure tracking globe.
///
/// Inputs from `TrackingViewModel`:
/// - `visitedPolygons`: `MKPolygon` overlays decoded from bundled GeoJSON for visited states/countries
/// - `visitedParkAnnotations`: annotations for parks the user has marked visited
/// - `allParkAnnotations`: annotations for all cached national parks
/// - `showAllParks`: when `true`, all parks shown; when `false`, only visited parks
/// - `accentColor`: current theme accent converted to `UIColor` for visited pin tinting
///
/// Do NOT use the SwiftUI declarative map or its polygon overlay type here —
/// polygon rendering requires the UIKit `MKMapViewDelegate.rendererFor` callback,
/// which is only available via `UIViewRepresentable`.
struct TrackingMapView: UIViewRepresentable {

    // MARK: - Inputs

    /// MKPolygon overlays for visited states and countries.
    let visitedPolygons: [MKOverlay]

    /// Park annotations for visited parks only (used when showAllParks == false).
    let visitedParkAnnotations: [MKPointAnnotation]

    /// Park annotations for all parks — visited + unvisited (used when showAllParks == true).
    let allParkAnnotations: [MKPointAnnotation]

    /// Controls whether all parks or only visited parks are shown on the globe (D-05).
    let showAllParks: Bool

    /// Current theme accent color for visited park pin tints.
    /// Passed from the SwiftUI theme environment, converted to UIColor by the caller.
    let accentColor: UIColor

    // MARK: - UIViewRepresentable

    func makeUIView(context: Context) -> MKMapView {
        let mapView = MKMapView()

        // Configure globe appearance (modern API; the pre-iOS-16 mapType setter is deprecated)
        mapView.preferredConfiguration = MKHybridMapConfiguration(elevationStyle: .realistic)

        // Assign delegate BEFORE setting camera so delegate callbacks are live from the start
        mapView.delegate = context.coordinator

        // Set initial camera ONCE here — never in updateUIView (Pitfall 1)
        let camera = MKMapCamera(
            lookingAtCenter: CLLocationCoordinate2D(latitude: 39, longitude: -98),
            fromDistance: 15_000_000,
            pitch: 0,
            heading: 0
        )
        mapView.setCamera(camera, animated: false)

        // Accessibility label per UI-SPEC §2
        mapView.accessibilityLabel = "Adventure tracking map. Visited regions shown in teal."

        // All standard gestures remain enabled (D-02 — no restriction)
        // mapView.isScrollEnabled, isZoomEnabled, isRotateEnabled all default to true

        return mapView
    }

    func updateUIView(_ uiView: MKMapView, context: Context) {
        // IMPORTANT: Never call setCamera here — this preserves user's pan/zoom (Pitfall 1).
        // Every call to updateUIView (triggered by any @Observable change) would snap the
        // camera back to the US view, destroying the user's interaction state (T-03-19).

        // Swap overlays: remove all existing, add current visited polygons
        uiView.removeOverlays(uiView.overlays)
        uiView.addOverlays(visitedPolygons)

        // Swap annotations: remove all existing, add the correct set based on toggle (D-05)
        uiView.removeAnnotations(uiView.annotations)
        let pins: [MKPointAnnotation] = showAllParks ? allParkAnnotations : visitedParkAnnotations
        uiView.addAnnotations(pins)

        // Update accent color in coordinator so newly-added pin views use the current theme
        context.coordinator.accentColor = accentColor
    }

    func makeCoordinator() -> GlobeOverlayCoordinator {
        GlobeOverlayCoordinator(accentColor: accentColor)
    }
}
