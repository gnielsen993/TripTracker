# Phase 5: Trip Planning — Pattern Map

**Mapped:** 2026-06-18
**Files analyzed:** 20 new/modified files
**Analogs found:** 18 / 20

---

## File Classification

| New/Modified File | Role | Data Flow | Closest Analog | Match Quality |
|-------------------|------|-----------|----------------|---------------|
| `TripTracker/Services/PlannerEngine.swift` | service/protocol | request-response | `TripTracker/Services/PlannerEngine.swift` (self — extend) | exact |
| `TripTracker/Services/RoutingService.swift` | service/protocol | request-response | `TripTracker/Services/NPSDataActor.swift` (protocol shape) | role-match |
| `TripTracker/Services/MapExportService.swift` | service/utility | transform | `TripTracker/Services/URLExtractionService.swift` (pure function pattern) | role-match |
| `TripTracker/Services/TripPlanActor.swift` | service/actor | CRUD | `TripTracker/Services/ImportBatchActor.swift` | exact |
| `TripTracker/Core/FeasibilityEngine.swift` | utility | transform | `TripTracker/Services/KMZParser.swift` (pure-function file) | role-match |
| `TripTracker/Models/SchemaV4.swift` | model | CRUD | `TripTracker/Models/SchemaV3.swift` | exact |
| `TripTracker/App/TripTrackerApp.swift` | config | CRUD | `TripTracker/App/TripTrackerApp.swift` (self — modify) | exact |
| `TripTracker/Features/Planner/PlannerView.swift` | component | request-response | `TripTracker/Features/Map/SavedPlacesMapView.swift` | role-match |
| `TripTracker/Features/Planner/DayTripSetupView.swift` | component | request-response | `TripTracker/Features/Capture/AddPlaceView.swift` | role-match |
| `TripTracker/Features/Planner/MultiDaySetupView.swift` | component | request-response | `TripTracker/Features/Capture/AddPlaceView.swift` | role-match |
| `TripTracker/Features/Planner/ItineraryDraftView.swift` | component | request-response | `TripTracker/Features/Capture/ImportConfirmView.swift` | role-match |
| `TripTracker/Features/Planner/TripDetailView.swift` | component | request-response | `TripTracker/Features/Places/PlaceDetailView.swift` | role-match |
| `TripTracker/Features/Planner/Components/TripCardView.swift` | component | request-response | `TripTracker/Features/Map/PlaceCardView.swift` | exact |
| `TripTracker/Features/Planner/Components/ItineraryStopRow.swift` | component | request-response | `TripTracker/Features/Map/PlaceCardView.swift` | role-match |
| `TripTracker/Features/Planner/Components/DaySection.swift` | component | request-response | `TripTracker/Features/Map/PlaceCardView.swift` | role-match |
| `TripTracker/Features/Planner/Components/FeasibilityBannerView.swift` | component | request-response | `TripTracker/Features/Capture/ImportConfirmView.swift` (warning section) | role-match |
| `TripTracker/Features/Planner/Components/RouteMapView.swift` | component | request-response | `TripTracker/Features/Map/SavedPlacesMapView.swift` | exact |
| `TripTracker/Features/Planner/Components/DriveTimePill.swift` | component | transform | `TripTracker/Features/Capture/ImportConfirmView.swift` (confidencePill) | role-match |
| `TripTrackerTests/Mocks/MockRoutingService.swift` | test/mock | request-response | `TripTrackerTests/Mocks/MockPlannerEngine.swift` | exact |
| `TripTrackerTests/PlannerTests/*.swift` (7 files) | test | CRUD/transform | `TripTrackerTests/TrackingTests/SchemaV2Tests.swift` + `MarkVisitedTests.swift` | exact |

---

## Pattern Assignments

### `TripTracker/Services/PlannerEngine.swift` (protocol — extend)

**Analog:** `TripTracker/Services/PlannerEngine.swift` (current file, lines 1–32)

**Existing protocol to preserve exactly** (lines 20–32):
```swift
protocol PlannerEngine: Sendable {
    func generateDayTrip(
        from places: [PersistentIdentifier],
        startingAt origin: CLLocationCoordinate2D
    ) async throws -> [PersistentIdentifier]
}
```

**What to add — multi-day generation method:**
```swift
    // NEW: multi-day itinerary generation
    // Returns array of days; each inner array is ordered PersistentIdentifiers for that day
    func generateMultiDayTrip(
        from places: [PersistentIdentifier],
        numDays: Int,
        mustInclude: [PersistentIdentifier]
    ) async throws -> [[PersistentIdentifier]]
```

