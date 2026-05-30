// TDD RED — references symbols shipped by Plan 02/03; fails until then.
// KMZParser does not exist yet. Plan 03 ships
// TripTracker/Services/KMZParser.swift to make these pass.
import Foundation
import Testing
import SwiftData
@testable import TripTracker

@MainActor
struct KMLParserTests {

    private let sampleKML = """
    <?xml version="1.0" encoding="UTF-8"?>
    <kml xmlns="http://www.opengis.net/kml/2.2">
      <Document>
        <Placemark>
          <name>Antelope Canyon</name>
          <styleUrl>#icon-1502</styleUrl>
          <Point><coordinates>-111.3743,36.8619,0</coordinates></Point>
        </Placemark>
      </Document>
    </kml>
    """.data(using: .utf8)!

    @Test func parsesPlacemarkName() throws {
        let parser = KMZParser()
        let placemarks = try parser.parse(kmlData: sampleKML)
        #expect(placemarks.count == 1)
        #expect(placemarks[0].name == "Antelope Canyon")
    }

    @Test func parsesCoordinatesInLonLatOrder() throws {
        let parser = KMZParser()
        let placemarks = try parser.parse(kmlData: sampleKML)
        // KML is lon,lat — verify lat/lon are not swapped (Pitfall 8)
        #expect(placemarks[0].latitude == 36.8619)
        #expect(placemarks[0].longitude == -111.3743)
    }
}
