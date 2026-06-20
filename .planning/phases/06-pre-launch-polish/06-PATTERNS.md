# Phase 6: Pre-Launch Polish - Pattern Map

**Mapped:** 2026-06-19
**Files analyzed:** 9 new/modified files
**Analogs found:** 9 / 9

---

## File Classification

| New/Modified File | Role | Data Flow | Closest Analog | Match Quality |
|-------------------|------|-----------|----------------|---------------|
| `TripTracker/Services/Backup/BackupEnvelope.swift` | model/DTO | transform | `TripTracker/Services/ImportBatchActor.swift` + `TripTracker/Models/SchemaV4.swift` | role-match (Codable struct pattern from NPSDataActor response structs) |
| `TripTracker/Services/Backup/BackupRestoreActor.swift` | service | file-I/O + CRUD | `TripTracker/Services/ImportBatchActor.swift` | exact (`@ModelActor` bulk-insert pattern) |
| `TripTracker/Features/Settings/BackupRestoreView.swift` | component | request-response | `TripTracker/Features/Capture/KMZImportReviewView.swift` | exact (confirm + result UX, fileImporter, ProgressView button) |
| `TripTracker/Features/Settings/SettingsView.swift` | component (modify) | request-response | `TripTracker/Features/Settings/SettingsView.swift` | self (extend existing Backup section, lines 86-89) |
| `TripTracker/Debug/SeedGenerator.swift` | utility | CRUD | `TripTracker/Services/TrailSeedLoader.swift` + `TripTracker/Services/ImportBatchActor.swift` | role-match (`@ModelActor` insert + explicit save; `#if DEBUG` gate convention) |
| `TripTracker/PrivacyInfo.xcprivacy` | config | — | — | no analog (first manifest in project) |
| `TripTrackerTests/BackupTests/BackupEnvelopeTests.swift` | test | CRUD + transform | `TripTrackerTests/PlannerTests/SchemaV4Tests.swift` | exact (Swift Testing, `@MainActor struct`, `makeContainer()` helper, `Schema(SchemaV4.models)`) |
| `docs/LAUNCH-RUNBOOK.md` | config/doc | — | `.planning/phases/` execution logs | no code analog (markdown runbook) |
| `docs/APP-REVIEW-CHECKLIST.md` | config/doc | — | — | no code analog (checklist doc) |

---

## Pattern Assignments

### `TripTracker/Services/Backup/BackupEnvelope.swift` (DTO model, transform)

**Primary analog:** `TripTracker/Services/NPSDataActor.swift` (lines 33-76) — Codable + Sendable pure struct pattern with `nonisolated` decode conformance.
**Secondary analog:** `TripTracker/Models/SchemaV4.swift` (lines 43-246) — canonical field source for all six `@Model` types.

**Codable struct pattern with nonisolated conformance** (NPSDataActor.swift lines 33-76):
```swift
// nonisolated conformance required when project uses -default-isolation=MainActor
struct NPSParksResponse: Sendable {
    let data: [NPSPark]
}
extension NPSParksResponse: Decodable {
    nonisolated init(from decoder: any Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        self.data = try container.decode([NPSPark].self, forKey: .data)
    }
    private enum CodingKeys: String, CodingKey {
        case data
    }
}
```

**Key pattern: DTO structs are Codable & Sendable; NOT @Model classes.** The `@Model` macro adds `@_PersistedProperty` backing that breaks automatic Codable synthesis. BackupEnvelope and all per-type DTOs must be plain `struct` types.

**Field source authority** (SchemaV4.swift lines 43-100 for SavedPlace, 125-197 for NationalPark/Trail, 183-246 for CompletionRecord/TripPlan/ItineraryItem):
- All DTO fields must mirror SchemaV4 field names exactly (not display names)
- Raw string fields (`typeRaw`, `sourceKindRaw`, `priorityRaw`, `statusRaw`, `difficultyRaw`) should serialize as strings — do not serialize computed properties
- `TripPlan.items` is `@Relationship(deleteRule: .cascade) var items: [ItineraryItem]? = []` — must NOT be encoded as nested array; flatten into `BackupEnvelope.itineraryItems` with a `planID` UUID back-reference
- `ItineraryItem.savedPlaceID` is already a UUID reference (not a @Relationship) — encode directly

