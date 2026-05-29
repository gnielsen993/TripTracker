# Phase 4: Import & Capture - Research

**Researched:** 2026-05-29
**Domain:** iOS Share Extension, LPMetadataProvider, NLTagger, MKLocalSearch, KMZ/KML parsing, Swift 6 strict concurrency, SwiftData background inserts
**Confidence:** HIGH (all primary APIs verified via official docs and authoritative sources)

---

<user_constraints>
## User Constraints (from CONTEXT.md)

### Locked Decisions
- **D-01:** Import confirmation sheet launches immediately as a sheet when TripTracker returns to the foreground — no inbox, no badge, no delay.
- **D-02:** Multiple URLs queued in FIFO order in the App Group container; next URL auto-presents after user confirms/discards the first.
- **D-03:** Import confirmation sheet opens immediately on foreground with inline loading indicator (shimmer/spinner) while extraction runs; result fills in asynchronously.
- **D-04:** If extraction completely fails (unreachable URL, NLTagger returns nothing, MKLocalSearch fails), sheet falls through to manual entry with source URL pre-filled.
- **D-05:** User can rename + re-search corrections — edit extracted name and trigger a new MKLocalSearch. Reuses PlaceSearchView.
- **D-06:** New `ImportConfirmView` in `Features/Capture/` — NOT an extension of `AddPlaceConfirmView`. Save logic (`AddPlaceViewModel`) is shared.
- **D-07:** `ImportConfirmView` pre-fills: place name, place type (best-effort), `sourceURL`. Priority defaults to medium.
- **D-08:** Bulk KMZ/KML review: list with checkboxes, select-all/deselect-all, "Import Selected" button. Practical for 50–1,000 places.
- **D-09:** Duplicate places flagged inline in the bulk review list with "Possible duplicate" badge — still checked by default; user can deselect.
- **D-10:** Best-effort KML category mapping to `PlaceType`; unknown categories default to `.activity`.
- **D-11:** Three confidence tiers: High = NLTagger entity + MKLocalSearch geocoded; Medium = keyword/location match but uncertain; Low = MKLocalSearch only, no NLTagger entity.
- **D-12:** Confidence badge: small pill below extracted place name field. Colors: High = green, Medium = amber, Low = red/orange.
- **D-13:** Low confidence shows the name field in editable-by-default state with hint text. High/medium show tappable label that expands to editable field.

### Claude's Discretion
_(No discretion areas declared in CONTEXT.md — all decisions are locked.)_

### Deferred Ideas (OUT OF SCOPE)
- **IMPORT-V2-01:** AI-assisted extraction fallback (Claude Haiku, server-side) for low-confidence URLs — NOT in Phase 4.
- **IMPORT-V2-02:** Batch TikTok saved video import — requires backend.
- **IMPORT-V2-03:** Instagram saved posts import.
- **Peek card "Quick Import" action** — future Phase 4 enhancement, not MVP scope.
</user_constraints>

---

<phase_requirements>
## Phase Requirements

| ID | Description | Research Support |
|----|-------------|------------------|
| IMPORT-01 | User can share a TikTok, Instagram, or website URL to TripTracker via the iOS share sheet | Share Extension target setup; NSExtensionActivationSupportsWebURLWithMaxCount; UTType.url NSItemProvider loading |
| IMPORT-02 | App extracts a likely place name and coordinates from the shared URL via LPMetadataProvider → NLTagger → MKLocalSearch pipeline | LPMetadataProvider (MainActor, async); NLTagger .nameType + .placeName; MKLocalSearch reuse from AddPlaceViewModel |
| IMPORT-03 | App displays confidence level for each extracted location (high / medium / low) | ImportConfidence enum replaces Double in ImportedPlaceCandidate; confidence badge in ImportConfirmView |
| IMPORT-04 | User confirms or corrects extracted place before saving — app never silently saves a wrong location | ImportConfirmView mandatory confirmation; re-search via PlaceSearchView (D-05, D-06) |
| IMPORT-05 | Share Extension is a thin trigger only — writes URL to App Group shared container; all heavy processing in main app | ShareViewController writes to UserDefaults(suiteName:); completeRequest immediately; scenePhase.active detection in RootView |
| IMPORT-06 | User can import saved places from a Google Maps KMZ or KML file export | KMZ = ZIP containing doc.kml; manual ZIP unpacking (no third-party lib); XMLParser for KML; KMZImportReviewView |
| IMPORT-07 | App detects potential duplicates during import and surfaces them before saving | checkForDuplicate(coordinate:in:thresholdMeters:) reused from AddPlaceViewModel; inline badge in bulk review |
</phase_requirements>

---

## Summary

Phase 4 introduces two capture entry points both requiring careful Swift 6 concurrency handling. The Share Extension target is a thin UIViewController that loads a URL from its NSItemProvider context, appends it to a JSON-encoded `[String]` array in `UserDefaults(suiteName: "group.lauterstar.TripTracker")` under key `"pendingImportURLs"`, and calls `completeRequest()` immediately. The main app detects pending URLs via `scenePhase == .active` observation in `RootView` and fires an `ImportConfirmView` sheet immediately (D-01, D-03).

The URL extraction pipeline (`LPMetadataProvider` → `NLTagger` → `MKLocalSearch`) runs entirely on the main app. `LPMetadataProvider.startFetchingMetadata(for:)` has a `@MainActor` requirement (it internally spins up a `WKWebView`), returns async-compatible `LPLinkMetadata`, and is called with `try await`. `NLTagger` is a value-like Obj-C class used synchronously; it should be instantiated and called within a single actor context to avoid data race concerns under Swift 6. `MKLocalSearch` reuses the existing `AddPlaceViewModel.search()` path, which already handles `MKMapItem` non-Sendable consumption correctly. KMZ import is handled by a pure-Swift XMLParser delegate that manually reads the ZIP local-file-header binary structure (no third-party library), then parses `doc.kml`.

The primary engineering risks are: (1) LPMetadataProvider's empirically unknown behavior on TikTok/Instagram URLs — the confidence pipeline must degrade gracefully to `ImportConfidence.low` whenever the title is sparse or geographic; (2) the KMZ ZIP unpacking requires reading the binary ZIP format without a library, which has known edge cases with ZIP64 and unicode filenames; (3) strict Swift 6 concurrency means `LPMetadataProvider` must only be called from `@MainActor` context, and the `NLTagger` instance should never cross actor boundaries.

**Primary recommendation:** Implement the `URLExtractionService` (conforming to `ImportService`) as `@MainActor`-isolated, running the full pipeline synchronously after the LPMetadataProvider async fetch completes. This eliminates all actor-crossing concerns and matches the existing `AddPlaceViewModel` isolation model. For KMZ, a dedicated `KMZParser` struct (pure value type) handles binary unpacking and XML parsing synchronously on a background `Task`.

---

## Architectural Responsibility Map