**What to replicate:** keep `protocol PlannerEngine: Sendable` — the `Sendable` constraint is load-bearing for `@MainActor` ViewModel injection without isolation warnings.

**What to change:** Add `generateMultiDayTrip` as a second required method. Add `DefaultPlannerEngine: PlannerEngine` struct in the same file implementing both methods with pure-function algorithm bodies. Resolve the file's own `CLLocationCoordinate2D` warning with a comment: verified Sendable under Swift 6 strict concurrency per RESEARCH.md.

---

### `TripTracker/Services/RoutingService.swift` (NEW protocol + implementation)

**Analog:** `TripTracker/Services/NPSDataActor.swift` lines 19–24 (protocol shape) and `TripTracker/Services/PlannerEngine.swift` lines 20–32 (Sendable protocol shape)

**Protocol shape to copy** (from NPSDataActor.swift lines 19–24):
```swift
/// Defines the contract for [X].
/// Conforming types must be Sendable so they can be injected across actor boundaries.
protocol NPSService: Sendable {
    func fetchAndCacheParks(apiKey: String) async throws
}
```

**Adapt to RoutingService:**
```swift
import Foundation
import CoreLocation
import MapKit

/// Mockable boundary for all drive-time computation.
/// Unit tests inject MockRoutingService — no live MKDirections calls.
/// Conforming types must be Sendable so they can be injected across actor boundaries.
protocol RoutingService: Sendable {
    /// Haversine estimate — synchronous, instant, always available.
    func estimatedDriveTime(from: CLLocationCoordinate2D, to: CLLocationCoordinate2D) -> TimeInterval

    /// MKDirections-refined drive time — async, may throw if unavailable.
    /// Callers must handle failure and fall back to estimatedDriveTime.
    func refinedDriveTime(from: CLLocationCoordinate2D, to: CLLocationCoordinate2D) async throws -> TimeInterval
}
```

**Implementation shape** — mirrors `ImportBatchActor` for the guard-and-fallback pattern; follows NPSDataActor for URLComponents (not string concat). Key iOS 26 rule: use `MKMapItem(location: CLLocation(...), address: nil)` — `MKPlacemark(coordinate:)` is deprecated iOS 26. See RESEARCH.md §Research Area 1.

**Error type pattern** (from NPSDataActor.swift lines 193–202):
```swift
enum RoutingError: Error, LocalizedError {
    case noRoute
    // var errorDescription follows same switch pattern
}
```

---

### `TripTracker/Services/MapExportService.swift` (NEW utility)

**Analog:** No exact analog — closest is URL construction in `TripTracker/Services/NPSDataActor.swift` lines 115–119 (URLComponents pattern) and `TripTracker/Features/Capture/URLExtractionService.swift` (pure-function service struct).

**URLComponents pattern to copy** (NPSDataActor.swift lines 115–119):
```swift
var components = URLComponents(string: "https://developer.nps.gov/api/v1/parks")!
components.queryItems = [
    URLQueryItem(name: "limit", value: "500"),
    URLQueryItem(name: "api_key", value: apiKey)
]
guard let url = components.url else {
    throw NPSDataActorError.invalidURL
}
```

**Adapt:** Use `URLComponents` + `URLQueryItem` for all Google Maps URL construction — never string concatenation. This is the security control for URL injection per RESEARCH.md §Security.

**Struct shape:** `struct MapExportService` with `static func` methods (pure, no state). Static methods are unit-testable directly without instantiation. Mirror the file header comment style from ImportBatchActor.swift lines 1–12.

---

### `TripTracker/Services/TripPlanActor.swift` (NEW @ModelActor)

**Analog:** `TripTracker/Services/ImportBatchActor.swift` (entire file, lines 1–49)

**File header pattern to copy verbatim** (lines 1–12):
```swift
//
//  ImportBatchActor.swift
//  TripTracker
//
//  Background ModelActor for bulk KMZ/KML import.
//
//  T-04-03-SAVE: Explicit `try modelContext.save()` after the insert loop —
//  background contexts do NOT autosave (Pitfall 7 from RESEARCH.md).
//
```

**@ModelActor declaration pattern** (lines 21–22):
```swift
@ModelActor
actor ImportBatchActor {
```

**Insert + save pattern** (lines 31–48):
```swift
func importPlacemarks(_ placemarks: [KMLPlacemark]) throws {
    for placemark in placemarks {
        guard let lat = placemark.latitude, let lon = placemark.longitude else {
            continue  // Nil coordinate — skip silently
        }
        let place = SavedPlace(...)
        modelContext.insert(place)
    }
    // REQUIRED: background ModelActor contexts do not autosave (Pitfall 7).
    try modelContext.save()
}
```

