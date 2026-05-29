# Phase 4: Import & Capture - Pattern Map

**Mapped:** 2026-05-29
**Files analyzed:** 17 (14 new, 3 modified)
**Analogs found:** 17 / 17

---

## File Classification

| New/Modified File | Role | Data Flow | Closest Analog | Match Quality |
|---|---|---|---|---|
| `TripTrackerShareExtension/ShareViewController.swift` | service (thin trigger, UIViewController) | event-driven | `TripTracker/Core/SyncStatusManager.swift` (App Group write pattern from RESEARCH.md) | partial — pattern from research |
| `TripTrackerShareExtension/Info.plist` | config | — | `TripTracker/App/TripTrackerApp.swift` (bundle config) | config-match |
| `TripTrackerShareExtension/TripTrackerShareExtension.entitlements` | config | — | `TripTracker.entitlements` (main app entitlements) | exact-shape |
| `TripTracker/Services/URLExtractionService.swift` | service | request-response | `TripTracker/Services/NPSDataActor.swift` | role-match |
| `TripTracker/Services/KMZParser.swift` | utility | transform | `TripTracker/Features/Tracking/GeoJSONLoader.swift` | role-match |
| `TripTracker/Services/ImportQueueManager.swift` | service | event-driven | `TripTracker/Core/SyncStatusManager.swift` | exact |
| `TripTracker/Features/Capture/ImportConfirmView.swift` | component | request-response | `TripTracker/Features/Capture/AddPlaceConfirmView.swift` | exact |
| `TripTracker/Features/Capture/KMZImportReviewView.swift` | component | batch | `TripTracker/Features/Capture/AddPlaceConfirmView.swift` + `TripTracker/Features/Places/PlacesView.swift` | role-match |
| `TripTracker/Models/SchemaV3.swift` | model | CRUD | `TripTracker/Models/SchemaV2.swift` | exact |
| `TripTrackerTests/ImportTests/URLExtractionTests.swift` | test | request-response | `TripTrackerTests/CoreSaveLoopTests/AddPlaceViewModelTests.swift` | exact |
| `TripTrackerTests/ImportTests/ConfidenceClassificationTests.swift` | test | transform | `TripTrackerTests/CoreSaveLoopTests/DuplicateDetectionTests.swift` | exact |
| `TripTrackerTests/ImportTests/KMLParserTests.swift` | test | transform | `TripTrackerTests/TrackingTests/NPSParserTests.swift` | exact |
| `TripTrackerTests/ImportTests/KMLCategoryMappingTests.swift` | test | transform | `TripTrackerTests/TrackingTests/NPSParserTests.swift` | exact |
| `TripTrackerTests/ImportTests/ImportQueueManagerTests.swift` | test | event-driven | `TripTrackerTests/FoundationTests/SyncStatusManagerTests.swift` | exact |
| `TripTracker/Services/ImportService.swift` (modify) | service protocol | request-response | existing file | self-referential |
| `TripTracker/Models/PlaceEnums.swift` (modify) | model | — | existing file | self-referential |
| `TripTracker/App/RootView.swift` (modify) | component | event-driven | existing file + `SyncStatusManager.swift` pattern | self-referential |
| `TripTracker/App/TripTrackerApp.swift` (modify) | config/app | — | existing file (V1→V2 bump already in place) | self-referential |

---

## Pattern Assignments

### `TripTrackerShareExtension/ShareViewController.swift` (service, event-driven)

**Analog:** RESEARCH.md Pattern 1 (no close codebase analog exists — extension is a new Xcode target)
**Closest structural reference in codebase:** `TripTracker/Core/SyncStatusManager.swift` for the UserDefaults(suiteName:) write pattern

**File header / target isolation comment:**
```swift
// TripTrackerShareExtension/ShareViewController.swift
// Share Extension ONLY. Never import SwiftData or ModelContainer here.
// Extension sandbox prevents CloudKit access. All logic belongs in main app.
```

**Imports pattern:**
```swift
import UIKit
import UniformTypeIdentifiers
```