| Capability | Primary Tier | Secondary Tier | Rationale |
|------------|-------------|----------------|-----------|
| Share Extension URL capture | iOS App Extension (thin trigger) | — | Extension process must be minimal; entitlement sandbox prevents SwiftData access |
| Pending URL queue storage | App Group UserDefaults | — | Shared container is the only IPC mechanism between extension and main app process |
| URL metadata fetch (LPMetadataProvider) | Main App / @MainActor | — | LPMetadataProvider requires WKWebView; must run on main thread |
| Place name extraction (NLTagger) | Main App / @MainActor | — | Called synchronously after metadata fetch; keep in same actor to avoid crossing |
| Geocoding (MKLocalSearch) | Main App / @MainActor | — | MKMapItem is non-Sendable; must be consumed on @MainActor |
| Import confirmation UI | Main App / Features/Capture | — | User-facing sheet; shares AddPlaceViewModel save path |
| KMZ/KML file parsing | Main App (background Task) | — | CPU-bound XML parsing; offload to Task { } on background thread via KMZParser struct |
| Bulk place review UI | Main App / Features/Capture | — | KMZImportReviewView presents parsed candidates; checkboxes drive confirmation |
| SwiftData save after confirmation | Main App / @MainActor | — | AddPlaceViewModel.save() is @MainActor; reused directly; no @ModelActor needed for single-place saves |
| Bulk SwiftData save (KMZ) | @ModelActor (ImportBatchActor) | — | Large batch inserts should be off main thread; explicit try context.save() required |
| Duplicate detection | nonisolated pure function | — | checkForDuplicate is already nonisolated; reused from AddPlaceViewModel without change |

---

## Standard Stack

### Core (all system-provided, no new dependencies)

| Library | Version | Purpose | Why Standard |
|---------|---------|---------|--------------|
| LinkPresentation (`LPMetadataProvider`) | iOS 13+ | Fetch page title, thumbnail, icon from shared URL | Apple-native; returns Open Graph / HTML meta tags; zero network credential issues |
| NaturalLanguage (`NLTagger`) | iOS 12+ | On-device named-entity recognition; extract place names from metadata title/description | No network call; no data egress; `.nameType` + `.placeName` tag covers travel content |
| MapKit (`MKLocalSearch`) | iOS 6.1+ | Geocode extracted place name string → coordinates | Already wired in `AddPlaceViewModel.search()`; reuse identical path |
| Foundation (`XMLParser`) | iOS 2+ | SAX-based KML parsing; stateful delegate covers Placemark, Point, coordinates, name, styleUrl | Zero dependency; proven pattern in Apple's own KMLViewer sample |
| Foundation (`UserDefaults(suiteName:)`) | iOS 3.2+ | App Group shared container for URL queue between Share Extension and main app | Only viable IPC channel between extension process and containing app |
| UniformTypeIdentifiers (`UTType`) | iOS 14+ | Type-safe type identifier for URL and KMZ/KML recognition in NSItemProvider | Replaces deprecated `kUTTypeURL` string constants |
| SwiftUI `scenePhase` | iOS 14+ | Detect `.active` transition in `RootView` to drain pending URL queue | Idiomatic SwiftUI lifecycle; no AppDelegate needed |

### No New Third-Party Packages

The phase constraint ("no new third-party dependencies") is met by the stack above. The only gap is ZIP decompression for KMZ: iOS has no native ZIP API (`libcompression` handles byte streams, not ZIP archives). The recommended approach is a ~150-line pure-Swift `KMZUnpacker` that reads ZIP local-file-header binary structure directly (confirmed feasible by Apple DTS engineers — see pitfall KMZ-P1). This is adequate for the straightforward single-file-entry KMZ files Google Maps exports.

### Schema Change: PlaceSourceKind.kmzImport

The existing `PlaceEnums.swift` `PlaceSourceKind` enum needs a new case `kmzImport` (additive, follows raw-string pattern). This triggers a SchemaV3 bump with a plan-less migration. All existing fields on `SavedPlace` remain unchanged — only the enum gains a new raw value.

**Version verification:**
```bash
# All APIs are system-provided (iOS SDK) — no npm/pip registry checks needed.
# Schema change only: no new packages to verify.
```

---

## Package Legitimacy Audit

> Phase 4 installs **zero new external packages**. All libraries used are system-provided Apple frameworks (Foundation, LinkPresentation, NaturalLanguage, MapKit, UniformTypeIdentifiers, SwiftUI) or existing project dependencies.

| Package | Registry | Age | Downloads | Source Repo | slopcheck | Disposition |
|---------|----------|-----|-----------|-------------|-----------|-------------|
| *(none)* | — | — | — | — | — | — |

**Packages removed due to slopcheck [SLOP] verdict:** none
**Packages flagged as suspicious [SUS]:** none

---

## Architecture Patterns

### System Architecture Diagram

```
[iOS Share Sheet]
    │  User taps TripTracker in share sheet
    ▼
[ShareViewController (App Extension target)]
    │  loadItem(forTypeIdentifier: UTType.url.identifier)
    │  Appends url.absoluteString to JSON array
    │  UserDefaults(suiteName: "group.lauterstar.TripTracker")
    │    key: "pendingImportURLs"  value: [String] (JSON)
    │  completeRequest() ← exits immediately
    ▼
[App Group Container (shared UserDefaults)]
    │
    ▼ (user returns to TripTracker)
[RootView — scenePhase == .active]
    │  Read + drain pendingImportURLs[0]
    │  importPendingURL = URL(string: first)
    │  .sheet(item: $importPendingURL) → ImportConfirmView
    ▼
[ImportConfirmView — immediate presentation with loading state]
    │  .task { candidate = await pipeline.extract(url) }
    ▼
[URLExtractionService (@MainActor)]
    │
    ├─① LPMetadataProvider.startFetchingMetadata(for: url)
    │       returns LPLinkMetadata { title, imageProvider, ... }
    │
    ├─② NLTagger(tagSchemes: [.nameType])
    │       tagger.string = metadata.title (+ description if available)
    │       enumerateTags(...) filtering .placeName
    │       → [placeName: String] (may be empty → fallback to title)
    │
    ├─③ MKLocalSearch(request: ...) [reuses AddPlaceViewModel.search()]
    │       naturalLanguageQuery = bestPlaceName
    │       → [PlaceLookupResult]  (may be empty → ImportConfidence.low)
    │
    └─④ classify confidence tier (D-11)
           High:   NLTagger hit + geocoded to specific result
           Medium: title keyword match OR NLTagger uncertain
           Low:    geocoded but NLTagger returned nothing
           Fail:   all three failed → D-04 manual entry fallback
    │
    ▼
[ImportConfirmView — result fills in]
    │  User confirms / corrects name / re-searches
    │  AddPlaceViewModel.save(sourceURL: url, sourceKind: .url)
    ▼
[SavedPlace in SwiftData + CloudKit sync]

─────────────────────────────────────────────────────────────

[KMZ/KML Import path — parallel to URL path]

[Files app or Share Sheet delivers .kmz / .kml file]
    │
    ▼
[KMZImportCoordinator (handles both UTType.kml, UTType.kmz)]
    │
    ├─ If .kmz: KMZUnpacker.unpack(url) → Data (doc.kml bytes)
    │           Pure-Swift ZIP local-file-header reader (~150 lines)
    │
    └─ If .kml: Data(contentsOf: url) directly
    │
    ▼
[KMLParser: XMLParserDelegate]
    │  SAX parse → [KMLPlacemark]
    │  Extracts: name, description, lon/lat/alt from <Point><coordinates>
    │  Extracts: styleUrl or ExtendedData for category signal
    │  Maps styleUrl/category → PlaceType (D-10)
    ▼
[KMZImportReviewView]
    │  List with checkboxes (D-08)
    │  checkForDuplicate() inline badge (D-09)
    │  "Import Selected" → ImportBatchActor.save([KMLPlacemark])
    ▼
[@ModelActor ImportBatchActor]
    │  for placemark in selected: context.insert(SavedPlace(...))
    │  try context.save()  ← REQUIRED: background contexts don't autosave
    ▼
[SavedPlace records in SwiftData]
```