**Adapt:** Replace `importPlacemarks` with `savePlan(_ draft: DraftItinerary) throws`. Insert `TripPlan` first via `modelContext.insert(plan)`, then append `ItineraryItem` objects post-insert (never in `init()` — Pitfall 4 from RESEARCH.md). End with `try modelContext.save()` — mandatory.

**Critical difference from ImportBatchActor:** Relationships must be assigned after `modelContext.insert(plan)`, not before. Use `plan.items?.append(item)` after both objects are inserted.

---

### `TripTracker/Core/FeasibilityEngine.swift` (NEW pure-function file)

**Analog:** `TripTracker/Services/KMZParser.swift` (pure-function file, static helper methods, no SwiftData context)

**File structure pattern:** File-level free functions or a `struct FeasibilityEngine` with `static func` methods. No `import SwiftData` needed — all inputs are value types (`[CLLocationCoordinate2D]`, `TimeInterval`, `Int`).

**FeasibilityWarning type** — enum style to mirror `TrackingEnums.swift` (lines 14–28):
```swift
// From TrackingEnums.swift — exact conformance pattern to copy:
enum TrailDifficulty: String, CaseIterable, Codable, Sendable {
    case easy
    // ...
    var displayName: String { switch self { ... } }
}
```

**Adapt for FeasibilityWarning.Kind** — use nested enum (not raw string — this type is never persisted):
```swift
struct FeasibilityWarning: Equatable {
    enum Kind: Equatable { case excessiveDriving, overpackedStops, backtracking(stopIndex: Int) }
    let kind: Kind
    let message: String
}
```

**Testability pattern** (from `filterByViewport` in SavedPlacesMapView.swift lines 35–53): file-level free functions that unit tests can access via `@testable import TripTracker` without needing a type instance. Each of the three checks (`checkExcessiveDriving`, `checkOverpackedStops`, `checkBacktracking`) and `haversineMeters` should be file-level or `static` on a struct.

---

### `TripTracker/Models/SchemaV4.swift` (NEW additive schema)

**Analog:** `TripTracker/Models/SchemaV3.swift` (entire file, lines 1–206)

**File header and CRITICAL RULES comment to copy** (lines 1–16):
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

**VersionedSchema shape** (lines 20–31):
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

**Adapt for SchemaV4:**
- Bump version to `Schema.Version(4, 0, 0)`
- `models` array: add `SchemaV4.TripPlan.self` and `SchemaV4.ItineraryItem.self` alongside frozen copies of all SchemaV3 types
- All SchemaV3 models in `SchemaV4.models` are FROZEN copies — field names/defaults/init signatures identical to SchemaV3 versions
- Top-level aliases at bottom: `typealias TripPlan = SchemaV4.TripPlan` etc., alongside the existing SchemaV3 aliases migrated to point at SchemaV4 frozen copies

**@Model field pattern** (SchemaV3.swift lines 41–60 for SavedPlace):
```swift
@Model
final class SavedPlace {
    var id: UUID = UUID()       // property-level default — REQUIRED
    var name: String = ""       // property-level default — REQUIRED
    var latitude: Double?       // optional — CloudKit safe
    // ...
    init() {}  // bare init for @ModelActor use
}
```

**Relationship pattern for TripPlan.items** — note CloudKit requires optional array:
```swift
@Relationship(deleteRule: .cascade) var items: [ItineraryItem]? = []
// Never .deleteRule: .deny (CloudKit incompatible)
// Optional array required for CloudKit
```

**Raw-string enum accessors** — copy computed property pattern (SchemaV3.swift lines 100–118):
```swift
var status: PlaceStatus {
    get { PlaceStatus(rawValue: statusRaw) ?? .saved }
    set { statusRaw = newValue.rawValue }
}
```
TripPlan and ItineraryItem store no enums that need this pattern — `isCompleted: Bool` is a plain `Bool` with a default. No raw-string wrapping needed for Phase 5 models.

---

### `TripTracker/App/TripTrackerApp.swift` (MODIFY — schema swap)

**Analog:** `TripTracker/App/TripTrackerApp.swift` (self, lines 17–50)

**Current schema line to change** (line 18):
```swift
let schema = Schema(SchemaV3.models)
```

**Change to:**
```swift
let schema = Schema(SchemaV4.models)
```

This single change propagates to all three `ModelConfiguration` strategies (CloudKit, local, in-memory). No other changes to the file. The test guard at lines 23–25 does not need modification — the `isStoredInMemoryOnly` config uses the same `schema` variable.

