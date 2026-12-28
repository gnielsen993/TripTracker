#if DEBUG
import MapKit
import SwiftUI

/// The scoreboard map: visited shapes glow, saved ones are outlined.
struct MockVisitedMap: UIViewRepresentable {
    enum Focus { case everything, trip }
    let focus: Focus

    func makeCoordinator() -> Coordinator { Coordinator() }

    func makeUIView(context: Context) -> MKMapView {
        let map = MKMapView()
        map.overrideUserInterfaceStyle = .dark
        let style = MKImageryMapConfiguration(elevationStyle: .realistic)
        map.preferredConfiguration = style
        map.delegate = context.coordinator
        map.showsCompass = false
        map.directionalLayoutMargins.bottom = focus == .trip ? 220 : 320
        addShade(to: map)
        addStates(to: map)
        addParks(to: map)
        if focus == .trip { addTrip(to: map) }
        map.camera = focus == .trip
            ? MKMapCamera(lookingAtCenter: .init(latitude: 37.55, longitude: -111.25),
                          fromDistance: 1_620_000, pitch: 20, heading: 0)
            : MKMapCamera(lookingAtCenter: .init(latitude: 35, longitude: -97),
                          fromDistance: 17_500_000, pitch: 0, heading: 0)
        return map
    }

    func updateUIView(_ uiView: MKMapView, context: Context) {}

    // MARK: Layers

    /// Darkens the satellite imagery so only the user's places carry light.
    private func addShade(to map: MKMapView) {
        for west in stride(from: -180.0, to: 180, by: 60) {
            let corners = [(85.0, west), (85, west + 60), (-85, west + 60), (-85, west)]
                .map { CLLocationCoordinate2D(latitude: $0.0, longitude: $0.1) }
            let shade = MKPolygon(coordinates: corners, count: corners.count)
            shade.title = focus == .trip ? "deepShade" : "shade"
            map.addOverlay(shade)
        }
    }

    private func addStates(to map: MKMapView) {
        guard let url = Bundle.main.url(forResource: "us-states-20m", withExtension: "geojson"),
              let data = try? Data(contentsOf: url),
              let features = try? MKGeoJSONDecoder().decode(data) as? [MKGeoJSONFeature] else { return }
        for feature in features {
            guard let raw = feature.properties,
                  let values = try? JSONSerialization.jsonObject(with: raw) as? [String: Any],
                  let name = (values["NAME"] ?? values["name"]) as? String,
                  MockPark.beenStates.contains(name) else { continue }
            for shape in feature.geometry {
                shape.title = "state"
                if let overlay = shape as? MKOverlay { map.addOverlay(overlay) }
            }
        }
    }

    private func addParks(to map: MKMapView) {
        for park in MockPark.all where park.status != .notYet {
            let onTrip = MockStop.southernUtah.contains { $0.code == park.code }
            let quiet = focus == .trip && !onTrip
            let layers = quiet ? ["quiet"] : park.status == .been
                ? (focus == .trip ? ["halo", "glow", "been"] : ["farGlow", "been"])
                : ["saved"]
            for layer in layers {
                let shape = MKMultiPolygon(park.coordinates.map { MKPolygon(coordinates: $0, count: $0.count) })
                shape.title = layer
                map.addOverlay(shape, level: .aboveLabels)
            }
        }
    }

    private func addTrip(to map: MKMapView) {
        let stops = MockStop.southernUtah
        let route = Self.curve(through: stops.map(\.park.center))
        for layer in ["routeGlow", "route"] {
            let line = MKPolyline(coordinates: route, count: route.count)
            line.title = layer
            map.addOverlay(line, level: .aboveLabels)
        }
        map.addAnnotations(stops.map(CoverAnnotation.init))
    }

    /// Smooth line through the stops, so a trip reads as one gesture.
    private static func curve(through points: [CLLocationCoordinate2D]) -> [CLLocationCoordinate2D] {
        guard points.count > 1 else { return points }
        var result: [CLLocationCoordinate2D] = []
        for index in 0..<(points.count - 1) {
            let p0 = points[max(index - 1, 0)], p1 = points[index]
            let p2 = points[index + 1], p3 = points[min(index + 2, points.count - 1)]
            for step in 0..<24 {
                let t = Double(step) / 24
                func blend(_ a: Double, _ b: Double, _ c: Double, _ d: Double) -> Double {
                    let linear = (c - a) * t
                    let square = (2 * a - 5 * b + 4 * c - d) * t * t
                    let cube = (3 * b - a - 3 * c + d) * t * t * t
                    return 0.5 * (2 * b + linear + square + cube)
                }
                result.append(.init(
                    latitude: blend(p0.latitude, p1.latitude, p2.latitude, p3.latitude),
                    longitude: blend(p0.longitude, p1.longitude, p2.longitude, p3.longitude)
                ))
            }
        }
        result.append(points[points.count - 1])
        return result
    }