### Recommended Project Structure Changes

```
TripTracker/
  App/
    RootView.swift              ← ADD: scenePhase .active handler + import sheet trigger
    TripTrackerApp.swift        ← ADD: App Group entitlement (com.apple.security.application-groups)
  Services/
    ImportService.swift         ← REFACTOR: ImportConfidence enum replaces Double; add coordinate field
    URLExtractionService.swift  ← NEW: @MainActor concrete ImportService implementation
    KMZParser.swift             ← NEW: KMZUnpacker + KMLParser (XMLParserDelegate) + category mapping
    ImportQueueManager.swift    ← NEW: @Observable reads/writes App Group UserDefaults queue
  Features/
    Capture/
      ImportConfirmView.swift   ← NEW: URL import confirmation sheet (D-06)
      KMZImportReviewView.swift ← NEW: Bulk review screen (D-08, D-09)
  Models/
    PlaceEnums.swift            ← ADD: PlaceSourceKind.kmzImport case
    SchemaV3.swift              ← NEW: Frozen V2 + bump to 3.0.0 for enum addition
TripTrackerShareExtension/      ← NEW Xcode target
  ShareViewController.swift
  Info.plist
  TripTrackerShareExtension.entitlements
TripTrackerTests/
  ImportTests/                  ← NEW test group
    URLExtractionTests.swift
    ConfidenceClassificationTests.swift
    KMLParserTests.swift
    KMLCategoryMappingTests.swift
    ImportQueueManagerTests.swift
```

---

## Pattern 1: Share Extension Thin Trigger

**What:** ShareViewController loads the shared URL and writes it to App Group UserDefaults immediately, then exits. No UI is shown.

**When to use:** Every URL import entry point. The extension process cannot access SwiftData (different sandbox), so all logic belongs in the main app.

**Entitlements required on BOTH targets:**
```xml
<!-- TripTrackerShareExtension.entitlements AND TripTracker.entitlements must both have: -->
<key>com.apple.security.application-groups</key>
<array>
    <string>group.lauterstar.TripTracker</string>
</array>
```

Note: The main app's current `TripTracker.entitlements` does NOT yet have the App Groups entitlement — it only has `aps-environment`, `com.apple.developer.applesignin`, and CloudKit identifiers. The App Groups entitlement must be added to the main app target when the Share Extension target is created.

**Example:**
```swift
// Source: Pattern verified via multiple authoritative sources [CITED: developer.apple.com/documentation/bundleresources/information-property-list/nsextension]
// TripTrackerShareExtension/ShareViewController.swift

import UIKit
import UniformTypeIdentifiers

final class ShareViewController: UIViewController {

    override func viewDidLoad() {
        super.viewDidLoad()
        guard
            let item = extensionContext?.inputItems.first as? NSExtensionItem,
            let provider = item.attachments?.first
        else {
            finish()
            return
        }

        // UTType.url.identifier = "public.url"
        provider.loadItem(forTypeIdentifier: UTType.url.identifier) { [weak self] item, _ in
            if let url = item as? URL {
                self?.enqueue(url)
            }
            self?.finish()
        }
    }

    private func enqueue(_ url: URL) {
        let defaults = UserDefaults(suiteName: "group.lauterstar.TripTracker")
        var current: [String] = []
        if let data = defaults?.data(forKey: "pendingImportURLs"),
           let decoded = try? JSONDecoder().decode([String].self, from: data) {
            current = decoded
        }
        current.append(url.absoluteString)
        if let encoded = try? JSONEncoder().encode(current) {
            defaults?.set(encoded, forKey: "pendingImportURLs")
        }
        // NOTE: Do NOT call defaults?.synchronize() — deprecated and unreliable.
        // UserDefaults(suiteName:) writes are durable without explicit synchronize().
    }

    private func finish() {
        extensionContext?.completeRequest(returningItems: [], completionHandler: nil)
    }
}
```

**Info.plist for Share Extension target:**
```xml
<key>NSExtension</key>
<dict>
    <key>NSExtensionPointIdentifier</key>
    <string>com.apple.share-services</string>
    <key>NSExtensionPrincipalClass</key>
    <string>$(PRODUCT_MODULE_NAME).ShareViewController</string>
    <key>NSExtensionAttributes</key>
    <dict>
        <key>NSExtensionActivationRule</key>
        <dict>
            <key>NSExtensionActivationSupportsWebURLWithMaxCount</key>
            <integer>1</integer>
        </dict>
    </dict>
</dict>
```

---

## Pattern 2: scenePhase.active Detection in RootView

**What:** `RootView` observes `scenePhase == .active` to drain the App Group URL queue and present the import sheet.

**When to use:** Any time the app foregrounds after a URL was shared.

**Example:**
```swift
// Source: [CITED: developer.apple.com/documentation/swiftui/scenephase]
// TripTracker/App/RootView.swift (addition to existing body)

@Environment(\.scenePhase) private var scenePhase
@State private var importURL: URL? = nil

// In .body add:
.onChange(of: scenePhase) { _, newPhase in
    if newPhase == .active {
        importURL = ImportQueueManager.shared.dequeueFirst()
    }
}
.sheet(item: $importURL) { url in
    ImportConfirmView(sourceURL: url) {
        // on dismiss: check for more pending URLs
        importURL = ImportQueueManager.shared.dequeueFirst()
    }
}
```

Note: `onChange(of:)` two-parameter closure signature (oldValue, newValue) is the iOS 17+ API. Since the project targets iOS 26 floor, use this form exclusively.

---

## Pattern 3: LPMetadataProvider — @MainActor Isolation

**What:** `LPMetadataProvider.startFetchingMetadata(for:)` is async-compatible via `try await` but MUST be called from `@MainActor` context because it internally creates a `WKWebView`. [CITED: github.com/mozilla-mobile/firefox-ios/issues/27950]

**What is returned:** `LPLinkMetadata` containing:
- `title: String?` — page `<title>` or Open Graph `og:title`
- `url: URL?` — canonical URL
- `originalURL: URL?` — the URL that was fetched
- `imageProvider: NSItemProvider?` — Open Graph image
- `iconProvider: NSItemProvider?` — favicon

**TikTok/Instagram caveat:** Whether TikTok and Instagram serve useful `title` data to `LPMetadataProvider` is empirically unknown and noted as an open question in STATE.md. TikTok's `og:title` often contains the account name and a short description (e.g., "Gabriel Nielsen on TikTok: "Beautiful view of Antelope Canyon""), which NLTagger can parse for place names but with uncertain reliability. Build confidence classification as a separate injectable function so thresholds can be tuned post-testing without touching `ImportConfirmView`. [ASSUMED — TikTok behavior not empirically confirmed]

**Example:**
```swift
// Source: [CITED: developer.apple.com/documentation/linkpresentation/lpmetadataprovider]
// URLExtractionService.swift

import LinkPresentation

@MainActor
final class URLExtractionService: ImportService {

    func extractPlace(from url: URL) async throws -> ImportedPlaceCandidate {
        let provider = LPMetadataProvider()
        provider.shouldFetchSubresources = false  // title-only fetch; skip image data
        provider.timeout = 10  // seconds; default is 30

        let metadata = try await provider.startFetchingMetadata(for: url)
        let title = metadata.title ?? url.host ?? ""
        // Pass to NLTagger...
        let placeName = extractPlaceName(from: title)
        // ...then MKLocalSearch...
        let coordinate = try await geocode(placeName)
        let confidence = classify(taggerHit: placeName != title, geocoded: coordinate != nil)
        return ImportedPlaceCandidate(
            name: placeName,
            coordinate: coordinate,
            sourceURL: url,
            confidence: confidence
        )
    }
}
```