---

### `TripTracker/Features/Planner/PlannerView.swift` (REPLACE stub)

**Analog:** `TripTracker/Features/Map/SavedPlacesMapView.swift` (lines 57–179)

**Imports pattern** (SavedPlacesMapView.swift lines 18–20):
```swift
import SwiftUI
import MapKit
import SwiftData
```

**@Environment + @Query pattern** (lines 59–62):
```swift
@Environment(FilterState.self) private var filterState
@Environment(\.theme) private var theme
@Environment(\.modelContext) private var modelContext
@Query private var allPlaces: [SavedPlace]
```

**Adapt for PlannerView:**
```swift
@Environment(\.theme) private var theme
@Environment(\.modelContext) private var modelContext
@Query private var trips: [TripPlan]
@State private var showingTripTypeSheet: Bool = false
```

**NavigationStack root pattern** (SavedPlacesMapView.swift lines 75–178): `NavigationStack` wrapping a `ZStack` or `List`. PlannerView uses a `List` of `TripCardView` rows with a toolbar `"+"` button opening a trip-type action sheet.

**Empty state pattern:** Replace the `ContentUnavailableView` stub with the spec copy — "No trips yet" / "Generate a day trip…" / "Plan a Trip" CTA button. `ContentUnavailableView` is acceptable but the spec shows a primary CTA which may warrant a manual `VStack` empty state for accent button placement.

**Theme token pattern** (SavedPlacesMapView.swift lines 80, 109–111, 121–127):
```swift
.tint(tint)                                         // Marker tint from theme
.foregroundStyle(theme.colors.textSecondary)
.padding(.horizontal, theme.spacing.xl)
.padding(.top, theme.spacing.s)
```
All spacing via `theme.spacing.*`, all colors via `theme.colors.*`, all typography via `theme.typography.*`. No hex literals, no hardcoded `CGFloat` spacing values.

---

### `TripTracker/Features/Planner/ItineraryDraftView.swift` (NEW)

**Analog:** `TripTracker/Features/Capture/ImportConfirmView.swift` (entire file — no-auto-save pattern + draft state + warning section)

**No-auto-save pattern** (ImportConfirmView.swift lines 127–139): extraction `.task` does NOT save. Save requires an explicit button tap. Mirror for ItineraryDraftView: generation populates the draft but "Save Trip" button is the only save path.

**Loading overlay pattern** (lines 92–96, 333–343):
```swift
if isExtracting {
    extractingOverlay
}
// ...
private var extractingOverlay: some View {
    VStack(spacing: theme.spacing.m) {
        ProgressView().scaleEffect(1.2)
        Text("Extracting place…").font(theme.typography.caption)
            .foregroundStyle(theme.colors.textSecondary)
    }
    .frame(maxWidth: .infinity, maxHeight: .infinity)
    .background(theme.colors.surface.opacity(0.7))
}
```
Adapt: `"Building your trip…"` copy per UI-SPEC copywriting contract.

**Warning section pattern** (lines 268–296 — duplicateWarningSection):
```swift
.background(theme.colors.warning.opacity(0.12))
.overlay(
    RoundedRectangle(cornerRadius: theme.radii.md, style: .continuous)
        .strokeBorder(theme.colors.warning, lineWidth: 1)
)
```
FeasibilityBannerView reuses this exact tint formula.

**List row insets pattern** (lines 157–163, standard throughout file):
```swift
.listRowInsets(EdgeInsets(
    top: theme.spacing.l,
    leading: theme.spacing.l,
    bottom: theme.spacing.l,
    trailing: theme.spacing.l
))
```

**`List` with `.onMove` + `.onDelete`** — no existing analog in the codebase for drag-reorder. Pattern comes from RESEARCH.md §Research Area 8. The `EditButton()` toolbar item is standard SwiftUI; place it in `.toolbar { EditButton() }` above the main toolbar item.

---

### `TripTracker/Features/Planner/Components/TripCardView.swift` (NEW)

**Analog:** `TripTracker/Features/Map/PlaceCardView.swift` (entire file, lines 1–66)

**Component structure to replicate exactly** (lines 11–66):
```swift
struct PlaceCardView: View {
    let place: SavedPlace
    @Environment(\.theme) private var theme

    var body: some View {
        HStack(spacing: theme.spacing.m) {
            Image(systemName: place.type.symbolName)
                .font(.system(size: 20))
                .foregroundStyle(theme.colors.textSecondary)
            Text(place.name)
                .font(theme.typography.body)
                .foregroundStyle(theme.colors.textPrimary)
                .lineLimit(1)
            Spacer()
            // right-side badge
        }
        .padding(theme.spacing.m)
        .background(theme.colors.surfaceElevated)
        .clipShape(RoundedRectangle(cornerRadius: theme.radii.md, style: .continuous))
        .accessibilityHint("Double-tap to open ...")
    }
}
```

