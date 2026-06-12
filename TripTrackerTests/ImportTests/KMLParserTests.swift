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

    @Test func maliciousSiblingEntryDoesNotAbortValidImport() throws {
        // CR-03: a path-traversal-named sibling entry must NOT abort the whole
        // archive. The unpacker writes nothing to disk, so the name is only a
        // label — the malicious .kml is skipped and the valid doc.kml is parsed.
        let evil = ZIPEntry(name: "../../etc/passwd.kml", content: "<kml/>".data(using: .utf8)!)
        let good = ZIPEntry(name: "doc.kml", content: sampleKML)
        let zipData = makeStoredZIP([evil, good])
        let parser = KMZParser()
        let placemarks = try parser.parse(kmzData: zipData)
        #expect(placemarks.contains { $0.name == "Antelope Canyon" })
    }

    @Test func parsesStreamedEntryWithDataDescriptor() throws {
        // CR-01: a streamed entry (general-purpose bit 3) stores compSize/uncompSize
        // as 0 in the local header and the real sizes only in the central directory
        // + a trailing data descriptor. Central-directory-driven extraction must
        // still recover the full payload (old local-header scan imported empty).
        let entry = ZIPEntry(name: "doc.kml", content: sampleKML, streamed: true)
        let zipData = makeStoredZIP([entry])
        let parser = KMZParser()
        let placemarks = try parser.parse(kmzData: zipData)
        #expect(placemarks.count == 1)
        #expect(placemarks[0].name == "Antelope Canyon")
    }
}

// MARK: - Bundle helper (needed to locate test fixtures via Bundle lookup)

/// Dummy class to use as a bundle anchor for Bundle(for:).
/// Swift Testing structs can't be used as AnyClass, so we need a class reference.
private final class KMLParserTestsClass {}

// MARK: - ZIP builder (stored method, complete archive with central directory)

/// A single stored (uncompressed) entry for `makeStoredZIP`.
/// `streamed == true` sets general-purpose bit 3 and zeroes the local-header
/// sizes (real sizes live only in the central directory + data descriptor),
/// reproducing the streamed-export shape that broke CR-01.
private struct ZIPEntry {
    let name: String
    let content: Data
    var streamed: Bool = false
}

/// Builds a complete stored-method ZIP (local headers + central directory + EOCD)
/// so the central-directory-driven `KMZUnpacker` can read it like a real archive.
private func makeStoredZIP(_ entries: [ZIPEntry]) -> Data {
    var out = Data()
    func u16(_ v: UInt16, _ d: inout Data) {
        d.append(UInt8(v & 0xFF)); d.append(UInt8((v >> 8) & 0xFF))
    }
    func u32(_ v: UInt32, _ d: inout Data) {
        d.append(UInt8(v & 0xFF)); d.append(UInt8((v >> 8) & 0xFF))
        d.append(UInt8((v >> 16) & 0xFF)); d.append(UInt8((v >> 24) & 0xFF))
    }

    struct Record { let name: Data; let size: UInt32; let offset: UInt32; let gpFlag: UInt16 }
    var records: [Record] = []

    for e in entries {
        let nameData = e.name.data(using: .utf8)!
        let size = UInt32(e.content.count)
        let offset = UInt32(out.count)
        let gpFlag: UInt16 = e.streamed ? 0x0008 : 0

        u32(0x04034b50, &out)                 // local file header signature
        u16(20, &out)                         // version needed
        u16(gpFlag, &out)                     // general purpose bit flag
        u16(0, &out)                          // method = stored
        u16(0, &out); u16(0, &out)            // mod time, date
        u32(0, &out)                          // crc (not validated by our reader)
        u32(e.streamed ? 0 : size, &out)      // comp size (0 if streamed)
        u32(e.streamed ? 0 : size, &out)      // uncomp size (0 if streamed)
        u16(UInt16(nameData.count), &out)     // name length
        u16(0, &out)                          // extra length
        out.append(nameData)
        out.append(e.content)
        if e.streamed {
            u32(0x08074b50, &out)             // data descriptor signature
            u32(0, &out)                      // crc
            u32(size, &out)                   // comp size
            u32(size, &out)                   // uncomp size
        }
        records.append(Record(name: nameData, size: size, offset: offset, gpFlag: gpFlag))
    }

    let cdStart = UInt32(out.count)
    for r in records {
        u32(0x02014b50, &out)                 // central directory signature
        u16(20, &out); u16(20, &out)          // version made by / needed
        u16(r.gpFlag, &out)                   // general purpose bit flag
        u16(0, &out)                          // method = stored
        u16(0, &out); u16(0, &out)            // mod time, date
        u32(0, &out)                          // crc
        u32(r.size, &out)                     // comp size (authoritative)
        u32(r.size, &out)                     // uncomp size (authoritative)
        u16(UInt16(r.name.count), &out)       // name length
        u16(0, &out); u16(0, &out)            // extra, comment length
        u16(0, &out); u16(0, &out)            // disk start, internal attrs
        u32(0, &out)                          // external attrs
        u32(r.offset, &out)                   // local header offset
        out.append(r.name)
    }
    let cdSize = UInt32(out.count) - cdStart

    u32(0x06054b50, &out)                     // EOCD signature
    u16(0, &out); u16(0, &out)                // disk numbers
    u16(UInt16(records.count), &out)          // entries this disk
    u16(UInt16(records.count), &out)          // total entries
    u32(cdSize, &out)                         // central directory size
    u32(cdStart, &out)                        // central directory offset
    u16(0, &out)                              // comment length
    return out
}