---

## Pattern 4: NLTagger Named Entity Extraction

**What:** `NLTagger` with `.nameType` tag scheme identifies spans of text tagged as `.placeName`. The `.joinNames` option merges multi-word place names into single spans (e.g., "Antelope Canyon" stays together).

**Swift 6 note:** `NLTagger` is an Obj-C class not annotated with `@Sendable` or `@MainActor`. Use it synchronously within a single actor context — do not store it as a class property or pass it across actor boundaries. Creating a new `NLTagger` instance per extraction call (as shown below) is the safe pattern.

**Example:**
```swift
// Source: [CITED: developer.apple.com/documentation/naturallanguage/nltagger]

import NaturalLanguage

func extractPlaceName(from text: String) -> String? {
    let tagger = NLTagger(tagSchemes: [.nameType])
    tagger.string = text
    var placeNames: [String] = []

    tagger.enumerateTags(
        in: text.startIndex..<text.endIndex,
        unit: .word,
        scheme: .nameType,
        options: [.omitPunctuation, .omitWhitespace, .omitOther, .joinNames]
    ) { tag, tokenRange in
        if tag == .placeName {
            placeNames.append(String(text[tokenRange]))
        }
        return true
    }
    return placeNames.first
}
```

**NLTag values for nameType scheme:**
- `NLTag.placeName` — geographic entities
- `NLTag.personalName` — persons
- `NLTag.organizationName` — organizations

---

## Pattern 5: ImportConfidence Enum

**What:** Replaces the `confidence: Double` field in `ImportedPlaceCandidate`. Typed enum is more expressive, testable, and matches the UI badge requirements (D-11, D-12). Must be `Sendable` so candidates can cross actor boundaries.

**Example:**
```swift
// Source: [ASSUMED - derived from D-11 decisions]
// TripTracker/Services/ImportService.swift (refactored)

enum ImportConfidence: String, Sendable, CaseIterable {
    case high
    case medium
    case low

    // Informational for UI; keep SwiftUI Color import out of Services/
    var localizedLabel: String {
        switch self {
        case .high:   "High confidence"
        case .medium: "Medium confidence"
        case .low:    "Low confidence — verify below"
        }
    }
}

struct ImportedPlaceCandidate: Sendable {
    let name: String
    let coordinate: CLLocationCoordinate2D?   // nil when extraction fails
    let sourceURL: URL
    let confidence: ImportConfidence
}

// CLLocationCoordinate2D is Sendable in Swift 6 (it is a struct of two Doubles).
```

---

## Pattern 6: KMZ Unpacking — Pure-Swift ZIP Reader

**What:** iOS has no native API for ZIP archives. The recommended approach for Phase 4 is a ~150-line pure-Swift `KMZUnpacker` that reads the ZIP local file header binary format directly. [CITED: developer.apple.com/forums/thread/694893 — Apple DTS confirms no native ZIP API]

Google Maps KMZ exports are simple: one KML entry (`doc.kml`) at the ZIP root, no compression or DEFLATE. This makes the binary reader tractable without full ZIP64 support.

**ZIP local file header format (relevant fields):**
```
Offset  Bytes  Field
0       4      Local file header signature = 0x04034b50
4       2      Version needed to extract
6       2      General purpose bit flag
8       2      Compression method (0 = stored, 8 = deflated)
18      4      Compressed size
22      4      Uncompressed size
26      2      File name length
28      2      Extra field length
30      n      File name (UTF-8)
30+n    m      Extra field
30+n+m  *      File data
```

**Strategy:** Scan for the first entry where filename ends with `.kml`, check compression method == 0 (stored) or 8 (deflated). For stored, read directly. For deflated, use `(data as NSData).compressed(using: .zlib)` in reverse — Foundation's `NSData` can decompress DEFLATE via `Compression.framework`. [ASSUMED — the DEFLATE portion needs real-device validation]

**KML XMLParser structure:**
```swift
// Source: Pattern from Apple KMLViewer sample [CITED: developer.apple.com]

class KMLParser: NSObject, XMLParserDelegate {
    private(set) var placemarks: [KMLPlacemark] = []
    private var current: KMLPlacemark?
    private var buffer: String = ""
    private var inCoordinates = false
    private var inName = false
    private var inStyleUrl = false

    func parser(_ parser: XMLParser,
                didStartElement elementName: String,
                namespaceURI: String?,
                qualifiedName qName: String?,
                attributes: [String: String] = [:]) {
        switch elementName {
        case "Placemark": current = KMLPlacemark()
        case "name": inName = true
        case "styleUrl": inStyleUrl = true
        case "coordinates": inCoordinates = true
        default: break
        }
        buffer = ""
    }

    func parser(_ parser: XMLParser, foundCharacters string: String) {
        buffer += string
    }

    func parser(_ parser: XMLParser,
                didEndElement elementName: String,
                namespaceURI: String?,
                qualifiedName qName: String?) {
        switch elementName {
        case "name" where inName:
            current?.name = buffer.trimmingCharacters(in: .whitespacesAndNewlines)
            inName = false
        case "styleUrl":
            current?.styleUrl = buffer.trimmingCharacters(in: .whitespacesAndNewlines)
            inStyleUrl = false
        case "coordinates" where inCoordinates:
            // KML: longitude,latitude[,altitude]
            let parts = buffer.trimmingCharacters(in: .whitespacesAndNewlines)
                              .components(separatedBy: ",")
            if parts.count >= 2,
               let lon = Double(parts[0].trimmingCharacters(in: .whitespaces)),
               let lat = Double(parts[1].trimmingCharacters(in: .whitespaces)) {
                current?.longitude = lon
                current?.latitude = lat
            }
            inCoordinates = false
        case "Placemark":
            if let p = current { placemarks.append(p) }
            current = nil
        default: break
        }
        buffer = ""
    }
}
```

---

## Pattern 7: KML Category Mapping (D-10)

**What:** Google My Maps KML exports use `styleUrl` fragments (e.g., `#icon-1502-0288D1`) or `<ExtendedData><SchemaData>` `<SimpleData name="Category">` values that hint at place type. The mapping is best-effort; unmapped → `.activity`.

**Mapping table (best-effort — [ASSUMED], inferred from KML 2.2 spec and Google My Maps icon IDs):**

| KML signal | Maps to PlaceType |
|-----------|------------------|
| styleUrl contains "restaurant" or "food" | `.restaurant` |
| styleUrl contains "lodging" or "hotel" or "accommodation" | `.lodging` |
| styleUrl contains "park" or "camping" or "tree" | `.park` |
| styleUrl contains "hiking" or "trail" | `.hike` |
| styleUrl contains "viewpoint" or "scenic" | `.viewpoint` |
| description contains "activity" | `.activity` |
| No match | `.activity` (default per D-10) |

Because Google's icon IDs are numeric and opaque (e.g., `#icon-1502`), the category inference should also check `<ExtendedData><Data name="Category"><value>` where present, as Google My Maps may populate it.

---

## Pattern 8: @ModelActor for Bulk KMZ Insert

**What:** Inserting hundreds of `SavedPlace` records from a KMZ import should happen off the main thread. Background `@ModelActor` contexts do NOT autosave — `try context.save()` is required. [CITED: useyourloaf.com/blog/swiftdata-background-tasks/]