**Adapt for TripCardView:** Replace `let place: SavedPlace` with `let trip: TripPlan`. SF Symbol for trip: `map` or `suitcase`. Right-side badge: stop count + "Draft" or "Complete" status badge using the same `statusBadge` Capsule pattern (lines 52–65 of PlaceCardView.swift).

**Status badge pattern** (lines 52–65):
```swift
@ViewBuilder
private func statusBadge(for status: PlaceStatus) -> some View {
    Text(status == .visited ? "Visited" : "Want to go")
        .font(theme.typography.caption)
        .foregroundStyle(theme.colors.textPrimary)
        .padding(.vertical, theme.spacing.xs)
        .padding(.horizontal, theme.spacing.s)
        .background(
            status == .visited
                ? theme.colors.success.opacity(0.25)
                : theme.colors.accentMuted
        )
        .clipShape(Capsule())
}
```

---

### `TripTracker/Features/Planner/Components/FeasibilityBannerView.swift` (NEW)

**Analog:** `TripTracker/Features/Capture/ImportConfirmView.swift` — `failureSection` (lines 209–226) and `duplicateWarningSection` (lines 268–296)

**Warning tint pattern to copy** (lines 211–215):
```swift
HStack(spacing: theme.spacing.s) {
    Image(systemName: "exclamationmark.triangle")
        .foregroundStyle(theme.colors.warning)
    Text("Couldn't extract a place from this URL — enter manually below.")
        .font(theme.typography.caption)
        .foregroundStyle(theme.colors.textSecondary)
}
```

**Warning background pattern** (lines 283–287):
```swift
.background(theme.colors.warning.opacity(0.12))
.overlay(
    RoundedRectangle(cornerRadius: theme.radii.md, style: .continuous)
        .strokeBorder(theme.colors.warning, lineWidth: 1)
)
```

**Adapt:** `FeasibilityBannerView` takes a `FeasibilityWarning` value type. SF Symbols per UI-SPEC: `exclamationmark.triangle` (driving), `calendar.badge.exclamationmark` (overpack), `arrow.uturn.backward` (backtracking). `.accessibilityAddTraits(.isStaticText)` per UI-SPEC accessibility contract.

---

### `TripTracker/Features/Planner/Components/RouteMapView.swift` (NEW)

**Analog:** `TripTracker/Features/Map/SavedPlacesMapView.swift` — Map + Marker section (lines 78–93)

**Map + Marker pattern to copy** (lines 78–93):
```swift
Map(position: $cameraPosition, selection: $selectedPlace) {
    ForEach(allPlaces.filter { $0.latitude != nil && $0.longitude != nil }) { place in
        let tint: Color = place.status == .visited
            ? theme.colors.success
            : theme.colors.accent
        Marker(
            place.name,
            coordinate: CLLocationCoordinate2D(
                latitude: place.latitude ?? 0,
                longitude: place.longitude ?? 0
            )
        )
        .tag(place)
        .tint(tint)
    }
}
.ignoresSafeArea(.all)
```

**What to add — MapPolyline (no existing analog):**
```swift
Map {
    // Route line — new for Phase 5
    MapPolyline(coordinates: orderedCoordinates)
        .stroke(theme.colors.accent, lineWidth: 3)
    // Or when MKDirections route is available:
    // MapPolyline(route: refinedRoute).stroke(theme.colors.accent, lineWidth: 3)

    ForEach(stops.indices, id: \.self) { index in
        Marker(stops[index].name, coordinate: stops[index].coordinate ?? .init())
            .tint(index == 0 ? theme.colors.accent : theme.colors.textSecondary)
    }
}
.mapStyle(.standard)
```

**Map preview vs. full-bleed:** ImportConfirmView.swift lines 228–246 shows the 160pt fixed-height map card pattern. RouteMapView used as a card preview (ItineraryDraftView) copies `.frame(height: 160)`. Full-bleed route view (TripDetailView) copies `.ignoresSafeArea(.all)` from SavedPlacesMapView.

---

### `TripTracker/Features/Planner/Components/DriveTimePill.swift` (NEW)

**Analog:** `TripTracker/Features/Capture/ImportConfirmView.swift` — `confidencePill` function (lines 348–358)