**Error enum pattern** (NPSDataActor.swift lines 193-202, TrailSeedLoader.swift lines 97-106):
```swift
enum BackupError: Error, LocalizedError {
    case schemaMismatch(found: String, expected: String)
    case encodingFailed(String)

    var errorDescription: String? {
        switch self {
        case .schemaMismatch(let found, let expected):
            return "Backup schema version '\(found)' does not match expected '\(expected)'."
        case .encodingFailed(let reason):
            return "Backup encoding failed: \(reason)"
        }
    }
}
```

---

### `TripTracker/Services/Backup/BackupRestoreActor.swift` (service, file-I/O + CRUD)

**Analog:** `TripTracker/Services/ImportBatchActor.swift` (entire file, 49 lines)

**Exact @ModelActor shell pattern** (ImportBatchActor.swift lines 14-49):
```swift
import Foundation
import SwiftData

@ModelActor
actor ImportBatchActor {
    func importPlacemarks(_ placemarks: [KMLPlacemark]) throws {
        for placemark in placemarks {
            // ... insert logic ...
            modelContext.insert(place)
        }
        // REQUIRED: background ModelActor contexts do not autosave (Pitfall 7).
        try modelContext.save()
    }
}
```

Copy this shell verbatim for `BackupRestoreActor`. Replace import logic with:
1. **Export path:** `FetchDescriptor` queries → DTO conversion → `JSONEncoder` → `FileManager.default.temporaryDirectory` write → return `URL`
2. **Restore path:** accept `Data` (not `URL` — security-scoped resource must be read on `@MainActor` before actor hop) → `JSONDecoder().decode(BackupEnvelope.self, from: data)` → version guard → fetch existing IDs → merge-by-UUID insert loop → `try modelContext.save()`

**Actor construction at call-site** (KMZImportReviewView.swift line 182):
```swift
let actor = ImportBatchActor(modelContainer: modelContext.container)
try await actor.importPlacemarks(selected)
```
Mirror for BackupRestoreActor:
```swift
let actor = BackupRestoreActor(modelContainer: modelContext.container)
let result = try await actor.restore(from: data)
```

**FetchDescriptor pattern** (NPSDataActor.swift lines 103-111):
```swift
let descriptor = FetchDescriptor<NationalPark>(
    sortBy: [SortDescriptor(\.cachedAt, order: .reverse)]
)
let results = try? modelContext.fetch(descriptor).first
```
Use unsorted `FetchDescriptor<SavedPlace>()` for the backup export — no sort needed.

**Explicit save — required** (ImportBatchActor.swift line 47, comment line 8):
```swift
// REQUIRED: background ModelActor contexts do not autosave (Pitfall 7).
try modelContext.save()
```
This comment and pattern are mandatory on every `BackupRestoreActor` function that writes to `modelContext`.

---

### `TripTracker/Features/Settings/BackupRestoreView.swift` (component, request-response)

**Analog:** `TripTracker/Features/Capture/KMZImportReviewView.swift` (entire file, 191 lines)

**View shell + environment pattern** (KMZImportReviewView.swift lines 20-38):
```swift
struct KMZImportReviewView: View {
    let placemarks: [KMLPlacemark]
    let onDismiss: () -> Void

    @Environment(\.theme) private var theme
    @Environment(\.modelContext) private var modelContext

    @State private var isImporting: Bool = false
    @State private var importError: String? = nil
    // ...
}
```

**ProgressView button pattern** (KMZImportReviewView.swift lines 113-139):
```swift
Button {
    Task { await importSelected() }
} label: {
    if isImporting {
        ProgressView()
            .frame(maxWidth: .infinity)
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
.listRowBackground(theme.colors.surface)
```
Adapt for backup: replace `isImporting` guard with `isRestoring`; replace count label with the RestoreResult summary string.

**Error surface pattern** (KMZImportReviewView.swift lines 103-110):
```swift
if let error = importError {
    Section {
        Text(error)
            .font(theme.typography.caption)
            .foregroundStyle(theme.colors.warning)
            .listRowBackground(theme.colors.surface)
    }
}
```