    final class CoverAnnotation: NSObject, MKAnnotation {
        let stop: MockStop
        let coordinate: CLLocationCoordinate2D
        init(_ stop: MockStop) {
            self.stop = stop
            self.coordinate = stop.park.center
        }
    }

    final class Coordinator: NSObject, MKMapViewDelegate {
        func mapView(_ mapView: MKMapView, rendererFor overlay: MKOverlay) -> MKOverlayRenderer {
            let renderer: MKOverlayPathRenderer
            switch overlay {
            case let shape as MKPolygon: renderer = MKPolygonRenderer(polygon: shape)
            case let shape as MKMultiPolygon: renderer = MKMultiPolygonRenderer(multiPolygon: shape)
            case let line as MKPolyline: renderer = MKPolylineRenderer(polyline: line)
            default: return MKOverlayRenderer(overlay: overlay)
            }
            style(renderer, as: (overlay.title ?? nil) ?? "")
            return renderer
        }

        private func style(_ renderer: MKOverlayPathRenderer, as layer: String) {
            let ember = UIColor(KeepsakePalette.ember)
            renderer.lineJoin = .round
            renderer.lineCap = .round
            switch layer {
            case "shade":
                renderer.fillColor = UIColor(KeepsakePalette.night).withAlphaComponent(0.52)
            case "deepShade":
                renderer.fillColor = UIColor(KeepsakePalette.night).withAlphaComponent(0.66)
            case "state":
                renderer.fillColor = ember.withAlphaComponent(0.13)
                renderer.strokeColor = ember.withAlphaComponent(0.45)
                renderer.lineWidth = 0.7
            case "halo":
                renderer.strokeColor = ember.withAlphaComponent(0.16)
                renderer.lineWidth = 15
            case "farGlow":
                renderer.strokeColor = ember.withAlphaComponent(0.38)
                renderer.lineWidth = 3
            case "quiet":
                renderer.strokeColor = ember.withAlphaComponent(0.4)
                renderer.lineWidth = 1
            case "glow":
                renderer.strokeColor = ember.withAlphaComponent(0.32)
                renderer.lineWidth = 7
            case "been":
                renderer.fillColor = ember.withAlphaComponent(0.85)
                renderer.strokeColor = ember
                renderer.lineWidth = 1
            case "saved":
                renderer.strokeColor = UIColor(KeepsakePalette.saved)
                renderer.lineWidth = 1.4
            case "routeGlow":
                renderer.strokeColor = UIColor(KeepsakePalette.moon).withAlphaComponent(0.2)
                renderer.lineWidth = 8
            default:
                renderer.strokeColor = UIColor(KeepsakePalette.moon)
                renderer.lineWidth = 2
            }
        }

        func mapView(_ mapView: MKMapView, viewFor annotation: MKAnnotation) -> MKAnnotationView? {
            guard let cover = annotation as? CoverAnnotation else { return nil }
            let view = MKAnnotationView(annotation: cover, reuseIdentifier: nil)
            let renderer = ImageRenderer(content: MockCoverPrint(stop: cover.stop))
            renderer.scale = 3
            view.image = renderer.uiImage
            view.centerOffset = CGPoint(x: 0, y: -(view.image?.size.height ?? 0) / 2 + 6)
            view.collisionMode = .none
            view.displayPriority = .required
            view.accessibilityLabel = cover.stop.park.name
            return view
        }
    }
}

/// The one print that stands up at a stop when its trip is open.
struct MockCoverPrint: View {
    let stop: MockStop

    var body: some View {
        VStack(spacing: 0) {
            VStack(spacing: 3) {
                MockPhotoView(name: stop.photo).frame(width: 66, height: 74)
                Text(stop.park.name)
                    .font(.system(size: 9, weight: .semibold, design: .serif))
                    .foregroundStyle(KeepsakePalette.ink)
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
                    .frame(width: 66)
            }
            .padding(4)
            .background(KeepsakePalette.print)
            .shadow(color: KeepsakePalette.night.opacity(0.6), radius: 5, y: 4)
            .rotationEffect(.degrees(stop.tilt))
            Rectangle().fill(KeepsakePalette.moon).frame(width: 1.5, height: 16)
            Circle().fill(KeepsakePalette.moon).frame(width: 7, height: 7)
        }
        .padding(8)
    }
}
#endif