**Example:**
```swift
// Source: [CITED: useyourloaf.com/blog/swiftdata-background-tasks/]

@ModelActor
actor ImportBatchActor {
    func importPlacemarks(_ placemarks: [KMLPlacemark]) throws {
        for p in placemarks {
            guard let lat = p.latitude, let lon = p.longitude else { continue }
            let place = SavedPlace(
                name: p.name,
                type: p.mappedPlaceType,
                latitude: lat,
                longitude: lon,
                sourceKind: .kmzImport
            )
            modelContext.insert(place)
        }
        try modelContext.save()  // REQUIRED — background contexts don't autosave
    }
}
```

---

## Pattern 9: SchemaV3 for PlaceSourceKind.kmzImport

**What:** Adding `.kmzImport` to `PlaceSourceKind` requires a new `SchemaV3` with a frozen copy of `SavedPlace`. Same plan-less migration pattern as V1→V2. Never pass `migrationPlan:`.

**Rules (from existing codebase and FitnessTracker memory):**
- `SchemaV3.SavedPlace` must be an identical frozen copy of `SchemaV2.SavedPlace` (same field names, same defaults)
- Enum raw value `"kmzImport"` must be added to `PlaceEnums.swift`; the frozen copies don't contain enum definitions
- `typealias SavedPlace = SchemaV3.SavedPlace` moves to `SchemaV3.swift`
- `TripTrackerApp.swift` changes `Schema(SchemaV2.models)` to `Schema(SchemaV3.models)`

---

## Don't Hand-Roll

| Problem | Don't Build | Use Instead | Why |
|---------|-------------|-------------|-----|
| URL metadata extraction | Custom HTTP + HTML parser | `LPMetadataProvider` | Apple handles redirects, auth challenges, Open Graph, rate limits; custom parser breaks on TikTok's JS-rendered pages |
| Named entity recognition | Regex for place names | `NLTagger` with `.nameType` | On-device ML; handles multi-word names, abbreviations, contextual disambiguation |
| Place search → coordinates | Direct Apple Maps API calls | `MKLocalSearch` (already in `AddPlaceViewModel.search()`) | Already implemented, tested, mockable; MKMapItem non-Sendable pattern already solved |
| Duplicate detection | Second implementation | `checkForDuplicate(coordinate:in:thresholdMeters:)` from `AddPlaceViewModel` | Pure nonisolated function; zero changes needed; reuse exactly |
| KML XML parsing | Custom string scanner | `Foundation.XMLParser` (SAX delegate) | Handles namespaces, encoding, malformed XML gracefully; no allocation overhead |
| Confidence UI badge | Custom color mapping in views | `ImportConfidence.localizedLabel` + theme colors in view layer | Keeps Services layer free of SwiftUI imports; testable |

**Key insight:** The entire extraction pipeline uses exclusively on-device, zero-cost APIs. The only external network call is `LPMetadataProvider` → the shared URL's host server, which is exactly what the user expects when they share that URL.

---

## Runtime State Inventory

> This is a greenfield phase adding new features. No rename/refactor operations. The only additive schema change (PlaceSourceKind.kmzImport) follows the standard plan-less migration pattern.

| Category | Items Found | Action Required |
|----------|-------------|-----------------|
| Stored data | No existing ImportService data in SwiftData | None |
| Live service config | No external service configs affected | None |
| OS-registered state | No task scheduler / launchd entries affected | None |
| Secrets/env vars | `group.lauterstar.TripTracker` App Group ID is a new entitlement, not a secret | Add to both target .entitlements files |
| Build artifacts | New Xcode target (TripTrackerShareExtension) will produce a new .appex bundle | Normal build product; included in main app bundle automatically |

---

## Common Pitfalls

### Pitfall 1: LPMetadataProvider Main Thread Violation (Swift 6)
**What goes wrong:** Calling `LPMetadataProvider.startFetchingMetadata` from a non-`@MainActor` context crashes at runtime with `-[WKWebView .cxx_construct] must be used from main thread only`.
**Why it happens:** LPMetadataProvider internally creates a WKWebView, which is UIKit and must be main-thread. Swift 6 strict concurrency will flag this at compile time if `URLExtractionService` is not `@MainActor`. [CITED: github.com/mozilla-mobile/firefox-ios/issues/27950]
**How to avoid:** Mark `URLExtractionService` as `@MainActor` — same isolation as `AddPlaceViewModel`. The extraction pipeline is not CPU-bound; keeping it on the main actor is correct.
**Warning signs:** Compiler warning "call to main actor-isolated method from non-isolated context"; runtime crash on WKWebView construction.

### Pitfall 2: Share Extension Accessing SwiftData
**What goes wrong:** Attempting to create a `ModelContainer` inside the Share Extension target causes a crash or silent failure because the extension process runs in a separate sandbox and cannot access the CloudKit private container.
**Why it happens:** CloudKit entitlements are scoped to the main app bundle identifier, not the extension. The extension's bundle ID is `lauterstar.TripTracker.TripTrackerShareExtension` — a different entitlement scope.
**How to avoid:** Extension does ONLY: load URL from NSItemProvider, write to App Group UserDefaults, call completeRequest. No SwiftData, no ModelContainer, no service calls.
**Warning signs:** `ModelContainer` initializer throws in extension; CloudKit errors in console from extension process.

### Pitfall 3: UserDefaults(suiteName:) Missing from Main App Entitlements
**What goes wrong:** App Group UserDefaults reads nil even when Share Extension wrote a URL. Data is silently dropped.
**Why it happens:** BOTH the main app target AND the extension target need `com.apple.security.application-groups` with `group.lauterstar.TripTracker` in their respective `.entitlements` files. The current `TripTracker.entitlements` file does NOT have this entitlement — it was not needed before Phase 4. [VERIFIED: read TripTracker.entitlements — only aps-environment, applesignin, and icloud-container-identifiers are present]
**How to avoid:** Wave 0 of Phase 4 must add App Groups capability to the MAIN APP target in Signing & Capabilities, generating the entitlement automatically. Then create the Share Extension target (which gets its own .entitlements).
**Warning signs:** `UserDefaults(suiteName: "group.lauterstar.TripTracker")` returns nil; import sheet never appears after sharing a URL.

### Pitfall 4: KMZ ZIP Reader Edge Cases
**What goes wrong:** Custom ZIP reader fails on KMZ files with DEFLATE-compressed KML entries or ZIP64 extended information.
**Why it happens:** The simple KMZ files from Google Maps personal exports use DEFLATE compression for the KML file (compression method = 8 in the local file header). A reader that only handles stored (method = 0) will silently produce empty bytes.
**How to avoid:** Check the compression method byte. For method 8 (DEFLATE), use `try (compressedData as NSData).decompressed(using: .zlib)` — Foundation's `NSData` compression API can decompress raw DEFLATE. Add a test fixture with an actual Google Maps export KMZ. [ASSUMED — NSData DEFLATE decompression compatibility with ZIP DEFLATE needs device validation]
**Warning signs:** KMLParser receives empty Data; zero placemarks parsed from real KMZ file.

### Pitfall 5: onChange(of:scenePhase) Old vs. New API
**What goes wrong:** Using the single-argument `onChange` closure (iOS 14-16 style) compiles but logs a deprecation warning on iOS 17+.
**Why it happens:** iOS 17 changed `onChange(of:perform:)` to `onChange(of:) { oldValue, newValue in ... }`. Since this project targets iOS 26 floor, the old API will trigger deprecation warnings under strict concurrency.
**How to avoid:** Always use the two-parameter closure form: `.onChange(of: scenePhase) { _, newPhase in ... }`. [CITED: developer.apple.com/documentation/swiftui/scenephase]
**Warning signs:** "onChange(of:perform:) was deprecated in iOS 17.0" warning.