**Capsule badge pattern to copy** (lines 348–358):
```swift
@ViewBuilder
private func confidencePill(_ confidence: ImportConfidence) -> some View {
    Text(confidence.localizedLabel)
        .font(theme.typography.caption)
        .foregroundStyle(confidenceTextColor(confidence))
        .padding(.horizontal, theme.spacing.m)
        .padding(.vertical, theme.spacing.xs)
        .background(
            Capsule()
                .fill(confidenceBackgroundColor(confidence))
        )
}
```

**Adapt for DriveTimePill:**
```swift
struct DriveTimePill: View {
    let seconds: TimeInterval
    let isRefined: Bool
    @Environment(\.theme) private var theme

    var body: some View {
        Text(driveTimeLabel(seconds: seconds, isRefined: isRefined))
            .font(theme.typography.caption)
            .foregroundStyle(isRefined ? theme.colors.textSecondary : theme.colors.textTertiary)
            .padding(.horizontal, theme.spacing.s)
            .padding(.vertical, theme.spacing.xs)
            .background(Capsule().fill(theme.colors.surface))
    }
}
```

Accessibility: `.accessibilityLabel("{N} minute drive")` — strip the tilde prefix for VoiceOver per UI-SPEC.

---

### `TripTrackerTests/Mocks/MockRoutingService.swift` (NEW)

**Analog:** `TripTrackerTests/Mocks/MockPlannerEngine.swift` (entire file, lines 1–27)

**Exact pattern to replicate** (lines 1–27):
```swift
//  MockPlannerEngine.swift
//  TripTrackerTests
//
//  TDD RED phase — references PlannerEngine which does not exist yet.
//  Will compile once Plan 02/03 ships the service protocols.
//
//  Target membership: TripTrackerTests ONLY — never in TripTracker production target.
//

import Foundation
import SwiftData
import CoreLocation
@testable import TripTracker

struct MockPlannerEngine: PlannerEngine {
    var stubbedResult: [PersistentIdentifier] = []
    var stubbedError: Error? = nil

    func generateDayTrip(
        from places: [PersistentIdentifier],
        startingAt origin: CLLocationCoordinate2D
    ) async throws -> [PersistentIdentifier] {
        if let error = stubbedError { throw error }
        return stubbedResult
    }
}
```

**Adapt for MockRoutingService:**
```swift
import Foundation
import CoreLocation
@testable import TripTracker

struct MockRoutingService: RoutingService {
    var stubbedEstimate: TimeInterval = 0
    var stubbedRefined: TimeInterval = 0
    var stubbedError: Error? = nil

    func estimatedDriveTime(from: CLLocationCoordinate2D, to: CLLocationCoordinate2D) -> TimeInterval {
        stubbedEstimate
    }

    func refinedDriveTime(from: CLLocationCoordinate2D, to: CLLocationCoordinate2D) async throws -> TimeInterval {
        if let error = stubbedError { throw error }
        return stubbedRefined
    }
}
```

**Struct vs. class:** MockPlannerEngine uses `struct`. Use `struct MockRoutingService` unless call-count tracking is needed (in which case, mirror MockNPSService.swift pattern: `final class ... @unchecked Sendable` with a `callCount: Int` property).

---

### `TripTrackerTests/PlannerTests/*.swift` (7 new test files)

**Analog:** `TripTrackerTests/TrackingTests/SchemaV2Tests.swift` + `TripTrackerTests/TrackingTests/MarkVisitedTests.swift` (entire files)

**File header + imports pattern** (SchemaV2Tests.swift lines 1–16):
```swift
//
//  SchemaV2Tests.swift
//  TripTrackerTests
//
//  TDD RED phase — pins TRACK-08 schema migration and V2 model round-trip behaviors.
//  SchemaV2 exists after Plan 03-01; container init and round-trip tests pass immediately.
//  Referenced by: 03-01 PLAN.md Task 3
//

import Foundation
import Testing
import SwiftData
@testable import TripTracker

@MainActor
struct SchemaV2Tests {
```

**makeContainer() helper to copy** (MarkVisitedTests.swift lines 20–24) — CRITICAL: must match the schema version of types the test fetches:
```swift
private func makeContainer() throws -> ModelContainer {
    let schema = Schema(SchemaV3.models)
    let config = ModelConfiguration(schema: schema, isStoredInMemoryOnly: true)
    return try ModelContainer(for: schema, configurations: [config])
}
```

**Adapt for SchemaV4 tests** — change `SchemaV3.models` to `SchemaV4.models`. This is the cross-version-schema-cast pitfall: test containers MUST register the schema version the test body fetches. All Phase 5 test files that touch `TripPlan`/`ItineraryItem` must use `Schema(SchemaV4.models)`.

