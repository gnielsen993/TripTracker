//
//  GlobeOverlayCoordinator.swift
//  TripTracker
//
//  MKMapViewDelegate implementation for the Tracking globe:
//    - `rendererFor overlay`: renders visited state/country polygons in fixed teal #00C48C
//      (D-03 — hardcoded, NOT theme-linked). Handles BOTH MKPolygon AND MKMultiPolygon
//      (Pitfall 2: multi-part countries like USA/France use MKMultiPolygon in Natural Earth GeoJSON).
//    - `viewFor annotation`: returns MKMarkerAnnotationView with leaf.fill glyph for national
//      park pins (D-04 — MKMarkerAnnotationView, NOT SwiftUI Marker which only works inside
//      SwiftUI Map content builders).
//
//  Visited park pins: markerTintColor = accentColor (from SwiftUI theme, passed in from TrackingMapView).
//  Unvisited park pins: markerTintColor = .gray (D-05 visual distinction).
//
//  `@unchecked Sendable` matches MapKit's own delegate/coordinator pattern — the coordinator
//  is created on the main actor and accessed only from MKMapView callbacks (which are always
//  on the main thread per MapKit contract).
//
//  Teal fill values (fixed, D-03):
//    fill:   UIColor(red: 0, green: 196/255, blue: 140/255, alpha: 0.5)
//    stroke: UIColor(red: 0, green: 196/255, blue: 140/255, alpha: 0.8)
//    line width: 1.5
//
//  These values must NOT be read from a ThemePreset — the adventure green visual identity
//  is constant across all presets (T-03-18 mitigated).
//

import MapKit
import UIKit

// MARK: - GlobeOverlayCoordinator

/// `MKMapViewDelegate` for the tracking globe.
///
/// Renders polygon overlays in fixed teal and draws park markers tinted by visited state.
/// Created in `TrackingMapView.makeCoordinator()` and assigned as `mapView.delegate`.
final class GlobeOverlayCoordinator: NSObject, MKMapViewDelegate, @unchecked Sendable {

    // MARK: - Colors

    /// Accent color from the active SwiftUI theme. Applied to visited park pin tints.
    /// Updated in `TrackingMapView.updateUIView` when the theme changes.
    var accentColor: UIColor

    /// Gray tint for unvisited park pins (D-05).
    private let unvisitedColor: UIColor = .gray

    // MARK: - Re-frame tracking (08-03)

    /// Stores the last `frameToken` value seen in `updateUIView`.
    ///
    /// When `TrackingMapView.updateUIView` observes a new `frameToken` different from this
    /// stored value, it fires `setRegion(_:animated:)` then updates this property.
    /// Using the coordinator (stable across redraws) avoids the @State overhead of a
    /// SwiftUI-managed previous-token state.
    var lastFrameToken: Int = -1

    // MARK: - Applied-input identity cache (WR-12)

    /// Object identities of the polygon overlays last applied to the map view.
    /// `updateUIView` only swaps overlays when the incoming set differs — an
    /// unconditional remove/re-add on every SwiftUI render (sheet drag, tab
    /// switch, theme change) dismissed open pin callouts and reset selection.
    var lastAppliedOverlayIDs: [ObjectIdentifier] = []

    /// Object identities of the annotations last applied to the map view (WR-12).
    var lastAppliedAnnotationIDs: [ObjectIdentifier] = []

    /// Re-tints existing park pin views in place after a theme change (WR-12) —
    /// avoids removing/re-adding annotations, which would dismiss open callouts.
    func refreshPinTints(on mapView: MKMapView) {
        for annotation in mapView.annotations {
            guard let park = annotation as? ParkAnnotation,
                  let view = mapView.view(for: park) as? MKMarkerAnnotationView else { continue }
            view.markerTintColor = park.isVisited ? accentColor : unvisitedColor
        }
    }

    // MARK: - Init

    /// - Parameter accentColor: The current theme accent color for visited park pins.
    init(accentColor: UIColor) {
        self.accentColor = accentColor
    }

    // MARK: - MKMapViewDelegate — Overlay Renderer

    /// Returns the appropriate renderer for polygon overlays.
    ///
    /// Handles BOTH `MKPolygon` and `MKMultiPolygon` (Pitfall 2 — multi-part country
    /// boundaries use `MKMultiPolygon` in Natural Earth GeoJSON; failing to handle them
    /// results in invisible fills for USA, France, Japan, and many island nations).
    ///
    /// Fill color: `#00C48C` at 50% alpha — fixed per D-03.
    /// Stroke color: `#00C48C` at 80% alpha — fixed per D-03.
    /// Line width: 1.5 pt.
    ///
    /// Teal is hardcoded, never read from the theme (T-03-18 mitigation).
    func mapView(_ mapView: MKMapView, rendererFor overlay: MKOverlay) -> MKOverlayRenderer {
        // Fixed teal color components (D-03). Do NOT replace with theme token.
        // T-03-18: grep gate checks for "196/255" to confirm hardcoded value is present.
        let fillTeal = UIColor(red: 0, green: 196/255, blue: 140/255, alpha: 0.5)
        let strokeTeal = UIColor(red: 0, green: 196/255, blue: 140/255, alpha: 0.8)

        if let polygon = overlay as? MKPolygon {
            let renderer = MKPolygonRenderer(polygon: polygon)
            renderer.fillColor = fillTeal
            renderer.strokeColor = strokeTeal
            renderer.lineWidth = 1.5
            return renderer
        }

        if let multiPolygon = overlay as? MKMultiPolygon {
            // Pitfall 2: MKMultiPolygon renderer — required for multi-part country boundaries
            let renderer = MKMultiPolygonRenderer(multiPolygon: multiPolygon)
            renderer.fillColor = fillTeal
            renderer.strokeColor = strokeTeal
            renderer.lineWidth = 1.5
            return renderer
        }

        return MKOverlayRenderer()
    }

    // MARK: - MKMapViewDelegate — Annotation View

    /// Returns an `MKMarkerAnnotationView` for national park pins.
    ///
    /// Uses `MKMarkerAnnotationView` (UIKit) — NOT SwiftUI Marker which is only valid
    /// inside a SwiftUI Map content builder (D-04).
    ///
    /// Glyph: `leaf.fill` SF Symbol.
    /// Tint:
    ///   - Visited park (`ParkAnnotation.isVisited == true`): `accentColor` from theme
    ///   - Unvisited park (`isVisited == false`): `.gray` (D-05)
    ///
    /// Callout enabled so users can tap a pin to read the park name.
    func mapView(_ mapView: MKMapView, viewFor annotation: MKAnnotation) -> MKAnnotationView? {
        // Only handle ParkAnnotation — let user location and other annotations use default views
        guard let parkAnnotation = annotation as? ParkAnnotation else { return nil }

        let view = mapView.dequeueReusableAnnotationView(
            withIdentifier: "park",
            for: parkAnnotation
        ) as? MKMarkerAnnotationView ?? MKMarkerAnnotationView(
            annotation: parkAnnotation,
            reuseIdentifier: "park"
        )

        view.annotation = parkAnnotation
        view.glyphImage = UIImage(systemName: "leaf.fill")
        view.markerTintColor = parkAnnotation.isVisited ? accentColor : unvisitedColor
        view.canShowCallout = true

        return view
    }
}