### Pitfall 6: NLTagger Instance Crossing Actor Boundaries
**What goes wrong:** Under Swift 6 strict concurrency, storing `NLTagger` as a class property on a `@MainActor` type and then awaiting inside its method creates a data race if the await yields execution.
**Why it happens:** `NLTagger` is an Obj-C class not annotated Sendable. Between `await` suspension points, another task could access the stored `NLTagger` instance.
**How to avoid:** Create a new `NLTagger` instance inside each extraction call (not stored as property). Pass only `String` inputs and `String` outputs. The extraction is synchronous after the `LPMetadataProvider` await completes.
**Warning signs:** Swift 6 compiler error "sending non-Sendable type 'NLTagger' risks causing data races".

### Pitfall 7: @ModelActor Background Context Autosave Assumption
**What goes wrong:** `ImportBatchActor` inserts hundreds of places but never calls `try context.save()`, so records are silently dropped when the actor is deallocated.
**Why it happens:** SwiftUI's main `ModelContext` autosaves, but contexts created by `@ModelActor` do NOT autosave by default. [CITED: useyourloaf.com/blog/swiftdata-background-tasks/]
**How to avoid:** Always call `try context.save()` at the end of any batch operation in a `@ModelActor`.
**Warning signs:** UI shows zero imported places after "Import Selected"; no error thrown.

### Pitfall 8: KML Coordinate Order (Longitude First)
**What goes wrong:** Parsed coordinates produce locations in the ocean instead of the expected region.
**Why it happens:** KML uses `longitude,latitude[,altitude]` order — the OPPOSITE of CoreLocation's `latitude,longitude` convention. This is a documented KML 2.2 spec requirement. [CITED: developers.google.com/kml/documentation/kmlreference]
**How to avoid:** In `KMLParser.parser(_:didEndElement:)` for `"coordinates"`, always assign `parts[0]` to longitude and `parts[1]` to latitude.
**Warning signs:** All imported places appear near (0,0) or cluster at geographic antipodes.

---

## Code Examples

### ImportQueueManager (App Group UserDefaults wrapper)
```swift
// Source: Pattern from CONTEXT.md specifics + [ASSUMED]
// TripTracker/Services/ImportQueueManager.swift

import Foundation
import Observation

/// Manages the FIFO URL queue in the App Group shared container.
/// Thread-safe reads/writes via UserDefaults(suiteName:).
@Observable
@MainActor
final class ImportQueueManager {
    private let defaults = UserDefaults(suiteName: "group.lauterstar.TripTracker")
    private let key = "pendingImportURLs"

    /// Removes and returns the first pending URL, or nil if the queue is empty.
    func dequeueFirst() -> URL? {
        var current = loadQueue()
        guard !current.isEmpty else { return nil }
        let first = current.removeFirst()
        saveQueue(current)
        return URL(string: first)
    }

    var hasPending: Bool {
        !loadQueue().isEmpty
    }

    private func loadQueue() -> [String] {
        guard let data = defaults?.data(forKey: key),
              let decoded = try? JSONDecoder().decode([String].self, from: data)
        else { return [] }
        return decoded
    }

    private func saveQueue(_ queue: [String]) {
        guard let encoded = try? JSONEncoder().encode(queue) else { return }
        defaults?.set(encoded, forKey: key)
    }
}
```

### Confidence Classification (injectable, tunable)
```swift
// Source: [ASSUMED — based on D-11 definitions]
// TripTracker/Services/URLExtractionService.swift

func classifyConfidence(
    taggerFoundEntity: Bool,
    geocodedResult: PlaceLookupResult?
) -> ImportConfidence {
    switch (taggerFoundEntity, geocodedResult != nil) {
    case (true, true):   return .high
    case (false, true):  return .low     // geocoded but no NLTagger entity
    case (true, false):  return .medium  // tagger hit but geocoding failed
    case (false, false): return .low     // degrade to .low (no throw) — view always has a confidence
    }
}
```

---

## State of the Art

| Old Approach | Current Approach | When Changed | Impact |
|--------------|------------------|--------------|--------|
| `kUTTypeURL` string constant | `UTType.url.identifier` (UniformTypeIdentifiers) | iOS 14 | Type-safe; `kUTTypeURL` is deprecated in iOS 15+ |
| `SLComposeServiceViewController` subclass | Plain `UIViewController` (custom or no UI) | iOS 13 (deprecated in practice) | More control; thin trigger needs no compose UI |
| `CLGeocoder` for geocoding | `MKGeocodingRequest` (iOS 26) / `MKLocalSearch` | iOS 26 | `CLGeocoder` deprecated in iOS 26; Phase 4 uses `MKLocalSearch` (already in use), not `CLGeocoder` directly |
| `NSLinguisticTagger` | `NLTagger` (NaturalLanguage framework) | iOS 12 | `NSLinguisticTagger` deprecated; `NLTagger` is the successor |
| onChange(of:perform:) single-arg closure | onChange(of:) { old, new in } | iOS 17 | Old form deprecated; two-param form required for iOS 17+ target |

**Deprecated/outdated patterns to avoid:**
- `UserDefaults.synchronize()`: deprecated; do not call after writing to App Group container
- `kUTTypeURL` / `kUTTypeFileURL`: deprecated in iOS 15; use `UTType.url.identifier`
- `NSLinguisticTagger`: use `NLTagger`
- `SLComposeServiceViewController`: use plain `UIViewController` for thin trigger

---

## Assumptions Log

| # | Claim | Section | Risk if Wrong |
|---|-------|---------|---------------|
| A1 | TikTok and Instagram URLs return useful `title` data from `LPMetadataProvider` (og:title with place context) | Pattern 3 / Common Pitfalls | NLTagger fires nothing; all imports default to Low confidence or manual entry — app still works but UX is degraded |
| A2 | Google Maps personal KMZ exports use DEFLATE (method=8) compression for the KML file, and `NSData.decompressed(using: .zlib)` handles it | Pattern 6 / Pitfall 4 | KMZ import silently fails; need to add ZIPFoundation or implement raw DEFLATE | 
| A3 | `CLLocationCoordinate2D` is `Sendable` in Swift 6 (struct of two Doubles with no ObjC bridging issues) | Pattern 5 (ImportedPlaceCandidate) | Compiler error on `ImportedPlaceCandidate`; workaround: store lat/lon as two `Double` fields separately |
| A4 | KML category mapping from Google My Maps styleUrl/ExtendedData is inferrable at best-effort from icon fragment strings | Pattern 7 | All places default to `.activity`; user corrects in Place Detail — acceptable per D-10 |
| A5 | `ImportQueueManager` as `@MainActor` + `@Observable` is sufficient; no separate notification needed beyond `scenePhase` | Pattern 2 / ImportQueueManager | Edge case: user shares URL while app is already active (not background-foreground cycle) — scenePhase.active won't fire; need fallback via `openURL` scene handler |

**A5 mitigation note:** The `scene(_:openURLContexts:)` / SwiftUI `onOpenURL` handler is a known fallback for same-session URL delivery. If the app is already foregrounded when the extension writes to UserDefaults, neither `scenePhase` change fires. The plan should include a `onOpenURL` or similar hook as a secondary drain trigger. [ASSUMED — requires validation in implementation]

