//
//  TrackingMapView.swift
//  TripTracker
//
//  UIViewRepresentable wrapping MKMapView for the Tracking tab globe hero (TRACK-03).
//
//  Key contracts:
//    1. Camera is set ONCE in makeUIView — NEVER unconditionally in updateUIView (Pitfall 1:
//       resetting the camera on every redraw destroys the user's pan/zoom state).
//    2. Uses MKHybridMapConfiguration(elevationStyle: .realistic) — the modern API
//       (the pre-iOS-16 mapType setter is deprecated and must not be used).
//    3. updateUIView swaps overlays and swaps annotations based on showAllParks without
//       touching the camera — EXCEPT when frameToken increments, which signals an explicit
//       re-frame request (08-03: re-frame to visited content on Passport tab entry).
//    4. No SwiftUI declarative Map view — UIKit MKMapView is required for MKMapViewDelegate
//       polygon renderer callbacks (declarative Map does not expose delegate-level renderers).
//    5. Gestures: all standard MKMapView gestures remain enabled (D-02).
//
//  08-03 globe re-frame:
//    A `frameToken: Int` input acts as a "re-frame trigger". The coordinator stores the last
//    seen token; when updateUIView observes a new value, it calls setRegion(_:animated:) with
//    the `targetRegion`. This pattern fires only when the caller explicitly increments the
//    token (e.g. on .task appear or tab re-entry), not on every SwiftUI redraw. Respects
//    Reduce Motion: animated == false when the environment flag is set (the caller passes it).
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
//  TRACK-08: Only visited polygon overlays and park annotations are composited on this map.
//  No place-collection pins. Grep gate: acceptance criteria verify this invariant.
//

import SwiftUI
import MapKit

// MARK: - Continental US default region

/// Default bounding region used when the user has no visited content.
/// Centers on the geographic center of the contiguous USA with a span that
/// shows the full lower-48 states (~40° lat × 60° lon).
private let continentalUSRegion = MKCoordinateRegion(
    center: CLLocationCoordinate2D(latitude: 39, longitude: -98),
    span: MKCoordinateSpan(latitudeDelta: 40, longitudeDelta: 60)
)

// MARK: - TrackingMapView

/// `UIViewRepresentable` wrapping `MKMapView` that renders the adventure tracking globe.
///
/// Inputs from `TrackingViewModel`:
/// - `visitedPolygons`: `MKPolygon` overlays decoded from bundled GeoJSON for visited states/countries
/// - `visitedParkAnnotations`: annotations for parks the user has marked visited
/// - `allParkAnnotations`: annotations for all cached national parks
/// - `showAllParks`: when `true`, all parks shown; when `false`, only visited parks
/// - `accentColor`: current theme accent converted to `UIColor` for visited pin tinting
/// - `targetRegion`: region to frame when `frameToken` increments (08-03 re-frame)
/// - `frameToken`: increment to trigger a `setRegion` call in `updateUIView` (08-03)
/// - `animateReframe`: whether the `setRegion` call should animate (false when Reduce Motion is on)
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

    /// The region to frame when `frameToken` changes.
    /// Set to a bounding region encompassing visited content, or the continental US default
    /// when no visited content exists. A `nil` value skips the setRegion call.
    var targetRegion: MKCoordinateRegion? = nil

    /// Increment to trigger a `setRegion` re-frame in `updateUIView` (08-03 re-frame).
    /// The coordinator stores the last seen token; only a new value fires `setRegion`.
    var frameToken: Int = 0

    /// When `true`, the `setRegion` animation is suppressed (Reduce Motion support).
    var animateReframe: Bool = true

    // MARK: - UIViewRepresentable

    func makeUIView(context: Context) -> MKMapView {
        let mapView = MKMapView()

        // Configure globe appearance (modern API; the pre-iOS-16 mapType setter is deprecated)
        mapView.preferredConfiguration = MKHybridMapConfiguration(elevationStyle: .realistic)

        // Assign delegate BEFORE setting camera so delegate callbacks are live from the start
        mapView.delegate = context.coordinator

        // CR-02: the two-argument dequeueReusableAnnotationView(withIdentifier:for:) used in
        // GlobeOverlayCoordinator REQUIRES a prior register(_:forAnnotationViewWithReuseIdentifier:)
        // call — dequeuing an unregistered identifier raises an NSException the first time a
        // park pin is rendered.
        mapView.register(
            MKMarkerAnnotationView.self,
            forAnnotationViewWithReuseIdentifier: "park"
        )

        // Set initial camera ONCE here — never unconditionally in updateUIView (Pitfall 1)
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
        // IMPORTANT: Camera is only updated when frameToken changes — never on every redraw
        // (Pitfall 1: unconditional setRegion destroys the user's pan/zoom state on each
        // SwiftUI redraw, e.g. T-03-19). The coordinator stores the last-seen token so only
        // a new value from the caller fires setRegion (08-03 re-frame on tab entry).
        if let region = targetRegion, context.coordinator.lastFrameToken != frameToken {
            context.coordinator.lastFrameToken = frameToken
            uiView.setRegion(region, animated: animateReframe)
        }

        // WR-12: swap overlays/annotations ONLY when the input identity actually changed.
        // updateUIView runs on every SwiftUI render (sheet drag, Parks/Trails tab switch,
        // toggle flips, theme changes); an unconditional remove/re-add dismissed any open
        // pin callout and reset selection the instant unrelated state changed.

        // Swap overlays when the visited polygon set changed
        let overlayIDs = visitedPolygons.map { ObjectIdentifier($0) }
        if overlayIDs != context.coordinator.lastAppliedOverlayIDs {
            context.coordinator.lastAppliedOverlayIDs = overlayIDs
            uiView.removeOverlays(uiView.overlays)
            uiView.addOverlays(visitedPolygons)
        }

        // Swap annotations when the pin set changed (covers the showAllParks toggle — D-05)
        let pins: [MKPointAnnotation] = showAllParks ? allParkAnnotations : visitedParkAnnotations
        let pinIDs = pins.map { ObjectIdentifier($0) }
        if pinIDs != context.coordinator.lastAppliedAnnotationIDs {
            context.coordinator.lastAppliedAnnotationIDs = pinIDs
            uiView.removeAnnotations(uiView.annotations)
            uiView.addAnnotations(pins)
        }

        // Theme change: update the coordinator's accent color and re-tint existing pin
        // views in place — re-adding them (the old refresh path) would kill callouts.
        if context.coordinator.accentColor != accentColor {
            context.coordinator.accentColor = accentColor
            context.coordinator.refreshPinTints(on: uiView)
        }
    }

    func makeCoordinator() -> GlobeOverlayCoordinator {
        GlobeOverlayCoordinator(accentColor: accentColor)
    }
}