**Async actor call pattern** (KMZImportReviewView.swift lines 175-190):
```swift
private func importSelected() async {
    isImporting = true
    importError = nil
    defer { isImporting = false }

    let actor = ImportBatchActor(modelContainer: modelContext.container)
    do {
        try await actor.importPlacemarks(selected)
        onDismiss()
    } catch {
        importError = "Import failed: \(error.localizedDescription)"
    }
}
```

**Security-scoped URL read** — must happen on `@MainActor` BEFORE passing to actor (pattern from RESEARCH.md Pattern 3). `BackupRestoreView` reads `Data` from the URL in the `fileImporter` closure (still on @MainActor), then passes `Data` to the actor. Never pass the `URL` across the actor boundary.

**List styling conventions** (KMZImportReviewView.swift lines 141-152):
```swift
.scrollContentBackground(.hidden)
.background(theme.colors.background)
.navigationTitle("Review Import")
.navigationBarTitleDisplayMode(.inline)
.toolbar {
    ToolbarItem(placement: .navigationBarLeading) {
        Button("Cancel") { onDismiss() }
            .tint(theme.colors.accent)
    }
}
```

**listRowBackground + listRowInsets pattern** (SettingsView.swift lines 17-25):
```swift
.listRowBackground(theme.colors.surface)
.listRowInsets(EdgeInsets(
    top: theme.spacing.l,
    leading: theme.spacing.l,
    bottom: theme.spacing.l,
    trailing: theme.spacing.l
))
```
Apply to every `listRow` in `BackupRestoreView`.

---

### `TripTracker/Features/Settings/SettingsView.swift` (modify existing, lines 86-89)

**Self-analog:** `TripTracker/Features/Settings/SettingsView.swift` (entire file)

**Existing placeholder to replace** (SettingsView.swift lines 86-89):
```swift
Section("Backup") {
    Text("Export and import your saved places.")
        .foregroundStyle(theme.colors.textSecondary)
}
```

**Button pattern to follow** (SettingsView.swift lines 51-65 — the destructive button in Account section):
```swift
Button(role: .destructive) {
    syncStatusManager.appleUserID = nil
} label: {
    Text("Sign Out")
}
.listRowBackground(theme.colors.surface)
.listRowInsets(EdgeInsets(
    top: theme.spacing.l,
    leading: theme.spacing.l,
    bottom: theme.spacing.l,
    trailing: theme.spacing.l
))
```
Adapt for non-destructive export/import buttons (no `role: .destructive`; use `.tint(theme.colors.accent)`).

**State vars to add to SettingsView** — follow the `@State private var` pattern already in the file's existing struct:
```swift
@State private var isShowingExporter: Bool = false
@State private var isShowingImporter: Bool = false
@State private var exportURL: URL? = nil
@State private var showBackupConfirm: Bool = false
```

**fileImporter/fileExporter modifiers** go on the `List` or `NavigationStack` — same attachment point as `.sheet()` modifiers used by other features. No existing fileImporter analog in SettingsView; use KMZImportReviewView pattern as reference.

**DEBUG section gating** — no existing `#if DEBUG` in SettingsView; add a new `Section("Developer")` block at the bottom of the List, wrapped in `#if DEBUG`. This is a new pattern for SettingsView but follows the project convention of keeping debug-only UI gated at the view level.

---

### `TripTracker/Debug/SeedGenerator.swift` (utility, CRUD)