**Core pattern** (from RESEARCH.md Pattern 1, verified against project's UserDefaults usage in SyncStatusManager):
```swift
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
        // UTType.url.identifier = "public.url" — NOT the deprecated kUTTypeURL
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
    }

    private func finish() {
        extensionContext?.completeRequest(returningItems: [], completionHandler: nil)
    }
}
```

**Key constraints to enforce:**
- No SwiftData, no ModelContainer, no service imports in this file
- No UI shown — viewDidLoad runs, enqueues, calls finish() and exits
- Use `UTType.url.identifier`, not the deprecated `kUTTypeURL` string constant

---

### `TripTrackerShareExtension/Info.plist` (config)

**Analog:** Project's existing `Info.plist` shape; NSExtension key structure from RESEARCH.md Pattern 1

**NSExtension block to copy exactly:**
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

**Note:** `NSExtensionActivationSupportsWebURLWithMaxCount = 1` restricts the extension to URL-type items only. This prevents the extension from appearing in non-URL share contexts.

---

### `TripTrackerShareExtension/TripTrackerShareExtension.entitlements` (config)

**Analog:** Main app's `TripTracker.entitlements` for shape; App Groups entitlement is new to both targets

**Both targets must share this entitlement block:**
```xml
<key>com.apple.security.application-groups</key>
<array>
    <string>group.lauterstar.TripTracker</string>
</array>
```

**Current `TripTracker.entitlements` already contains:** `aps-environment`, `com.apple.developer.apple-pay`, `com.apple.developer.applesignin`, CloudKit container identifiers. The App Groups entry is ADDITIVE — it does not replace any existing entitlement.

---

### `TripTracker/Services/URLExtractionService.swift` (service, request-response)

**Analog:** `TripTracker/Services/NPSDataActor.swift`

**Why:** Both are concrete service implementations (conforming to a protocol), both do async work (network/framework call), both need strict actor isolation under Swift 6. NPSDataActor uses `@ModelActor`; URLExtractionService uses `@MainActor` (because LPMetadataProvider requires main thread, same rationale as AddPlaceViewModel).

**Imports pattern** (NPSDataActor.swift lines 1-5, adapted):
```swift
import Foundation
import LinkPresentation
import NaturalLanguage
import MapKit
```

**Protocol conformance + actor isolation pattern** (NPSDataActor.swift lines 84-85, adapted):
```swift
@MainActor
final class URLExtractionService: ImportService {
    // @MainActor required: LPMetadataProvider internally creates WKWebView (main-thread only).
    // Same isolation model as AddPlaceViewModel.
}
```

**Core async pattern** (NPSDataActor.swift lines 102-131, adapted to LPMetadataProvider):
```swift
func extractPlace(from url: URL) async throws -> ImportedPlaceCandidate {
    let provider = LPMetadataProvider()
    provider.shouldFetchSubresources = false  // title-only; skip image data
    provider.timeout = 10

    let metadata = try await provider.startFetchingMetadata(for: url)
    let title = metadata.title ?? url.host ?? ""

    // NLTagger — create new instance per call (never store as property — Pitfall 6)
    let placeName = extractPlaceName(from: title) ?? title
    let geocodeResults = await geocode(placeName)
    let confidence = classifyConfidence(
        taggerFoundEntity: extractPlaceName(from: title) != nil,
        geocodedResult: geocodeResults.first
    )
    return ImportedPlaceCandidate(
        name: placeName,
        coordinate: geocodeResults.first.map {
            CLLocationCoordinate2D(latitude: $0.latitude ?? 0, longitude: $0.longitude ?? 0)
        },
        sourceURL: url,
        confidence: confidence
    )
}
```

**Static helper pattern for testability** (NPSDataActor.swift lines 186-188, adapted):
```swift
// extractPlaceName and classifyConfidence are static/nonisolated helpers
// so tests can call them without @MainActor context.
nonisolated static func extractPlaceName(from text: String) -> String? { ... }
nonisolated static func classifyConfidence(
    taggerFoundEntity: Bool,
    geocodedResult: PlaceLookupResult?
) -> ImportConfidence { ... }
```

**Error handling pattern** (NPSDataActor.swift lines 193-202, adapted):
```swift
enum URLExtractionError: Error, LocalizedError {
    case unreachable
    case noPlaceFound

    var errorDescription: String? {
        switch self {
        case .unreachable: "The URL could not be reached."
        case .noPlaceFound: "No place could be extracted from this URL."
        }
    }
}
```

---

### `TripTracker/Services/KMZParser.swift` (utility, transform)

**Analog:** `TripTracker/Features/Tracking/GeoJSONLoader.swift`

**Why:** Both are parsers that decode a binary/text geographic data format (GeoJSON vs KML/KMZ) into structured Swift value types for display. GeoJSONLoader uses a background `actor`; KMZParser should be a pure-Swift struct (value type) called from a background `Task{}` in the caller.

**Structural pattern** (GeoJSONLoader.swift lines 48-85, adapted to struct + synchronous):
```swift
// KMZParser is a pure struct — all methods are synchronous.
// Callers wrap in Task { } for background execution.
struct KMZParser {
    // No stored state — created per-parse

    func parse(kmzData: Data) throws -> [KMLPlacemark] {
        let kmlData = try KMZUnpacker.unpack(kmzData)
        return try parseKML(kmlData)
    }

    func parse(kmlData: Data) throws -> [KMLPlacemark] {
        return try parseKML(kmlData)
    }

    private func parseKML(_ data: Data) throws -> [KMLPlacemark] { ... }
}
```

**XMLParser delegate state machine pattern** (from RESEARCH.md Pattern 6, cross-referenced with GeoJSONLoader's decode loop at lines 152-175):
```swift
final class KMLParserDelegate: NSObject, XMLParserDelegate {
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
        case "name":      inName = true
        case "styleUrl":  inStyleUrl = true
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
            // Security: cap name length at 200 chars (consistent with AddPlaceViewModel save())
            let raw = buffer.trimmingCharacters(in: .whitespacesAndNewlines)
            current?.name = String(raw.prefix(200))
            inName = false
        case "styleUrl":
            current?.styleUrl = buffer.trimmingCharacters(in: .whitespacesAndNewlines)
            inStyleUrl = false
        case "coordinates" where inCoordinates:
            // KML: longitude,latitude[,altitude] — NOT lat,lon (Pitfall 8)
            let parts = buffer.trimmingCharacters(in: .whitespacesAndNewlines)
                              .components(separatedBy: ",")
            if parts.count >= 2,
               let lon = Double(parts[0].trimmingCharacters(in: .whitespaces)),
               let lat = Double(parts[1].trimmingCharacters(in: .whitespaces)) {
                // Security: validate coordinate range
                guard (-90...90).contains(lat), (-180...180).contains(lon) else { break }
                current?.latitude = lat
                current?.longitude = lon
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

**KMLPlacemark value type** (mirrors NPSPark pattern from NPSDataActor.swift lines 50-59):
```swift
struct KMLPlacemark: Sendable {
    var name: String = ""
    var latitude: Double?
    var longitude: Double?
    var styleUrl: String?
    var category: String?   // from ExtendedData if present

    var mappedPlaceType: PlaceType {
        KMZCategoryMapper.map(styleUrl: styleUrl, category: category)
    }
}
```

---

### `TripTracker/Services/ImportQueueManager.swift` (service, event-driven)

**Analog:** `TripTracker/Core/SyncStatusManager.swift`

**Why:** Exact structural match — both are `@Observable @MainActor final class`, both are backed by UserDefaults, both are injected via `.environment()` at app root, both expose read/write properties for observable state.

**Imports pattern** (SyncStatusManager.swift lines 1-11):
```swift
import Foundation
import Observation
```

**Class declaration + UserDefaults backing pattern** (SyncStatusManager.swift lines 16-31):
```swift
@Observable
@MainActor
final class ImportQueueManager {

    // MARK: - App Group Container

    private let defaults: UserDefaults?
    private let key = "pendingImportURLs"

    init(defaults: UserDefaults? = UserDefaults(suiteName: "group.lauterstar.TripTracker")) {
        self.defaults = defaults
    }
```

**Read/write pattern** (SyncStatusManager.swift lines 43-51, adapted to JSON-encoded array):
```swift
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
```

**Testable init pattern** (SyncStatusManager.swift lines 28-30 — injectable UserDefaults):
```swift
// Tests pass UserDefaults(suiteName: UUID().uuidString)! for isolation
// (same pattern as SyncStatusManagerTests.swift line 17)
init(defaults: UserDefaults? = UserDefaults(suiteName: "group.lauterstar.TripTracker")) {
    self.defaults = defaults
}
```

---

### `TripTracker/Features/Capture/ImportConfirmView.swift` (component, request-response)

**Analog:** `TripTracker/Features/Capture/AddPlaceConfirmView.swift`

**Why:** Exact sibling view — same feature folder, same purpose (confirm and save a place), same shared ViewModel (`AddPlaceViewModel`), same pattern for type picker chips, duplicate warning, and Save button. Differences are import-specific: confidence badge, source URL display, extraction loading state, and D-13 editable-by-default on low confidence.

**Imports pattern** (AddPlaceConfirmView.swift lines 1-14):
```swift
import SwiftUI
import SwiftData
import CoreLocation
```

**View struct declaration + stored props pattern** (AddPlaceConfirmView.swift lines 16-27):
```swift
struct ImportConfirmView: View {
    let sourceURL: URL
    @Bindable var viewModel: AddPlaceViewModel
    let onDismiss: () -> Void
    @Environment(\.theme) private var theme
    @Query private var allPlaces: [SavedPlace]
    @State private var candidate: ImportedPlaceCandidate? = nil
    @State private var isExtracting: Bool = true
    @State private var placeName: String = ""
    @State private var selectedType: PlaceType = .activity
    @State private var showDuplicateWarning: Bool = false
    @State private var nearbyDuplicate: SavedPlace? = nil
```

**Loading state pattern** (PlaceSearchView.swift lines 105-112 overlay pattern):
```swift
// Show sheet immediately with loading state while extraction runs (D-03)
.task {
    do {
        candidate = try await extractionService.extractPlace(from: sourceURL)
        placeName = candidate?.name ?? ""
        selectedType = candidate.map { inferType(from: $0) } ?? .activity
    } catch {
        // D-04 fallback: show manual entry with source URL pre-filled
        candidate = nil
    }
    isExtracting = false
}
.overlay {
    if isExtracting {
        ProgressView()
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(theme.colors.surface.opacity(0.5))
    }
}
```

**Confidence badge pill pattern** (new — no exact codebase analog; use theme colors):
```swift
// Confidence pill immediately below extracted name field (D-12)
if let confidence = candidate?.confidence {
    Text(confidence.localizedLabel)
        .font(theme.typography.caption)
        .padding(.horizontal, theme.spacing.m)
        .padding(.vertical, theme.spacing.xs)
        .background(
            Capsule().fill(confidenceColor(confidence).opacity(0.15))
        )
        .overlay(
            Capsule().strokeBorder(confidenceColor(confidence), lineWidth: 1)
        )
        .foregroundStyle(confidenceColor(confidence))
}
```

**Duplicate warning inline block pattern** (AddPlaceConfirmView.swift lines 97-133 — copy exactly):
```swift
if let nearby = nearbyDuplicate, showDuplicateWarning {
    VStack(alignment: .leading, spacing: theme.spacing.s) {
        Text("A place called \"\(nearby.name)\" is nearby. Save anyway?")
            .font(theme.typography.callout)
            .foregroundStyle(theme.colors.textPrimary)
        HStack {
            Button("Save anyway") {
                Task { await performSave(skipDuplicateCheck: true) }
            }
            .font(theme.typography.caption)
            .foregroundStyle(theme.colors.textPrimary)
            Spacer()
            Button("View existing") { onViewExisting(nearby) }
                .font(theme.typography.caption)
                .foregroundStyle(theme.colors.accent)
        }
    }
    .padding(theme.spacing.m)
    .background(theme.colors.warning.opacity(0.12))
    .overlay(
        RoundedRectangle(cornerRadius: theme.radii.md, style: .continuous)
            .strokeBorder(theme.colors.warning, lineWidth: 1)
    )
    .clipShape(RoundedRectangle(cornerRadius: theme.radii.md, style: .continuous))
}
```

**Save button pattern** (AddPlaceConfirmView.swift lines 136-169 — copy pattern, adapt guard):
```swift
Button {
    Task { await performSave(skipDuplicateCheck: false) }
} label: {
    if viewModel.isSaving {
        ProgressView().frame(maxWidth: .infinity)
    } else {
        Text("Save Place")
            .font(theme.typography.headline)
            .foregroundStyle(theme.colors.background)
            .frame(maxWidth: .infinity)
            .padding(.vertical, theme.spacing.l)
    }
}
.background(
    RoundedRectangle(cornerRadius: theme.radii.md, style: .continuous)
        .fill(canSave ? theme.colors.accent : theme.colors.border)
)
.disabled(!canSave || viewModel.isSaving)
```

**performSave pattern** (AddPlaceConfirmView.swift lines 187-204 — copy exactly, extend for sourceURL/sourceKind):
```swift
private func performSave(skipDuplicateCheck: Bool) async {
    guard let coord = candidate?.coordinate else { return }
    let name = placeName.trimmingCharacters(in: .whitespaces)
    guard !name.isEmpty, name.count <= 200 else { return }

    if !skipDuplicateCheck {
        let clCoord = CLLocationCoordinate2D(latitude: coord.latitude, longitude: coord.longitude)
        if let duplicate = viewModel.checkForDuplicate(coordinate: clCoord, in: allPlaces) {
            nearbyDuplicate = duplicate
            showDuplicateWarning = true
            return
        }
    }

    let saved = await viewModel.save(
        name: name,
        type: selectedType,
        latitude: coord.latitude,
        longitude: coord.longitude,
        sourceURL: sourceURL,
        sourceKind: inferSourceKind(from: sourceURL)
    )
    if saved { onDismiss() }
}
```

**Sheet presentation rule** (from CONTEXT.md D-13 / phase 02 CONTEXT D-13): Use `.sheet()` not `.fullScreenCover()`.

---

### `TripTracker/Features/Capture/KMZImportReviewView.swift` (component, batch)

**Analog:** `TripTracker/Features/Capture/AddPlaceConfirmView.swift` (sheet + save button structure) + `TripTracker/Features/Places/PlacesView.swift` (list-with-rows structure)

**Why:** A sheet with a scrollable list of rows and a bottom action button. The save pattern (confirmation before write, duplicate badge inline) mirrors AddPlaceConfirmView. The row rendering of a named list mirrors PlacesView.

**Imports pattern:**
```swift
import SwiftUI
import SwiftData
import CoreLocation
```

**View declaration + state:**
```swift
struct KMZImportReviewView: View {
    let placemarks: [KMLPlacemark]
    @Bindable var viewModel: AddPlaceViewModel
    let onDismiss: () -> Void
    @Environment(\.theme) private var theme
    @Query private var allPlaces: [SavedPlace]
    @State private var selectedIndices: Set<Int>
    @State private var isImporting: Bool = false

    init(placemarks: [KMLPlacemark], viewModel: AddPlaceViewModel, onDismiss: @escaping () -> Void) {
        self.placemarks = placemarks
        self.viewModel = viewModel
        self.onDismiss = onDismiss
        // Default: all selected (D-08)
        _selectedIndices = State(initialValue: Set(placemarks.indices))
    }
```

**Select-all toggle pattern** (no exact analog — new pattern; use Toggle with binding):
```swift
// Select-all / deselect-all toggle (D-08)
Toggle(isOn: Binding(
    get: { selectedIndices.count == placemarks.count },
    set: { all in
        selectedIndices = all ? Set(placemarks.indices) : []
    }
)) {
    Text("Select All")
        .font(theme.typography.body)
        .foregroundStyle(theme.colors.textPrimary)
}
.tint(theme.colors.accent)
.listRowBackground(theme.colors.surface)
```

**Duplicate badge inline pattern** (D-09 — mirrors AddPlaceConfirmView warning block, reduced to badge only):
```swift
ForEach(Array(placemarks.enumerated()), id: \.offset) { index, placemark in
    let isDuplicate = isDuplicate(placemark)
    HStack {
        Toggle("", isOn: Binding(
            get: { selectedIndices.contains(index) },
            set: { checked in
                if checked { selectedIndices.insert(index) }
                else { selectedIndices.remove(index) }
            }
        ))
        .labelsHidden()
        .tint(theme.colors.accent)

        VStack(alignment: .leading, spacing: theme.spacing.xs) {
            Text(placemark.name)
                .font(theme.typography.body)
                .foregroundStyle(theme.colors.textPrimary)
            if isDuplicate {
                Text("Possible duplicate")
                    .font(theme.typography.caption)
                    .foregroundStyle(theme.colors.warning)
            }
        }
        Spacer()
        Text(placemark.mappedPlaceType.displayName)
            .font(theme.typography.caption)
            .foregroundStyle(theme.colors.textSecondary)
    }
    .listRowBackground(theme.colors.surface)
}
```

**Batch save button pattern** (AddPlaceConfirmView.swift lines 136-169, adapted for batch count):
```swift
Button {
    Task { await importSelected() }
} label: {
    if isImporting {
        ProgressView().frame(maxWidth: .infinity)
    } else {
        Text("Import \(selectedIndices.count) Places")
            .font(theme.typography.headline)
            .foregroundStyle(theme.colors.background)
            .frame(maxWidth: .infinity)
            .padding(.vertical, theme.spacing.l)
    }
}
.background(
    RoundedRectangle(cornerRadius: theme.radii.md, style: .continuous)
        .fill(selectedIndices.isEmpty ? theme.colors.border : theme.colors.accent)
)
.disabled(selectedIndices.isEmpty || isImporting)
```

---

### `TripTracker/Models/SchemaV3.swift` (model, CRUD)

**Analog:** `TripTracker/Models/SchemaV2.swift`

**Why:** Exact same pattern — frozen copy of previous schema version + new models list. The V1→V2 and V2→V3 migration follow the same plan-less additive pattern. Copy SchemaV2.swift's structure verbatim, bumping version and adding `.kmzImport` to the enum comment.

**File header comment pattern** (SchemaV2.swift lines 1-15 — copy and adapt):
```swift
//
//  SchemaV3.swift
//  TripTracker
//
//  V3 VersionedSchema. Adds PlaceSourceKind.kmzImport raw value ("kmzImport").
//  SavedPlace is a FROZEN copy of SchemaV2.SavedPlace — identical field names + defaults.
//  Uses plan-less additive migration — never pass migrationPlan: to ModelContainer.
//  (FitnessTracker Schema Migration Playbook in project memory)
//
//  CRITICAL RULES (CloudKit compatibility):
//  - Unique attributes incompatible with CloudKit — none used here
//  - All non-optional properties MUST have property-level defaults
//  - No .deleteRule: .deny on any relationship
//  - SavedPlace is a FROZEN copy of SchemaV2.SavedPlace — identical field names + defaults
//
```

**VersionedSchema enum pattern** (SchemaV2.swift lines 20-31 — increment version only):
```swift
enum SchemaV3: VersionedSchema {
    static let versionIdentifier = Schema.Version(3, 0, 0)

    static var models: [any PersistentModel.Type] {
        [
            SchemaV3.SavedPlace.self,
            SchemaV3.NationalPark.self,
            SchemaV3.Trail.self,
            SchemaV3.CompletionRecord.self
        ]
    }
}
```

**FROZEN SavedPlace copy pattern** (SchemaV2.swift lines 36-119 — copy field-for-field, no changes to fields):
```swift
extension SchemaV3 {
    /// FROZEN copy of SchemaV2.SavedPlace.
    /// Field names, defaults, and init signature MUST remain identical to V2.
    @Model
    final class SavedPlace {
        var id: UUID = UUID()
        var name: String = ""
        var typeRaw: String = "other"
        // ... identical fields ...
        var sourceKindRaw: String = "manual"
        // ... etc — copy every field exactly from SchemaV2.SavedPlace ...
    }
    // NationalPark, Trail, CompletionRecord — FROZEN copies of V2 versions
}
```

**Typealias pattern** (SchemaV2.swift lines 199-206 — update all to SchemaV3):
```swift
typealias SavedPlace = SchemaV3.SavedPlace
typealias NationalPark = SchemaV3.NationalPark
typealias Trail = SchemaV3.Trail
typealias CompletionRecord = SchemaV3.CompletionRecord
```

---

### `TripTracker/Services/ImportService.swift` (modify — protocol refactor)

**Analog:** Self — refactor of existing file. Follow the existing `PlaceLookupResult: Sendable` pattern from `PlaceLookupService.swift` for the enum.

**Replace `confidence: Double` with `ImportConfidence` enum** (follow PlaceEnums.swift lines 11-48 pattern for enum shape):
```swift
/// Confidence tier for URL import extraction. Replaces the Double field.
/// Sendable so candidates can cross actor boundaries without compiler warnings.
enum ImportConfidence: String, Sendable, CaseIterable {
    case high
    case medium
    case low

    var localizedLabel: String {
        switch self {
        case .high:   "High confidence"
        case .medium: "Medium confidence"
        case .low:    "Low confidence — verify below"
        }
    }
}

/// Add coordinate field (was missing from V1 stub).
/// CLLocationCoordinate2D is Sendable (struct of two Doubles).
struct ImportedPlaceCandidate: Sendable {
    let name: String
    let coordinate: CLLocationCoordinate2D?   // nil when extraction fails (D-04 fallback)
    let sourceURL: URL
    let confidence: ImportConfidence
}
```

**Protocol signature stays unchanged** — only the return type's `confidence` field changes.

---

### `TripTracker/Models/PlaceEnums.swift` (modify — add case)

**Analog:** Self — additive change. Follow the exact pattern of existing `PlaceSourceKind` cases.

**Add case to existing enum** (PlaceEnums.swift lines 51-62 — append one case):
```swift
enum PlaceSourceKind: String, CaseIterable, Codable, Sendable {
    case manual
    case shareSheet
    case url
    case screenshot
    case googleMaps
    case tiktok
    case instagram
    case youtube
    case blog
    case unknown
    case kmzImport   // NEW: added in SchemaV3 for KMZ/KML file import
}
```

**No other changes to this file.** The raw value `"kmzImport"` is automatically the String rawValue. The SchemaV3 frozen SavedPlace copy will handle migration compatibility.

---

### `TripTracker/App/RootView.swift` (modify — add scenePhase handler)

**Analog:** Self — additive change. Pattern for `.onChange` from RESEARCH.md Pattern 2. Pattern for `.task{}` and `.overlay{}` from existing RootView.swift lines 37-47.

**Add scenePhase import and state** (after existing `@Environment` declarations, RootView.swift lines 9-13):
```swift
@Environment(\.scenePhase) private var scenePhase
@State private var pendingImportURL: URL? = nil
```

**Add onChange handler + sheet** (after existing `.overlay` modifier, RootView.swift lines 42-47):
```swift
// iOS 17+ two-parameter form — required for iOS 26 floor target (Pitfall 5)
.onChange(of: scenePhase) { _, newPhase in
    if newPhase == .active {
        pendingImportURL = importQueueManager.dequeueFirst()
    }
}
.sheet(item: $pendingImportURL) { url in
    ImportConfirmView(sourceURL: url) {
        // On dismiss: check for next pending URL (D-02 FIFO queue drain)
        pendingImportURL = importQueueManager.dequeueFirst()
    }
}
```

**ImportQueueManager injection** (follow SyncStatusManager pattern — add to environment in TripTrackerApp.swift):
```swift
// In RootView body, alongside existing @Environment declarations:
@Environment(ImportQueueManager.self) private var importQueueManager
```

---

### `TripTracker/App/TripTrackerApp.swift` (modify — schema bump + environment)

**Analog:** Self — two additive changes following existing patterns.

**Schema bump** (TripTrackerApp.swift line 17 — one line change):
```swift
// Change:
let schema = Schema(SchemaV2.models)
// To:
let schema = Schema(SchemaV3.models)
```

**Test environment guard** (TripTrackerApp.swift lines 29-32 — update both fallback lines):
```swift
if let c = try? ModelContainer(for: schema, configurations: [memConfig]) { return c }
if let c = try? ModelContainer(for: SchemaV3.SavedPlace.self) { return c }
```

**Add ImportQueueManager to app state** (TripTrackerApp.swift lines 12-14 — add one `@State`):
```swift
@State private var importQueueManager = ImportQueueManager()
```

**Inject into environment** (TripTrackerApp.swift line 57 — add alongside existing injections):
```swift
.environment(importQueueManager)
```

---

### `TripTrackerTests/ImportTests/URLExtractionTests.swift` (test, request-response)

**Analog:** `TripTrackerTests/CoreSaveLoopTests/AddPlaceViewModelTests.swift`

**Why:** Same test framework (Swift Testing), same `@testable import TripTracker`, same `@MainActor struct` wrapping. URLExtractionService is `@MainActor`, so tests must be too.

**Test file structure pattern** (AddPlaceViewModelTests.swift lines 1-7):
```swift
import Testing
import CoreLocation
@testable import TripTracker

@MainActor
struct URLExtractionTests {
    // Tests for URLExtractionService static helpers (nonisolated — no @MainActor hop needed)
    // and MockImportService-based integration tests

    @Test func extractPlaceNameFindsKnownLocation() {
        let result = URLExtractionService.extractPlaceName(
            from: "Beautiful views at Antelope Canyon Arizona"
        )
        #expect(result != nil)
    }

    @Test func classifyConfidenceHighWhenBothHit() {
        let mockResult = PlaceLookupResult(
            name: "Antelope Canyon", latitude: 36.86, longitude: -111.37,
            locality: "Page", region: "AZ", country: "US"
        )
        let confidence = URLExtractionService.classifyConfidence(
            taggerFoundEntity: true,
            geocodedResult: mockResult
        )
        #expect(confidence == .high)
    }
}
```

---

### `TripTrackerTests/ImportTests/ConfidenceClassificationTests.swift` (test, transform)

**Analog:** `TripTrackerTests/CoreSaveLoopTests/DuplicateDetectionTests.swift`

**Why:** Both test pure functions (nonisolated/static) with no async, no actor context. `checkForDuplicate` and `classifyConfidence` are both injectable pure functions tested with a plain struct instance.

**Test file structure pattern** (DuplicateDetectionTests.swift lines 1-7):
```swift
import Testing
@testable import TripTracker

struct ConfidenceClassificationTests {
    // No @MainActor needed — classifyConfidence is a nonisolated static function

    @Test func highWhenTaggerAndGeocode() {
        let mockResult = PlaceLookupResult(name: "x", latitude: 1, longitude: 1,
                                           locality: nil, region: nil, country: nil)
        let c = URLExtractionService.classifyConfidence(
            taggerFoundEntity: true, geocodedResult: mockResult
        )
        #expect(c == .high)
    }

    @Test func lowWhenGeocodedButNoTagger() {
        let mockResult = PlaceLookupResult(name: "x", latitude: 1, longitude: 1,
                                           locality: nil, region: nil, country: nil)
        let c = URLExtractionService.classifyConfidence(
            taggerFoundEntity: false, geocodedResult: mockResult
        )
        #expect(c == .low)
    }
}
```

---

### `TripTrackerTests/ImportTests/KMLParserTests.swift` (test, transform)

**Analog:** `TripTrackerTests/TrackingTests/NPSParserTests.swift`

**Why:** Exact structural match — both test a static/nonisolated parser against a bundled fixture (NPSParserTests uses inline JSON; KMLParserTests should use a fixture file in `ImportTests/Fixtures/`). Both use in-memory SwiftData containers for any persistence assertions.

**Test file structure pattern** (NPSParserTests.swift lines 1-18):
```swift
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
```

---

### `TripTrackerTests/ImportTests/KMLCategoryMappingTests.swift` (test, transform)

**Analog:** `TripTrackerTests/TrackingTests/NPSParserTests.swift` (pure function test shape)

**Test file structure pattern:**
```swift
import Testing
@testable import TripTracker

struct KMLCategoryMappingTests {
    // No @MainActor — KMZCategoryMapper is a pure nonisolated helper

    @Test func restaurantStyleUrlMapsToFood() {
        let type = KMZCategoryMapper.map(styleUrl: "#icon-restaurant-red", category: nil)
        #expect(type == .restaurant)
    }

    @Test func unknownStyleUrlDefaultsToActivity() {
        let type = KMZCategoryMapper.map(styleUrl: "#icon-9999-unknown", category: nil)
        #expect(type == .activity)
    }

    @Test func nilInputsDefaultToActivity() {
        let type = KMZCategoryMapper.map(styleUrl: nil, category: nil)
        #expect(type == .activity)
    }
}
```

---

### `TripTrackerTests/ImportTests/ImportQueueManagerTests.swift` (test, event-driven)

**Analog:** `TripTrackerTests/FoundationTests/SyncStatusManagerTests.swift`

**Why:** Exact structural match — both test an `@Observable @MainActor` manager backed by UserDefaults. SyncStatusManagerTests uses `UserDefaults(suiteName: UUID().uuidString)!` to create an isolated test suite; ImportQueueManagerTests does the same.

**Test file structure pattern** (SyncStatusManagerTests.swift lines 1-42):
```swift
import Foundation
import Testing
@testable import TripTracker

@MainActor
struct ImportQueueManagerTests {

    private func makeManager() -> ImportQueueManager {
        // Isolated suite per test — never touches "group.lauterstar.TripTracker"
        ImportQueueManager(defaults: UserDefaults(suiteName: UUID().uuidString))
    }

    @Test func emptyQueueReturnsNilOnDequeue() {
        let manager = makeManager()
        #expect(manager.dequeueFirst() == nil)
    }

    @Test func enqueueViaShareExtensionPathAndDequeue() throws {
        let manager = makeManager()
        // Simulate what ShareViewController writes
        let url = URL(string: "https://www.tiktok.com/@user/video/123")!
        // Write via the same UserDefaults(suiteName:) path the extension uses
        let defaults = UserDefaults(suiteName: manager.testSuiteName)
        let encoded = try JSONEncoder().encode([url.absoluteString])
        defaults?.set(encoded, forKey: "pendingImportURLs")

        let dequeued = manager.dequeueFirst()
        #expect(dequeued == url)
        #expect(manager.dequeueFirst() == nil)  // queue now empty
    }

    @Test func fifoOrderPreserved() throws {
        let manager = makeManager()
        // Directly enqueue two URLs via the queue's internal write method
        // (expose a testable enqueue(url:) method on ImportQueueManager for this)
        manager.enqueue(URL(string: "https://first.com")!)
        manager.enqueue(URL(string: "https://second.com")!)
        #expect(manager.dequeueFirst()?.absoluteString == "https://first.com")
        #expect(manager.dequeueFirst()?.absoluteString == "https://second.com")
    }
}
```

**Note:** `ImportQueueManager` needs a `testSuiteName: String` property and a `enqueue(_:)` method (internal visibility) to support these tests — expose them with `internal` access, not `private`.

---

## Shared Patterns

### `@Observable @MainActor` Pattern
**Source:** `TripTracker/Core/SyncStatusManager.swift` (lines 16-18)
**Apply to:** `ImportQueueManager`
```swift
@Observable
@MainActor
final class ClassName {
```

### Raw-String Enum + Computed Property Pattern
**Source:** `TripTracker/Models/SchemaV2.swift` (lines 100-118)
**Apply to:** `SchemaV3.SavedPlace` (all enum-backed raw fields)
```swift
var typeRaw: String = "other"

var type: PlaceType {
    get { PlaceType(rawValue: typeRaw) ?? .other }
    set { typeRaw = newValue.rawValue }
}
```

### Property-Level Defaults (CloudKit Compatibility)
**Source:** `TripTracker/Models/SchemaV2.swift` (lines 44-60)
**Apply to:** `SchemaV3.SavedPlace` (every `@Model` field)
```swift
// ALL non-optional properties must have property-level defaults.
// No property is allowed to have ONLY an init parameter default.
var id: UUID = UUID()
var name: String = ""
var typeRaw: String = "other"
var sourceKindRaw: String = "manual"
```

### Plan-Less ModelContainer (Never `migrationPlan:`)
**Source:** `TripTracker/App/TripTrackerApp.swift` (lines 16-48)
**Apply to:** `TripTrackerApp.swift` SchemaV3 update
```swift
// NEVER: ModelContainer(for: schema, migrationPlan: ..., configurations: [...])
// ALWAYS: ModelContainer(for: schema, configurations: [...])
let schema = Schema(SchemaV3.models)
let cloudConfig = ModelConfiguration(schema: schema, cloudKitDatabase: .automatic)
let container = try? ModelContainer(for: schema, configurations: [cloudConfig])
```

### `@ModelActor` Explicit Save Pattern
**Source:** `TripTracker/Services/NPSDataActor.swift` (lines 170-171)
**Apply to:** `ImportBatchActor` in `KMZImportReviewView.swift` (or a dedicated actor file)
```swift
// Background contexts do NOT autosave (Pitfall 7)
modelContext.insert(model)
try modelContext.save()  // REQUIRED — never omit
```

### Theme Token Usage in Views
**Source:** `TripTracker/Features/Capture/AddPlaceConfirmView.swift` (lines 44-57)
**Apply to:** `ImportConfirmView`, `KMZImportReviewView`
```swift
@Environment(\.theme) private var theme

// Always use theme tokens — never hardcode colors, radii, or spacing
.font(theme.typography.body)
.foregroundStyle(theme.colors.textPrimary)
.background(theme.colors.surface)
.padding(.horizontal, theme.spacing.l)
```

### `.sheet()` Not `.fullScreenCover()`
**Source:** Phase 02 CONTEXT.md D-13 (locked decision)
**Apply to:** `ImportConfirmView` presentation in `RootView`, `KMZImportReviewView` presentation
```swift
// ALWAYS .sheet(), NEVER .fullScreenCover()
.sheet(item: $pendingImportURL) { url in
    ImportConfirmView(sourceURL: url) { ... }
}
```

### `onChange(of:)` Two-Parameter Form (iOS 17+)
**Source:** `TripTracker/Features/Capture/PlaceSearchView.swift` (line 102)
**Apply to:** `RootView.swift` scenePhase handler
```swift
// iOS 17+ two-parameter form — project targets iOS 26 floor
.onChange(of: scenePhase) { _, newPhase in
    // ...
}
```

### Swift Testing Test Structure
**Source:** `TripTrackerTests/CoreSaveLoopTests/AddPlaceViewModelTests.swift` (lines 1-7)
**Apply to:** All `ImportTests/` test files
```swift
import Testing
import SwiftData        // only if persistence testing
@testable import TripTracker

@MainActor              // required when testing @MainActor types
struct TestGroupName {
    @Test func testDescription() async throws {
        // ...
    }
}
```

### Sendable Value Types for Cross-Actor Data
**Source:** `TripTracker/Services/PlaceLookupService.swift` (lines 16-29)
**Apply to:** `KMLPlacemark`, `ImportedPlaceCandidate` (refactored)
```swift
struct ValueType: Sendable {
    let field: String
    let optionalField: Double?
    // All fields are value types — no class references
}
```

---

## No Analog Found

No files in Phase 4 are entirely without analog. The closest to "no analog" is `ShareViewController.swift` — the project has no existing UIViewController files (it is a SwiftUI-only app). However, the RESEARCH.md provides a complete, verified pattern for it, and its UserDefaults write logic is directly analogous to `SyncStatusManager`'s UserDefaults usage.

| File | Note |
|------|------|
| `TripTrackerShareExtension/ShareViewController.swift` | Only UIViewController in the project; RESEARCH.md Pattern 1 is the authoritative reference. UserDefaults write pattern from `SyncStatusManager`. |
| `TripTrackerShareExtension/Info.plist` | Extension NSExtension config has no codebase analog; use RESEARCH.md Pattern 1 verbatim. |

---

## Metadata

**Analog search scope:** `TripTracker/` (all Swift source), `TripTrackerTests/` (all Swift tests)
**Files scanned:** 44 Swift source files
**Pattern extraction date:** 2026-05-29