---

## Open Questions (RESOLVED)

1. **TikTok og:title quality on device** — RESOLVED — confidence classification is injectable/tunable (`URLExtractionService.classifyConfidence`); empirical risk accepted with the human-verify checkpoint in Plan 02 (Task 4) recording real TikTok confidence results. If A1 is disproven, the v2 server-side fallback (IMPORT-V2-01, deferred) is warranted.
   - What we know: `LPMetadataProvider` fetches Open Graph metadata; TikTok's server-rendered `og:title` typically includes creator handle + caption text
   - What's unclear: Whether the caption contains geographic mentions reliable enough for NLTagger confidence >= .medium on real TikTok video URLs about travel destinations
   - Resolution: Include a test fixture in `URLExtractionTests.swift` that records real captured LPLinkMetadata responses; flag in Wave 0 / Plan 02 as a human-verify checkpoint. Classification thresholds are tunable post-testing without touching `ImportConfirmView`.

2. **KMZ DEFLATE decompression via NSData** — RESOLVED — `KMZUnpacker` implements the method=8 DEFLATE path via `(compressedData as NSData).decompressed(using: .zlib)` (04-03 Task 1); empirical risk accepted; ZIPFoundation escalation is the documented fallback if the NSData approach fails on a real export; validated by the Plan 03 (Task 3) human-verify checkpoint.
   - What we know: Foundation's `NSData` has `compressed(using:)` and `decompressed(using:)` via `NSDataCompressionAlgorithm`; the `.zlib` algorithm covers DEFLATE with a zlib wrapper
   - What's unclear: Whether ZIP DEFLATE (raw DEFLATE, no zlib header) is the same as `NSDataCompressionAlgorithm.zlib`; there is a known distinction between "raw DEFLATE" and "zlib-wrapped DEFLATE"
   - Resolution: Plan 03 implements the DEFLATE path; the Wave 0 `sample.kmz` fixture validates the format/stored path, and the Plan 03 human-verify checkpoint is the definitive A2 gate against a real Google Maps export. If it fails, add ZIPFoundation as an approved exception to the no-third-party constraint (escalate before merging).

3. **App already foregrounded when URL shared** — RESOLVED — Plans add `onOpenURL` as a secondary drain fallback in RootView (04-02 Task 3), alongside the `scenePhase.active` drain.
   - What we know: `scenePhase.active` change only fires on foreground transition
   - What's unclear: Whether the Share Extension flow always backgrounds the main app before handing control back (on iPhone it typically does)
   - Resolution: 04-02 Task 3 adds an `onOpenURL` handler in RootView as the same-session secondary drain trigger.

4. **PlaceSourceKind.url vs. .tiktok / .instagram differentiation** — RESOLVED — 04-02 Task 3 adds an `inferSourceKind(from:)` helper using the URL host to distinguish `.tiktok`, `.instagram`, `.youtube`, and `.url`.
   - What we know: `PlaceSourceKind` already has `.tiktok` and `.instagram` cases
   - What's unclear: Whether Phase 4 should infer source kind from the URL host (e.g., `url.host?.contains("tiktok.com")`) for richer metadata, or use a generic `.url` case
   - Resolution: Infer source kind from URL host in the import view's `inferSourceKind(from:)` helper (host contains "tiktok" → .tiktok, "instagram" → .instagram, "youtube" → .youtube, else .url); no schema risk (enum cases already exist) and richer Place Detail display.

---

## Environment Availability

| Dependency | Required By | Available | Version | Fallback |
|------------|------------|-----------|---------|----------|
| Xcode (Share Extension target creation) | IMPORT-05 | ✓ | Xcode (iOS 26 SDK) | — |
| LinkPresentation.framework | IMPORT-02 | ✓ | iOS 13+ (app targets iOS 26) | — |
| NaturalLanguage.framework | IMPORT-02 | ✓ | iOS 12+ | — |
| MapKit (MKLocalSearch) | IMPORT-02 | ✓ | iOS 6.1+ | — |
| Foundation (XMLParser) | IMPORT-06 | ✓ | iOS 2+ | — |
| UniformTypeIdentifiers | IMPORT-01 | ✓ | iOS 14+ | — |
| App Group provisioning (group.lauterstar.TripTracker) | IMPORT-05 | ✗ (not yet configured) | — | Must be created in Apple Developer Portal before extension can be built |
| CloudKit dev container (for testing sync post-import) | IMPORT-06 | ✓ | dev container exists | Simulator in-memory store |

**Missing dependencies with no fallback:**
- App Group `group.lauterstar.TripTracker` must be created in the Apple Developer Portal and added to the provisioning profiles for both `lauterstar.TripTracker` and `lauterstar.TripTracker.TripTrackerShareExtension` before the Share Extension target can be signed and run. This is a Wave 0 blocker.

**Missing dependencies with fallback:**
- None beyond the App Group.

---

## Validation Architecture

### Test Framework
| Property | Value |
|----------|-------|
| Framework | Swift Testing (import Testing) |
| Config file | None — uses Xcode test target directly |
| Quick run command | Run `TripTrackerTests` scheme in Xcode, or `xcodebuild test -scheme TripTracker -destination 'platform=iOS Simulator,name=iPhone 16'` |
| Full suite command | Same scheme; all test groups run |

### Phase Requirements → Test Map

| Req ID | Behavior | Test Type | Automated Command | File Exists? |
|--------|----------|-----------|-------------------|-------------|
| IMPORT-01 | Share Extension target appears in share sheet for URLs | manual | — | ❌ Wave 0 |
| IMPORT-02 | URLExtractionService returns a candidate from a captured URL fixture | unit | `ImportTests/URLExtractionTests.swift` | ❌ Wave 0 |
| IMPORT-02 | NLTagger extracts place name from known title strings | unit | `ImportTests/URLExtractionTests.swift::testNLTaggerExtractsPlaceName` | ❌ Wave 0 |
| IMPORT-02 | MKLocalSearch geocodes place name (mock) | unit | `ImportTests/URLExtractionTests.swift::testGeocodingReturnsCoordinates` | ❌ Wave 0 |
| IMPORT-03 | Confidence classification correctly assigns high/medium/low | unit | `ImportTests/ConfidenceClassificationTests.swift` | ❌ Wave 0 |
| IMPORT-04 | ImportConfirmView never calls save() without user tap | unit | `ImportTests/ImportConfirmViewTests.swift` | ❌ Wave 0 |
| IMPORT-05 | ImportQueueManager correctly enqueues and dequeues URLs | unit | `ImportTests/ImportQueueManagerTests.swift` | ❌ Wave 0 |
| IMPORT-06 | KMLParser extracts name and coordinates from known KML fixture | unit | `ImportTests/KMLParserTests.swift` | ❌ Wave 0 |
| IMPORT-06 | KML category mapping assigns correct PlaceType | unit | `ImportTests/KMLCategoryMappingTests.swift` | ❌ Wave 0 |
| IMPORT-07 | Duplicate detection fires for places within 500m during import | unit | reuse `DuplicateDetectionTests.swift` (existing) | ✅ |

### Sampling Rate
- **Per task commit:** Run `TripTrackerTests` scheme (full suite runs in < 30 seconds on simulator)
- **Per wave merge:** Full suite green
- **Phase gate:** Full suite green before `/gsd:verify-work`