**Round-trip test pattern** (SchemaV2Tests.swift lines 37–55):
```swift
@Test func nationalParkRoundTrip() async throws {
    let container = try makeContainer()
    let context = ModelContext(container)
    let park = NationalPark(parkCode: "zion", ...)
    context.insert(park)
    try context.save()
    let results = try context.fetch(FetchDescriptor<NationalPark>())
    #expect(results.count == 1)
    #expect(results.first?.parkCode == "zion")
}
```

**Pure-function test pattern** (no container needed for haversine, feasibility, URL construction):
```swift
@Test func checkExcessiveDrivingAboveThreshold() {
    let warning = checkExcessiveDriving(totalDriveSeconds: 7 * 3600)
    #expect(warning != nil)
    #expect(warning?.kind == .excessiveDriving)
}
```

**MarkVisitedTests.swift lines 17–24** (test struct declaration — copy the @MainActor annotation):
```swift
@MainActor
struct MarkVisitedTests {
    private func makeContainer() throws -> ModelContainer { ... }
```
All SwiftData test structs need `@MainActor` — this is how all existing test structs in the project are declared.

---

### `TripTrackerTests/Mocks/MockPlannerEngine.swift` (EXTEND existing)

**Analog:** Self — current file. Add `stubbedMultiDayResult` and `generateMultiDayTrip` conformance.

**Existing struct pattern** (lines 16–27):
```swift
struct MockPlannerEngine: PlannerEngine {
    var stubbedResult: [PersistentIdentifier] = []
    var stubbedError: Error? = nil

    func generateDayTrip(...) async throws -> [PersistentIdentifier] {
        if let error = stubbedError { throw error }
        return stubbedResult
    }
}
```

**Add:**
```swift
    var stubbedMultiDayResult: [[PersistentIdentifier]] = []

    func generateMultiDayTrip(
        from places: [PersistentIdentifier],
        numDays: Int,
        mustInclude: [PersistentIdentifier]
    ) async throws -> [[PersistentIdentifier]] {
        if let error = stubbedError { throw error }
        return stubbedMultiDayResult
    }
```

---

## Shared Patterns

### Theme Token Usage
**Source:** `TripTracker/Features/Map/SavedPlacesMapView.swift` + `TripTracker/Features/Map/PlaceCardView.swift` + `TripTracker/Features/Capture/ImportConfirmView.swift`
**Apply to:** All new view files in `Features/Planner/`

```swift
// Standard environment injection — every new view file starts with this:
@Environment(\.theme) private var theme

// Color tokens (no hex literals):
theme.colors.background        // screen background
theme.colors.surface           // card/row background
theme.colors.surfaceElevated   // elevated card (PlaceCardView pattern)
theme.colors.accent            // primary CTA, selected chip border, origin pin
theme.colors.accentMuted       // must-include badge background
theme.colors.textPrimary       // primary label text
theme.colors.textSecondary     // drive time, subtext
theme.colors.textTertiary      // draft badge, estimated (~) marker
theme.colors.warning           // feasibility banner tint + icon
theme.colors.danger            // remove-stop destructive action
theme.colors.success           // mark-complete badge
theme.colors.border            // dividers, drag handle, card stroke

// Spacing tokens:
theme.spacing.xs   // 4pt — icon gaps, pill vertical padding
theme.spacing.s    // 8pt — chip padding, drag handle gutters
theme.spacing.l    // 16pt — card internal padding, section insets, CTA vertical padding
theme.spacing.xl   // 24pt — horizontal scroll padding, major groupings
theme.spacing.xxl  // 32pt — page-level layout gaps

// Typography tokens:
theme.typography.body      // stop name, drive time, CTA button label
theme.typography.caption   // feasibility badge pill, drive time pill, subtext
// For Heading: .font(.system(.title2, design: .rounded).weight(.semibold))
// All use .design: .rounded per UI-SPEC

// Corner radii:
theme.radii.md    // card/sheet corner
theme.radii.pill  // chip/capsule corner
```

### No-Auto-Save Draft Pattern
**Source:** `TripTracker/Features/Capture/ImportConfirmView.swift` lines 127–139
**Apply to:** `ItineraryDraftView.swift`

The `.task` block populates draft state but NEVER calls save. Save is triggered only by an explicit user button tap. This is a named constraint in the project (D-13 references Phase 4 no-auto-save pattern).

### @ModelActor Explicit Save Pattern
**Source:** `TripTracker/Services/ImportBatchActor.swift` line 47
**Apply to:** `TripTracker/Services/TripPlanActor.swift`