**Primary analog:** `TripTracker/Services/ImportBatchActor.swift` — `@ModelActor` + explicit `try modelContext.save()` pattern.
**Secondary analog:** `TripTracker/Services/TrailSeedLoader.swift` — seed data generation + idempotent insert pattern, `#if DEBUG` conceptual equivalence (TrailSeedLoader doesn't use `#if DEBUG` but SeedGenerator must).

**@ModelActor + explicit save** (ImportBatchActor.swift lines 21-49):
```swift
@ModelActor
actor ImportBatchActor {
    func importPlacemarks(_ placemarks: [KMLPlacemark]) throws {
        for placemark in placemarks {
            // ...
            modelContext.insert(place)
        }
        try modelContext.save()    // REQUIRED — no autosave in background context
    }
}
```

**SavedPlace construction pattern** (SchemaV4.swift lines 64-100):
```swift
let place = SavedPlace(
    name: "...",
    type: .hike,         // PlaceType enum case
    latitude: 37.3,
    longitude: -111.5,
    locality: "Southern Utah",
    region: "Southern Utah",
    notes: "DEBUG seed #1"
)
modelContext.insert(place)
```
This is the init signature from SchemaV4.SavedPlace — use it directly. All parameters are optional except `name`.

**#if DEBUG gate placement:** Wrap the entire file in `#if DEBUG ... #endif`. The type `SeedGenerator` must not exist in release builds at all — not just have its entry points stubbed.

**Actor construction at call-site** (mirrors ImportBatchActor usage in KMZImportReviewView.swift line 182):
```swift
#if DEBUG
let seeder = SeedGenerator(modelContainer: modelContext.container)
try await seeder.seed500Places()
#endif
```

---

### `TripTracker/PrivacyInfo.xcprivacy` (config, no code analog)

**No analog exists.** This is the first privacy manifest in the project.

Use the XML template from RESEARCH.md verbatim (lines 726-763). Key points:
- Declare `NSPrivacyAccessedAPICategoryUserDefaults` with reason `CA92.1` (used by `@AppStorage` in ThemeManager, SyncStatusManager, ImportQueueManager)
- Declare `NSPrivacyAccessedAPICategoryFileTimestamp` with reason `3B52.1` (used by `FileManager` in BackupRestoreActor temp file write)
- `NSPrivacyTracking` = false
- Empty arrays for `NSPrivacyTrackingDomains` and `NSPrivacyCollectedDataTypes`
- Add to both `TripTracker` target AND `TripTrackerShareExtension` target (extension uses App Group UserDefaults)

---

### `TripTrackerTests/BackupTests/BackupEnvelopeTests.swift` (test, CRUD + transform)

**Analog:** `TripTrackerTests/PlannerTests/SchemaV4Tests.swift` (entire file, 159 lines)

**Test struct shell** (SchemaV4Tests.swift lines 15-24):
```swift
import Foundation
import Testing
import SwiftData
@testable import TripTracker

@MainActor
struct SchemaV4Tests {

    // In-memory container helper — never touches disk or CloudKit.
    // CRITICAL: Must use SchemaV4.models to match types fetched here (Pitfall 5).
    private func makeContainer() throws -> ModelContainer {
        let schema = Schema(SchemaV4.models)
        let config = ModelConfiguration(schema: schema, isStoredInMemoryOnly: true)
        return try ModelContainer(for: schema, configurations: [config])
    }
    // ...
}
```
Copy this shell verbatim for `BackupEnvelopeTests`. The `makeContainer()` helper with `Schema(SchemaV4.models)` is mandatory — never use SchemaV1/V2/V3, never pass `migrationPlan:`.

**Single-assertion @Test pattern** (SchemaV4Tests.swift lines 27-29):
```swift
@Test func versionIdentifierIsFour() {
    #expect(SchemaV4.versionIdentifier == Schema.Version(4, 0, 0))
}
```

**Round-trip test pattern** (SchemaV4Tests.swift lines 44-59):
```swift
@Test func tripPlanRoundTrip() async throws {
    let container = try makeContainer()
    let context = ModelContext(container)

    let plan = TripPlan()
    plan.title = "Southern Utah Weekend"
    context.insert(plan)
    try context.save()

    let results = try context.fetch(FetchDescriptor<TripPlan>())
    #expect(results.count == 1, "Expected 1 TripPlan, got \(results.count)")
    #expect(results.first?.title == "Southern Utah Weekend")
}
```
Adapt for backup: insert model → encode to BackupEnvelope via DTOs → decode → verify DTO fields match original model fields.

**#require for optional unwrap** (SchemaV4Tests.swift line 119):
```swift
let fetchedPlan = try #require(plans.first)
```
Use `try #require(...)` instead of `!` force-unwrap in tests.

**KMLParserTests `@MainActor struct` with error path** (KMLParserTests.swift lines 56-73) — model for version-mismatch error test:
```swift
@Test func rejectsOutOfRangeCoordinates() throws {
    let parser = KMZParser()
    let placemarks = try parser.parse(kmlData: kml)
    #expect(placemarks[0].latitude == nil)
}
```
Adapt for version-mismatch: `#expect(throws: BackupError.self) { try actor.restore(from: wrongVersionData) }`.

**Test target container must NOT use migrationPlan:** (SchemaV4Tests.swift line 38):
```swift
@Test func containerInitsWithoutMigrationPlan() throws {
    _ = try makeContainer()
}
```
Include this test in BackupEnvelopeTests as confirmation of the plan-less container constraint.

---

### `docs/LAUNCH-RUNBOOK.md` (documentation, no code analog)

**No code analog.** Markdown runbook document.

Content inputs from RESEARCH.md (lines 779-818):
- Exact CloudKit Dev→Prod promotion steps (8 numbered steps including container name `iCloud.com.lauterstar.TripTracker` and CD_ prefixed record type names)
- 2-device sync test procedure (6 steps: save on Device A, wait ≤30s on stable Wi-Fi, verify on Device B; test edit and delete propagation in both directions)
- Warning that TestFlight defaults to Production CloudKit environment
- Warning that Development records do NOT transfer to Production (hard gate)
- Optional entitlement block for routing a TestFlight build to Development (with note to remove before App Store submission)

---

### `docs/APP-REVIEW-CHECKLIST.md` (documentation, no code analog)

**No code analog.** Checklist document.

Content inputs from CONTEXT.md (D-13) and RESEARCH.md:
- Permission strings match mandated copy (NSLocationWhenInUseUsageDescription)
- No private API usage
- Share extension confirmed as a thin trigger (not a full import pipeline)
- PrivacyInfo.xcprivacy present in both targets
- No API keys committed to repo
- CloudKit schema deployed to Production (hard gate, references LAUNCH-RUNBOOK.md)

---

## Shared Patterns

### Theme Environment Injection
**Source:** `TripTracker/Features/Settings/SettingsView.swift` lines 9-10, `TripTracker/Features/Capture/KMZImportReviewView.swift` lines 25-26
**Apply to:** `BackupRestoreView.swift`
```swift
@Environment(\.theme) private var theme
@Environment(\.modelContext) private var modelContext
```
Every view in `Features/` uses `@Environment(\.theme)` for all colors, typography, spacing, radii. No hard-coded values.

### listRowBackground + listRowInsets
**Source:** `TripTracker/Features/Settings/SettingsView.swift` lines 20-25 (and throughout)
**Apply to:** Every `List` row in `BackupRestoreView.swift` and the new `SettingsView` Backup section buttons
```swift
.listRowBackground(theme.colors.surface)
.listRowInsets(EdgeInsets(
    top: theme.spacing.l,
    leading: theme.spacing.l,
    bottom: theme.spacing.l,
    trailing: theme.spacing.l
))
```

### @ModelActor Construction at Call-Site
**Source:** `TripTracker/Features/Capture/KMZImportReviewView.swift` line 182
**Apply to:** `BackupRestoreView.swift` (restore path), `SettingsView.swift` (export path), `#if DEBUG` entry point for `SeedGenerator`
```swift
let actor = ImportBatchActor(modelContainer: modelContext.container)
try await actor.importPlacemarks(selected)
```

### Explicit try modelContext.save() in @ModelActor
**Source:** `TripTracker/Services/ImportBatchActor.swift` line 47 (with mandatory comment)
**Apply to:** `BackupRestoreActor.swift` (both export and restore functions), `SeedGenerator.swift`
```swift
// REQUIRED: background ModelActor contexts do not autosave (Pitfall 7).
try modelContext.save()
```

### Error Enum: LocalizedError with switch
**Source:** `TripTracker/Services/NPSDataActor.swift` lines 193-202
**Apply to:** `BackupEnvelope.swift` (define `BackupError` enum in same file)
```swift
enum BackupError: Error, LocalizedError {
    case schemaMismatch(found: String, expected: String)
    var errorDescription: String? {
        switch self {
        case .schemaMismatch(let found, let expected):
            return "Backup schema version '\(found)' does not match expected '\(expected)'."
        }
    }
}
```

### Test makeContainer() — Always SchemaV4
**Source:** `TripTrackerTests/PlannerTests/SchemaV4Tests.swift` lines 20-24
**Apply to:** `TripTrackerTests/BackupTests/BackupEnvelopeTests.swift`
```swift
private func makeContainer() throws -> ModelContainer {
    let schema = Schema(SchemaV4.models)
    let config = ModelConfiguration(schema: schema, isStoredInMemoryOnly: true)
    return try ModelContainer(for: schema, configurations: [config])
}
```
**Never pass `migrationPlan:`** (project memory: FitnessTracker schema playbook).

### NavigationStack + scrollContentBackground
**Source:** `TripTracker/Features/Capture/KMZImportReviewView.swift` lines 40-41, 141-142
**Apply to:** `BackupRestoreView.swift`
```swift
NavigationStack {
    List { ... }
    .scrollContentBackground(.hidden)
    .background(theme.colors.background)
    .navigationTitle("Restore Backup")
    .navigationBarTitleDisplayMode(.inline)
}
```

### Defer isWorking = false
**Source:** `TripTracker/Features/Capture/KMZImportReviewView.swift` lines 177-179
**Apply to:** `BackupRestoreView.swift` restore action, `SettingsView.swift` export action
```swift
isImporting = true
importError = nil
defer { isImporting = false }
```

---

## No Analog Found

| File | Role | Data Flow | Reason |
|------|------|-----------|--------|
| `TripTracker/PrivacyInfo.xcprivacy` | config | — | First privacy manifest in the project; no existing `.xcprivacy` to copy from |
| `docs/LAUNCH-RUNBOOK.md` | documentation | — | No existing runbook docs; content driven by RESEARCH.md CloudKit promotion steps |
| `docs/APP-REVIEW-CHECKLIST.md` | documentation | — | No existing checklist docs; content driven by CONTEXT.md D-13 and RESEARCH.md |

These three files should use the RESEARCH.md content directly (the researcher provided complete XML and step-by-step content).

---

## Critical Constraints (from Project Memory)

These apply to every new file in this phase:

1. **Never pass `migrationPlan:` to ModelContainer** — Obj-C NSException crash, uncatchable in Swift (FitnessTracker playbook). All new `@Model` fields must be optional or have defaults.
2. **BackupEnvelope must NOT add schema changes** — all serialization work lives in DTO structs in `Services/Backup/`. SchemaV4 is frozen.
3. **Test containers must use `Schema(SchemaV4.models)`** — cross-version cast crash kills the whole test bundle (SwiftData cross-version test cast memory). This applies to `BackupEnvelopeTests.swift` even though it primarily tests DTO encoding.
4. **Security-scoped URL** — read `Data` from the `fileImporter` URL on `@MainActor` inside the `fileImporter` result closure. Pass `Data` (Sendable) to `BackupRestoreActor`, NOT the `URL`. The security scope closes before the actor hop.
5. **Explicit `try modelContext.save()`** — no `?`, no omission, in every `@ModelActor` function that inserts.

---

## Metadata

**Analog search scope:** `TripTracker/` (app target), `TripTrackerTests/` (test target)
**Files scanned:** 65 Swift source files + SchemaV4.swift (authoritative field inventory)
**Pattern extraction date:** 2026-06-19

**Key analog files read:**
- `/Users/gabrielnielsen/Desktop/TripTracker/TripTracker/Services/ImportBatchActor.swift` (49 lines)
- `/Users/gabrielnielsen/Desktop/TripTracker/TripTracker/Features/Capture/KMZImportReviewView.swift` (191 lines)
- `/Users/gabrielnielsen/Desktop/TripTracker/TripTracker/Features/Settings/SettingsView.swift` (105 lines)
- `/Users/gabrielnielsen/Desktop/TripTracker/TripTracker/Models/SchemaV4.swift` (259 lines)
- `/Users/gabrielnielsen/Desktop/TripTracker/TripTracker/Services/TrailSeedLoader.swift` (107 lines)
- `/Users/gabrielnielsen/Desktop/TripTracker/TripTracker/Services/NPSDataActor.swift` (203 lines)
- `/Users/gabrielnielsen/Desktop/TripTracker/TripTrackerTests/PlannerTests/SchemaV4Tests.swift` (159 lines)
- `/Users/gabrielnielsen/Desktop/TripTracker/TripTrackerTests/ImportTests/KMLParserTests.swift` (243 lines)
- `/Users/gabrielnielsen/Desktop/TripTracker/TripTracker/Features/Capture/ImportConfirmView.swift` (458 lines)