### Wave 0 Gaps
- [ ] `TripTrackerTests/ImportTests/URLExtractionTests.swift` — covers IMPORT-02 (NLTagger + mock geocoding)
- [ ] `TripTrackerTests/ImportTests/ConfidenceClassificationTests.swift` — covers IMPORT-03
- [ ] `TripTrackerTests/ImportTests/KMLParserTests.swift` — covers IMPORT-06 (requires KML fixture in test bundle)
- [ ] `TripTrackerTests/ImportTests/KMLCategoryMappingTests.swift` — covers IMPORT-06 category mapping
- [ ] `TripTrackerTests/ImportTests/ImportQueueManagerTests.swift` — covers IMPORT-05 (uses in-memory UserDefaults)
- [ ] `TripTrackerTests/ImportTests/ImportConfirmViewTests.swift` — covers IMPORT-04 (no auto-save guard; built in Plan 02 Task 3)
- [ ] KML test fixture file: `TripTrackerTests/ImportTests/Fixtures/sample.kml` — a representative Google Maps KML export
- [ ] KMZ test fixture file: `TripTrackerTests/ImportTests/Fixtures/sample.kmz` — a real Google Maps KMZ export for ZIP decompression validation

---

## Security Domain

### Applicable ASVS Categories

| ASVS Category | Applies | Standard Control |
|---------------|---------|-----------------|
| V2 Authentication | No | Share Extension uses no auth; main app already has SIWA |
| V3 Session Management | No | No session tokens in import flow |
| V4 Access Control | No | All imported data goes to user's own private CloudKit database |
| V5 Input Validation | Yes | Place name from URL extraction; KML Placemark name; coordinate ranges |
| V6 Cryptography | No | No encryption needed in import pipeline |
| V7 Error Handling | Yes | LPMetadataProvider errors must not leak URL contents in error messages |

### Known Threat Patterns for Import Stack

| Pattern | STRIDE | Standard Mitigation |
|---------|--------|---------------------|
| Malicious KML with extremely long Placemark names | Tampering | Trim name to 200 chars (consistent with AddPlaceViewModel T-02-02-01 limit) |
| KMZ containing path traversal in filename (../../../etc) | Tampering / EoP | When implementing ZIP reader: validate filename does not contain `..` or start with `/` before accepting entry |
| LPMetadataProvider URL from malicious redirect chain | Info Disclosure | `LPMetadataProvider.shouldFetchSubresources = false` limits scope; metadata title only is used, not page content |
| App Group container poisoning (another app writes to group.lauterstar.TripTracker) | Spoofing | App Groups are provisioning-profile-gated — only apps signed with the same team ID can access; risk is low but entries should be treated as untrusted strings (URL validation before use) |
| Coordinate injection (KML with extreme lat/lon values) | Tampering | Validate coordinate range: lat ∈ [-90, 90], lon ∈ [-180, 180] before creating SavedPlace |

---

## Project Constraints (from CLAUDE.md)

These directives are non-negotiable and must be reflected in every planning task:

1. **SwiftUI only, Swift 6, iOS 26 floor** — no UIKit screens; Share Extension uses plain UIViewController (no SwiftUI needed for thin trigger)
2. **SWIFT_STRICT_CONCURRENCY = complete** — no `@preconcurrency`, no `nonisolated(unsafe)` suppression
3. **`@ModelActor` for background SwiftData writes** — batch KMZ insert uses ImportBatchActor
4. **No third-party dependencies** — KMZ ZIP reader is hand-rolled; all other APIs are system-provided
5. **No API keys committed** — no secrets in Share Extension or main app; no external API calls in Phase 4
6. **Raw-string enum fields + property-level defaults** — PlaceSourceKind.kmzImport follows this pattern; SchemaV3 frozen copy required
7. **Never pass `migrationPlan:` to ModelContainer** — plan-less additive migration (FitnessTracker playbook)
8. **`Marker` not `Annotation`** — if ImportConfirmView shows a map preview, use `Marker`
9. **`.sheet()` not `.fullScreenCover()`** — ImportConfirmView and KMZImportReviewView are sheets
10. **No `@Attribute(.unique)`** — CloudKit incompatible; dedup at application layer
11. **Location permission not requested in import flow** — user provides URL; no location access needed for URL extraction

---

## Sources

### Primary (HIGH confidence)
- Apple Developer Documentation: `LPMetadataProvider` — startFetchingMetadata(for:) async API shape confirmed [CITED]
- Apple Developer Documentation: `NLTagger` — .nameType scheme, .placeName tag, enumerateTags API confirmed [CITED]
- Apple Developer Documentation: `ScenePhase.active` — iOS 17+ onChange(of:) two-param API confirmed [CITED]
- Apple Developer Documentation: App Groups Entitlement / Configuring App Groups — both targets must have entitlement [CITED]
- Apple Developer Documentation: NSExtensionActivationRule / NSExtensionActivationSupportsWebURLWithMaxCount [CITED]
- Apple Developer Documentation: KML 2.2 Reference (developers.google.com/kml/documentation/kmlreference) — coordinate order lon,lat,alt confirmed [CITED]
- Apple Developer Forums (Quinn "The Eskimo!"): iOS has no native ZIP API — confirmed [CITED: developer.apple.com/forums/thread/694893]
- Use Your Loaf — SwiftData Background Tasks: `@ModelActor` requires explicit `try context.save()` [CITED]
- Apple KMLViewer-Swift sample: XMLParserDelegate state machine pattern [CITED]

### Secondary (MEDIUM confidence)
- Mozilla Firefox iOS issue #27950: LPMetadataProvider main-thread requirement confirmed via runtime crash analysis [CITED]
- Alexander Weiss blog (2023): LPMetadataProvider returns title, url, imageProvider, iconProvider; MainActor caveat noted [CITED]
- Sam Merrell blog (2024): NSExtensionActivationSupportsWebURLWithMaxCount = 1 for URL-only share extension [CITED]
- Henri Bredt blog (2023): ShareViewController pattern with UTType.url.identifier and completeRequest() [CITED]

### Tertiary (LOW confidence / ASSUMED)
- TikTok og:title behavior in LPMetadataProvider — empirically unconfirmed; must be tested on device [ASSUMED: A1]
- Google Maps KMZ DEFLATE decompression via NSData.decompressed(using: .zlib) — needs device validation [ASSUMED: A2]
- CLLocationCoordinate2D Sendable in Swift 6 — highly likely (struct of Doubles) but not explicitly verified [ASSUMED: A3]
- KML category signal mapping from styleUrl fragment text [ASSUMED: A4]

---

## Metadata

**Confidence breakdown:**
- Share Extension setup: HIGH — entitlements, Info.plist keys, NSItemProvider URL loading are well-documented
- LPMetadataProvider behavior: MEDIUM — API shape HIGH, TikTok/Instagram content LOW
- NLTagger .nameType extraction: HIGH — official API; behavior on travel captions is MEDIUM
- MKLocalSearch reuse: HIGH — already implemented and tested in existing codebase
- KMZ ZIP unpacking (no library): MEDIUM — binary format documented; DEFLATE fallback ASSUMED
- KML XMLParser: HIGH — SAX delegate pattern from Apple sample; coordinate order KML 2.2 spec
- @ModelActor background save: HIGH — explicitly documented pattern with confirmed explicit save requirement
- SchemaV3 migration: HIGH — same pattern as V1→V2, already proven in project

**Research date:** 2026-05-29
**Valid until:** 2026-06-28 (30 days; all APIs are stable iOS system frameworks on released iOS versions; LPMetadataProvider behavior on TikTok URLs may change faster)
