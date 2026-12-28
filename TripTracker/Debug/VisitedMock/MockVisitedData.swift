#if DEBUG
import MapKit
import SwiftUI

/// Sample data for the visited-places mockups. Outlines are real National Park
/// Service boundaries; the visits are invented.
struct MockPark: Decodable, Identifiable {
    let code: String
    let name: String
    let rings: [[[Double]]]

    var id: String { code }
    var status: Status {
        if Self.been.contains(code) { return .been }
        return Self.saved.contains(code) ? .saved : .notYet
    }

    enum Status { case been, saved, notYet }

    static let been: Set<String> = [
        "ZION", "BRCA", "CARE", "ARCH", "GRCA", "YOSE", "JOTR", "OLYM",
        "MORA", "GLAC", "YELL", "GRTE", "ROMO", "ACAD", "GRSM", "BADL"
    ]
    static let saved: Set<String> = ["DEVA", "BIBE", "REDW", "EVER", "CRLA", "CANY", "GRSA"]
    static let beenStates: Set<String> = [
        "Utah", "Arizona", "California", "Washington", "Oregon", "Montana", "Wyoming",
        "Colorado", "Maine", "Tennessee", "South Dakota", "Nevada", "New York", "Texas"
    ]

    static let all: [MockPark] = {
        guard let url = Bundle.main.url(forResource: "mock-park-shapes", withExtension: "json"),
              let data = try? Data(contentsOf: url) else { return [] }
        return (try? JSONDecoder().decode([MockPark].self, from: data)) ?? []
    }()

    static func named(_ code: String) -> MockPark {
        all.first { $0.code == code } ?? MockPark(code: code, name: code, rings: [])
    }

    var coordinates: [[CLLocationCoordinate2D]] {
        rings.map { $0.map { CLLocationCoordinate2D(latitude: $0[1], longitude: $0[0]) } }
    }

    var center: CLLocationCoordinate2D {
        let points = rings.first ?? []
        let lats = points.map { $0[1] }, lons = points.map { $0[0] }
        return CLLocationCoordinate2D(
            latitude: ((lats.min() ?? 0) + (lats.max() ?? 0)) / 2,
            longitude: ((lons.min() ?? 0) + (lons.max() ?? 0)) / 2
        )
    }

    var outline: ParkOutline {
        let scale = cos(center.latitude * .pi / 180)
        return ParkOutline(rings: rings.map { $0.map { CGPoint(x: $0[0] * scale, y: -$0[1]) } })
    }
}

/// A park boundary fitted into any frame: the place's own emblem.
nonisolated struct ParkOutline: Shape {
    let rings: [[CGPoint]]

    func path(in rect: CGRect) -> Path {
        var source = Path()
        for ring in rings where ring.count > 2 {
            source.addLines(ring)
            source.closeSubpath()
        }
        let box = source.boundingRect
        guard box.width > 0, box.height > 0 else { return Path() }
        let scale = min(rect.width / box.width, rect.height / box.height)
        let transform = CGAffineTransform(translationX: rect.midX, y: rect.midY)
            .scaledBy(x: scale, y: scale)
            .translatedBy(x: -box.midX, y: -box.midY)
        return source.applying(transform)
    }
}

/// A stop on the sample trip. `photo` is the one cover print chosen for it.
struct MockStop: Identifiable {
    let code: String
    let days: String
    let photo: String
    let tilt: Double
    var id: String { code }
    var park: MockPark { .named(code) }

    static let southernUtah = [
        MockStop(code: "ZION", days: "Oct 2–4", photo: "mock-zion-angels", tilt: -4),
        MockStop(code: "BRCA", days: "Oct 5", photo: "mock-bryce", tilt: 3),
        MockStop(code: "CARE", days: "Oct 6", photo: "mock-capitolreef", tilt: -3),
        MockStop(code: "ARCH", days: "Oct 7–8", photo: "mock-arches", tilt: 4)
    ]
}

enum MockPhoto {
    static func image(_ name: String) -> UIImage {
        guard let url = Bundle.main.url(forResource: name, withExtension: "jpg"),
              let image = UIImage(contentsOfFile: url.path) else { return UIImage() }
        return image
    }
}

/// A photo that fills whatever frame it is given.
struct MockPhotoView: View {
    let name: String
    var alignment: Alignment = .center

    var body: some View {
        Rectangle()
            .fill(.clear)
            .overlay(alignment: alignment) {
                Image(uiImage: MockPhoto.image(name)).resizable().scaledToFill()
            }
            .clipped()
    }
}
#endif