```swift
// REQUIRED: background ModelActor contexts do not autosave (Pitfall 7).
try modelContext.save()
```
This comment and the explicit `try modelContext.save()` call must appear at the end of every `@ModelActor` write method.

### Mock Struct Pattern
**Source:** `TripTrackerTests/Mocks/MockPlannerEngine.swift` lines 16–27
**Apply to:** `TripTrackerTests/Mocks/MockRoutingService.swift`

`struct` with `var stubbed* = default` fields + `if let error = stubbedError { throw error }` guard. Use `final class ... @unchecked Sendable` only when call-count tracking is needed (see MockNPSService.swift).

### In-Memory Test Container
**Source:** `TripTrackerTests/TrackingTests/MarkVisitedTests.swift` lines 20–24
**Apply to:** All `TripTrackerTests/PlannerTests/*.swift` files that touch SwiftData

```swift
private func makeContainer() throws -> ModelContainer {
    let schema = Schema(SchemaV4.models)   // ← MUST be SchemaV4 for Phase 5 tests
    let config = ModelConfiguration(schema: schema, isStoredInMemoryOnly: true)
    return try ModelContainer(for: schema, configurations: [config])
}
```

Pitfall: test containers using `Schema(SchemaV3.models)` will crash with an NSException when the test body fetches `TripPlan` or `ItineraryItem`. Update ALL existing `makeContainer()` helpers (MarkVisitedTests.swift, SchemaV2Tests.swift) to `SchemaV4.models` when SchemaV4 lands in `TripTrackerApp.swift`.

### Nil Coordinate Guard
**Source:** `TripTracker/Services/ImportBatchActor.swift` lines 32–35 + `TripTracker/Features/Map/SavedPlacesMapView.swift` lines 44–45
**Apply to:** `DefaultPlannerEngine`, `FeasibilityEngine`, `RoutingService`, `TripPlanActor`

```swift
// ImportBatchActor pattern:
guard let lat = placemark.latitude, let lon = placemark.longitude else {
    continue  // skip silently
}

// SavedPlacesMapView filter pattern:
guard let lat = place.latitude, let lon = place.longitude else { return false }
```
All coordinate access must guard against nil. Places with nil coordinates are excluded from trip generation entirely.

### URLComponents Security Pattern
**Source:** `TripTracker/Services/NPSDataActor.swift` lines 115–122
**Apply to:** `TripTracker/Services/MapExportService.swift`

Never concatenate coordinates or place names into URL strings. Always use `URLComponents` + `URLQueryItem` — handles percent-encoding automatically and prevents injection.

---

## No Analog Found

| File | Role | Data Flow | Reason |
|------|------|-----------|--------|
| `TripTracker/Features/Planner/DayTripSetupView.swift` | component | request-response | No existing "setup/configuration" input view with a map region picker. Closest shape is AddPlaceView.swift but Day Trip Setup is a different interaction (start location search + radius stepper). Planner should reference RESEARCH.md §Research Area 1 for MKLocalSearch integration and UI-SPEC §PLAN-01 interaction contract. |
| `TripTracker/Features/Planner/MultiDaySetupView.swift` | component | request-response | No multi-select + stepper setup view exists. Similar reasoning to DayTripSetupView. The `FilterChipRow.swift` is the closest pattern for multi-select chips; the stepper UI has no analog — use `Stepper` SwiftUI view directly. |

---

## Metadata

**Analog search scope:** `TripTracker/` (all subdirectories), `TripTrackerTests/` (all subdirectories)
**Files scanned:** 50 Swift source files
**Pattern extraction date:** 2026-06-18

**Key pattern facts verified from source:**
- `@ModelActor` files: exactly 2 exist (`NPSDataActor.swift`, `ImportBatchActor.swift`) — `TripPlanActor` is the third
- Schema migration: confirmed plan-less additive (no `migrationPlan:` anywhere in codebase)
- Marker-only map rule: confirmed — `SavedPlacesMapView` uses `Marker`, never `Annotation`
- `filterByViewport` is a file-level free function — confirms that pure free functions in feature files are accessible via `@testable import TripTracker` for unit tests; FeasibilityEngine functions should follow the same pattern
- `theme.typography.callout` appears in `ImportConfirmView.swift` line 277 — note this is a non-standard token not listed in UI-SPEC; Phase 5 UI should use `theme.typography.body` + weight/color modulation per UI-SPEC §Typography instead
- Map preview height 160pt: confirmed in `ImportConfirmView.swift` line 237 (`.frame(height: 160)`) — exact value to reuse for `RouteMapView` card embed
