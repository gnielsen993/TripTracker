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

    @Test func capsNameAtTwoHundredChars() throws {
        let longName = String(repeating: "A", count: 300)
        let kml = """
        <?xml version="1.0" encoding="UTF-8"?>
        <kml xmlns="http://www.opengis.net/kml/2.2">
          <Document>
            <Placemark>
              <name>\(longName)</name>
              <Point><coordinates>-111.3743,36.8619,0</coordinates></Point>
            </Placemark>
          </Document>
        </kml>
        """.data(using: .utf8)!
        let parser = KMZParser()
        let placemarks = try parser.parse(kmlData: kml)
        #expect(placemarks.count == 1)
        #expect(placemarks[0].name.count == 200)
    }

    @Test func rejectsOutOfRangeCoordinates() throws {
        // lat 95 is outside [-90, 90] — placemark should have nil coordinates.
        let kml = """
        <?xml version="1.0" encoding="UTF-8"?>
        <kml xmlns="http://www.opengis.net/kml/2.2">
          <Document>
            <Placemark>
              <name>Bad Point</name>
              <Point><coordinates>200,95,0</coordinates></Point>
            </Placemark>
          </Document>
        </kml>
        """.data(using: .utf8)!
        let parser = KMZParser()
        let placemarks = try parser.parse(kmlData: kml)
        #expect(placemarks.count == 1)
        #expect(placemarks[0].latitude == nil)
        #expect(placemarks[0].longitude == nil)
    }

    @Test func parsesFixtureKMLFile() throws {
        guard let url = Bundle(for: KMLParserTestsClass.self)
                            .url(forResource: "sample", withExtension: "kml",
                                 subdirectory: "Fixtures") else {
            // Try without subdirectory (flat bundle layout used in test target).
            guard let url2 = Bundle(for: KMLParserTestsClass.self)
                                .url(forResource: "sample", withExtension: "kml") else {
                Issue.record("sample.kml fixture not found in test bundle")
                return
            }
            let data = try Data(contentsOf: url2)
            let parser = KMZParser()
            let placemarks = try parser.parse(kmlData: data)
            #expect(placemarks.count >= 2)
            #expect(placemarks.allSatisfy { $0.latitude != nil && $0.longitude != nil })
            return
        }
        let data = try Data(contentsOf: url)
        let parser = KMZParser()
        let placemarks = try parser.parse(kmlData: data)
        #expect(placemarks.count >= 2)
        #expect(placemarks.allSatisfy { $0.latitude != nil && $0.longitude != nil })
    }

    @Test func parsesFixtureKMZFile() throws {
        // Locate the fixture: try bundle lookup, then all bundles, then sibling-file approach.
        let url: URL?
        if let bundleURL = Bundle(for: KMLParserTestsClass.self)
                                .url(forResource: "sample", withExtension: "kmz") {
            url = bundleURL
        } else if let bundleURL = Bundle.allBundles
                                       .compactMap({ $0.url(forResource: "sample", withExtension: "kmz") })
                                       .first {
            url = bundleURL
        } else if let kmlURL = Bundle(for: KMLParserTestsClass.self)
                                    .url(forResource: "sample", withExtension: "kml") {
            // same directory as sample.kml — look for sample.kmz there
            url = kmlURL.deletingLastPathComponent().appendingPathComponent("sample.kmz")
        } else {
            url = nil
        }
        guard let resolvedURL = url, FileManager.default.fileExists(atPath: resolvedURL.path) else {
            Issue.record("sample.kmz fixture not found in test bundle or sibling path")
            return
        }
        let data = try Data(contentsOf: resolvedURL)
        let parser = KMZParser()
        let placemarks = try parser.parse(kmzData: data)
        #expect(placemarks.count >= 1)
        // At least one placemark must have valid coordinates.
        #expect(placemarks.contains { $0.latitude != nil && $0.longitude != nil })
    }

    @Test func kmzUnpackerRejectsPathTraversal() throws {
        // Build a minimal ZIP with a path-traversal filename "../../etc/passwd".
        let maliciousFilename = "../../etc/passwd"
        let kmlPayload = "<kml/>".data(using: .utf8)!
        let zipData = makeFakeStoredZIP(filename: maliciousFilename, content: kmlPayload)
        let parser = KMZParser()
        #expect(throws: KMZError.invalidEntry) {
            try parser.parse(kmzData: zipData)
        }
    }
}

// MARK: - Bundle helper (needed to locate test fixtures via Bundle lookup)

/// Dummy class to use as a bundle anchor for Bundle(for:).
/// Swift Testing structs can't be used as AnyClass, so we need a class reference.
private final class KMLParserTestsClass {}

// MARK: - Fake ZIP builder (for path-traversal test)

/// Builds a minimal stored-method (method=0) ZIP local file header.
private func makeFakeStoredZIP(filename: String, content: Data) -> Data {
    var zip = Data()
    let filenameData = filename.data(using: .utf8)!
    let compressedSize = UInt32(content.count)
    let uncompressedSize = compressedSize

    // Local file header
    func appendUInt32LE(_ v: UInt32, to data: inout Data) {
        data.append(UInt8(v & 0xFF))
        data.append(UInt8((v >> 8) & 0xFF))
        data.append(UInt8((v >> 16) & 0xFF))
        data.append(UInt8((v >> 24) & 0xFF))
    }
    func appendUInt16LE(_ v: UInt16, to data: inout Data) {
        data.append(UInt8(v & 0xFF))
        data.append(UInt8((v >> 8) & 0xFF))
    }

    appendUInt32LE(0x04034b50, to: &zip)    // signature
    appendUInt16LE(20, to: &zip)            // version needed
    appendUInt16LE(0, to: &zip)             // general purpose bit flag
    appendUInt16LE(0, to: &zip)             // compression method = stored
    appendUInt16LE(0, to: &zip)             // last mod time
    appendUInt16LE(0, to: &zip)             // last mod date
    appendUInt32LE(0, to: &zip)             // CRC-32 (not validated by our reader)
    appendUInt32LE(compressedSize, to: &zip)
    appendUInt32LE(uncompressedSize, to: &zip)
    appendUInt16LE(UInt16(filenameData.count), to: &zip)
    appendUInt16LE(0, to: &zip)             // extra field length
    zip.append(filenameData)
    zip.append(content)
    return zip
}
