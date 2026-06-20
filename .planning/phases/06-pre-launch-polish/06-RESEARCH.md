# Phase 6: Pre-Launch Polish — Research

**Researched:** 2026-06-19
**Domain:** JSON backup/restore, UTType/file I/O, PrivacyInfo.xcprivacy, CloudKit Dev→Prod promotion, DEBUG seed generator, SwiftData test patterns
**Confidence:** HIGH (core API patterns), MEDIUM (privacy manifest reason codes), HIGH (CloudKit promotion steps)

---

<user_constraints>
## User Constraints (from CONTEXT.md)

### Locked Decisions

**Backup data scope**
- D-01: Full backup — SavedPlaces (incl. visited/status), CompletionRecords, TripPlans + ItineraryItems.
- D-02: NationalPark and Trail records: visited/completed FLAGS ONLY, keyed by `parkCode` (NationalPark) or `name`+`region` (Trail) plus date. No cached NPS metadata or bundled trail content.
- D-03: File includes `schemaVersion` field (current = `"4.0.0"`).
- D-04: Exact-match only — importer accepts a file only when `schemaVersion` matches the app's current schema; reject mismatched version with a clear error. No cross-version migration in v1.0.

**Restore conflict behavior**
- D-05: Merge, skip duplicates by UUID. Insert records whose `id` is not already present; skip ones that exist. Non-destructive.
- D-06: id-match only for v1.0 — no ~500m proximity dedup during restore.
- D-07: Tolerate dangling references — import TripPlans/ItineraryItems and CompletionRecords even if referenced `savedPlaceID`/`entityID` is absent.

**Export / import UX**
- D-08: Export = share sheet + explicit Save-to-Files (`fileExporter`). Both surfaces from Settings "Backup" section.
- D-09: Import = `fileImporter` in Settings. Self-contained — NOT routed through Phase 4 KMZ pipeline.
- D-10: Confirm before applying (show counts). After applying, show result summary ("Imported 42 places, skipped 8 duplicates, 3 trips").

**Launch gates**
- D-11: Produce `LAUNCH-RUNBOOK.md` — exact CloudKit Dev→Prod promotion steps + 2-device sync test procedure.
- D-12: DEBUG-only seed generator for 500+ synthetic SavedPlaces. Gated via `#if DEBUG`. Profiling is a manual step in the runbook.
- D-13: Produce `PrivacyInfo.xcprivacy` and App Review pre-flight checklist.

### Claude's Discretion
- Exact JSON encoding strategy (Codable DTOs vs. dictionary) and concrete DTO shape.
- Concrete UTType / file extension (`.json` vs branded `.triptracker`).
- Where the seed generator lives and how the DEBUG entry point is surfaced.

### Deferred Ideas (OUT OF SCOPE)
- Proximity (~500m) dedup during restore — id-match only for v1.0.
- Cross-schema-version backup migration — exact-match only; revisit at SchemaV5.
- Automatic/iCloud-document backup — manual export/import only for v1.0.
- Replace-all (destructive) restore mode — not in v1.0.
- CSV / non-JSON export formats — out of scope.
</user_constraints>

<phase_requirements>
## Phase Requirements

| ID | Description | Research Support |
|----|-------------|------------------|
| SETT-02 | User can export all saved places as JSON (with `schemaVersion`) | DTO shape, `fileExporter` + `ShareLink` pattern, UTType recommendation, envelope structure |
| SETT-03 | User can import saved places from a TripTracker JSON backup | `fileImporter` pattern, security-scoped resource access, merge-by-UUID, version-mismatch rejection, result summary |
</phase_requirements>

---

## Summary

Phase 6 closes the pre-launch gap with two tracks: (1) a JSON full-data backup/restore wired into Settings → Backup, and (2) four production-readiness artifacts — `LAUNCH-RUNBOOK.md`, a DEBUG seed generator, `PrivacyInfo.xcprivacy`, and an App Review checklist. Track 1 is the only substantial code work; Track 2 is mostly documentation and one new file.

The backup architecture is straightforward: a layer of plain `struct` DTOs mirrors each `@Model` type and drives `JSONEncoder`/`JSONDecoder`. The backup file is a single JSON object with `schemaVersion: "4.0.0"` and per-type arrays. A dedicated `@ModelActor` (`BackupRestoreActor`) handles background SwiftData reads and writes, matching the `ImportBatchActor` pattern from Phase 4. Export surfaces both as a SwiftUI `ShareLink` (for share-sheet sharing) and as a `fileExporter` (for Save-to-Files). Import uses `fileImporter` with `.json` content type and security-scoped resource access. Both appear in the existing `SettingsView` "Backup" section placeholder (lines 86-89).

The biggest pitfall is encoding `@Model` classes directly with `Codable` — the macro expands to include `@_PersistedProperty` backing that breaks automatic Codable synthesis, and relationships create encoding cycles. The solution is pure-struct DTOs with `Codable` conformance that are produced from and consumed by `@Model` types. No schema changes are required, keeping the plan-less ModelContainer pattern intact.

**Primary recommendation:** Use a `BackupEnvelope` struct (schemaVersion, timestamp, five per-type arrays of DTOs) encoded with `JSONEncoder`. Export via `fileExporter` (primary, Save-to-Files) plus a `ShareLink` (secondary, share sheet). Import via `fileImporter` with security-scoped URL access, merge-by-UUID in a `@ModelActor`.

---

## Architectural Responsibility Map

| Capability | Primary Tier | Secondary Tier | Rationale |
|------------|-------------|----------------|-----------|
| JSON serialization (DTO encode/decode) | `Services/Backup/` (off-main `@ModelActor`) | — | CPU-bound work; must not block main thread; mirrors `ImportBatchActor` pattern |
| SwiftData reads (backup export) | `@ModelActor` (`BackupRestoreActor`) | — | ModelContext is not `Sendable`; must read on a dedicated actor |
| SwiftData writes (restore import) | `@ModelActor` (`BackupRestoreActor`) | — | Bulk insert requires explicit `try modelContext.save()` (Phase 4 Pitfall 7) |
| Export UX (fileExporter + ShareLink) | `Features/Settings/SettingsView.swift` | — | Wires into existing Settings "Backup" section placeholder |
| Import UX (fileImporter + confirm + summary) | `Features/Settings/SettingsView.swift` + `BackupRestoreView` (sub-view) | — | Self-contained in Settings; not routed through Phase 4 KMZ pipeline |
| PrivacyInfo.xcprivacy | App target build resources | Share Extension target (if applicable) | Must be added to each target that uses required-reason APIs |
| CloudKit Dev→Prod promotion | Manual gate (human) | LAUNCH-RUNBOOK.md documents steps | Cannot be automated; must be done in CloudKit Console before any TestFlight/App Store submission |
| DEBUG seed generator | `#if DEBUG` gated service, surfaced from SettingsView or RootView | — | Must compile out of Release builds entirely |

---

## Standard Stack

### Core (already in project, confirmed)

| Library | Version | Purpose | Why Standard |
|---------|---------|---------|--------------|
| SwiftUI | iOS 26 | `fileImporter`, `fileExporter`, `ShareLink` modifiers | Mandated; declarative file I/O is stable since iOS 17 [VERIFIED: WWDC23, iOS 17 SDK] |
| SwiftData `@ModelActor` | iOS 17+ | Background read/write for backup export and restore | Mandated; same pattern as `ImportBatchActor` in Phase 4 [VERIFIED: codebase] |
| `Foundation.JSONEncoder` / `JSONDecoder` | stdlib | Encode/decode plain `struct` DTOs | No external dependency; fastest path [ASSUMED] |
| `UniformTypeIdentifiers` `.json` (`UTType.json`) | iOS 14+ | Filter `fileImporter` to JSON files | System-provided; no custom UTType declaration needed for JSON [VERIFIED: Apple UTType docs] |

### No New Packages

This phase introduces zero third-party packages. The backup feature is implemented entirely with Foundation + SwiftUI + SwiftData APIs already in the project.

---

## Package Legitimacy Audit

> No new packages are introduced in this phase.

| Package | Registry | Age | Downloads | Source Repo | slopcheck | Disposition |
|---------|----------|-----|-----------|-------------|-----------|-------------|
| (none) | — | — | — | — | — | N/A |

**Packages removed due to slopcheck [SLOP] verdict:** none
**Packages flagged as suspicious [SUS]:** none

---

## Architecture Patterns

### System Architecture Diagram

```
[SettingsView "Backup" section]
         |
   ┌─────┴──────┐
   │            │
[Export]      [Import]
   │            │
ShareLink    fileImporter ──► security-scoped URL read
fileExporter             │
   │           [BackupConfirmView] ─── shows counts before applying
   │                     │
   └─────────────────────┘
                │
        [BackupRestoreActor] (@ModelActor)
         ┌──────────────────────────────┐
         │  Export path:                │
         │  FetchDescriptor queries     │
         │  → DTO conversion            │
         │  → JSONEncoder               │
         │  → temp file (FileManager)   │
         │                              │
         │  Import path:                │
         │  JSONDecoder → BackupEnvelope│
         │  version check               │
         │  for each record:            │
         │    UUID exists? → skip       │
         │    absent? → insert          │
         │  try modelContext.save()     │
         └──────────────────────────────┘
                │
        [SwiftData ModelContainer]
         (CloudKit sync propagates
          restored records automatically)
```

### Recommended Project Structure (new files only)

```
TripTracker/
  Features/
    Settings/
      SettingsView.swift          ← existing; add export/import wiring at lines 86-89
      BackupRestoreView.swift     ← new: confirm sheet + result summary sub-view
  Services/
    Backup/
      BackupEnvelope.swift        ← DTO structs + BackupEnvelope (Codable, Sendable)
      BackupRestoreActor.swift    ← @ModelActor for export + import operations
  Debug/                          ← #if DEBUG gated; excluded from Release scheme
    SeedGenerator.swift           ← inserts 500+ synthetic SavedPlaces
docs/
  LAUNCH-RUNBOOK.md               ← CloudKit promotion + 2-device sync procedure
  APP-REVIEW-CHECKLIST.md         ← pre-flight checklist
TripTracker/ (root of app target)
  PrivacyInfo.xcprivacy           ← added to app target + share extension target
TripTrackerTests/
  BackupTests/
    BackupEnvelopeTests.swift     ← round-trip, merge-dedup, version-mismatch tests
```

### Pattern 1: Plain-Struct DTOs Decoupled from @Model

**What:** Define `Codable & Sendable` structs that mirror each `@Model` field set. Map them to/from `@Model` types with `init` converters. Never pass `@Model` types to `JSONEncoder`.

**Why:** The `@Model` macro expands to add `@_PersistedProperty` storage backing and `@Transient` metadata fields that break automatic Codable synthesis. Relationships create encoding cycles (TripPlan ↔ ItineraryItem). Manually implementing `Codable` on `@Model` works but is fragile and will drift from the DTO as the schema evolves. [CITED: fatbobman.com/en/posts/considerations-for-using-codable-and-enums-in-swiftdata-models/]

**DTO shape — concrete recommendation:**

```swift
// Source: Derived from SchemaV4.swift field inventory
// BackupEnvelope.swift

struct BackupEnvelope: Codable, Sendable {
    let schemaVersion: String        // "4.0.0" — exact match required on import
    let exportedAt: Date
    let savedPlaces: [SavedPlaceDTO]
    let completionRecords: [CompletionRecordDTO]
    let tripPlans: [TripPlanDTO]
    let itineraryItems: [ItineraryItemDTO]
    let parkFlags: [ParkFlagDTO]     // D-02: visited flags only, keyed by parkCode
    let trailFlags: [TrailFlagDTO]   // D-02: completed flags only, keyed by name+region
}

struct SavedPlaceDTO: Codable, Sendable {
    var id: UUID
    var name: String
    var typeRaw: String
    var latitude: Double?
    var longitude: Double?
    var address: String?
    var locality: String?
    var region: String?
    var country: String?
    var sourceURL: URL?
    var sourceKindRaw: String
    var notes: String
    var priorityRaw: String
    var statusRaw: String
    var createdAt: Date
    var updatedAt: Date
    var visitedAt: Date?
}

struct CompletionRecordDTO: Codable, Sendable {
    var id: UUID
    var entityKindRaw: String
    var entityID: UUID
    var visitedAt: Date
    var ratingRaw: Int
    var notes: String
}

struct TripPlanDTO: Codable, Sendable {
    var id: UUID
    var title: String
    var startDate: Date?
    var endDate: Date?
    var regionName: String
    var isCompleted: Bool
    var completedAt: Date?
    var createdAt: Date
    var updatedAt: Date
    // Note: items are stored flat in itineraryItems array (not nested here)
    // ItineraryItem.plan relationship is a UUID back-ref
}

struct ItineraryItemDTO: Codable, Sendable {
    var id: UUID
    var planID: UUID          // The TripPlan.id this item belongs to
    var sortIndex: Int
    var dayNumber: Int
    var dayLabel: String
    var savedPlaceID: UUID
    var estimatedDriveTimeSeconds: Double
    var isRefined: Bool
    var notes: String
}

// D-02: Park/trail flags only — NOT cached NPS metadata
struct ParkFlagDTO: Codable, Sendable {
    var parkCode: String      // stable identifier
    var isVisited: Bool
    var visitedAt: Date?
}

struct TrailFlagDTO: Codable, Sendable {
    var name: String          // stable identifier (with region)
    var region: String
    var isCompleted: Bool
    var completedAt: Date?
}
```

**Key design note on TripPlan/ItineraryItem:** The `@Relationship(deleteRule: .cascade) var items: [ItineraryItem]?` on TripPlan must NOT be encoded as a nested array inside `TripPlanDTO`. Instead, store all `ItineraryItem`s flat in `BackupEnvelope.itineraryItems` with a `planID` UUID back-reference. On restore, insert all TripPlans first, then insert ItineraryItems and wire the `plan` relationship by matching `planID`. This avoids the encoding cycle. [ASSUMED — standard DTO flattening pattern; no authoritative source specifically for this exact scenario]

### Pattern 2: BackupRestoreActor (@ModelActor)

```swift
// Source: mirrors ImportBatchActor.swift pattern from Phase 4
@ModelActor
actor BackupRestoreActor {

    // EXPORT: read all records, encode to temp file
    func exportBackup() throws -> URL {
        let places = try modelContext.fetch(FetchDescriptor<SavedPlace>())
        let records = try modelContext.fetch(FetchDescriptor<CompletionRecord>())
        let plans = try modelContext.fetch(FetchDescriptor<TripPlan>())
        let items = try modelContext.fetch(FetchDescriptor<ItineraryItem>())
        let parks = try modelContext.fetch(FetchDescriptor<NationalPark>())
        let trails = try modelContext.fetch(FetchDescriptor<Trail>())

        let envelope = BackupEnvelope(
            schemaVersion: "4.0.0",
            exportedAt: .now,
            savedPlaces: places.map(SavedPlaceDTO.init),
            completionRecords: records.map(CompletionRecordDTO.init),
            tripPlans: plans.map(TripPlanDTO.init),
            itineraryItems: items.map(ItineraryItemDTO.init),
            parkFlags: parks.filter(\.isVisited).map(ParkFlagDTO.init),
            trailFlags: trails.filter(\.isCompleted).map(TrailFlagDTO.init)
        )

        let data = try JSONEncoder().encode(envelope)
        let url = FileManager.default.temporaryDirectory
            .appendingPathComponent("TripTracker-Backup-\(Date.now.ISO8601Format()).json")
        try data.write(to: url)
        return url
    }

    // IMPORT: decode, version-check, merge-by-UUID
    func restoreBackup(from url: URL) throws -> RestoreResult {
        // Security-scoped access is released by caller BEFORE calling this
        // (actor boundary means caller must read data first, then pass Data)
        // -- see Pattern 3 below for correct URL access pattern
        fatalError("See Pattern 3 for correct URL handoff")
    }
}

struct RestoreResult: Sendable {
    var placesInserted: Int
    var placesSkipped: Int
    var recordsInserted: Int
    var plansInserted: Int
    var itemsInserted: Int
    var parkFlagsApplied: Int
    var trailFlagsApplied: Int
    var errorMessage: String?
}
```

### Pattern 3: fileImporter URL → Security-Scoped Resource Access

**Critical:** Files outside the app container require explicit security-scoped resource access. The URL from `fileImporter`'s result closure must be accessed while the scope is open. Because `@ModelActor` is off-MainActor, read the `Data` from the URL on the call site (MainActor) and pass `Data` across the actor boundary, not the URL.

```swift
// Source: useyourloaf.com/blog/swiftui-importing-and-exporting-files/ + Apple forum pattern
.fileImporter(isPresented: $isImporting, allowedContentTypes: [.json]) { result in
    Task { @MainActor in
        guard let url = try? result.get() else { return }
        let accessing = url.startAccessingSecurityScopedResource()
        defer { if accessing { url.stopAccessingSecurityScopedResource() } }
        guard let data = try? Data(contentsOf: url) else { return }
        // Pass Data (Sendable) across actor boundary, NOT the URL
        let actor = BackupRestoreActor(modelContainer: modelContext.container)
        restoreResult = try await actor.restore(from: data)
    }
}
```

### Pattern 4: fileExporter (Save-to-Files)

```swift
// Source: useyourloaf.com + Apple developer forums pattern
struct BackupDocument: FileDocument {
    static var readableContentTypes: [UTType] { [.json] }
    let data: Data

    init(configuration: ReadConfiguration) throws {
        guard let d = configuration.file.regularFileContents else {
            throw CocoaError(.fileReadCorruptFile)
        }
        self.data = d
    }

    init(data: Data) { self.data = data }

    func fileWrapper(configuration: WriteConfiguration) throws -> FileWrapper {
        FileWrapper(regularFileWithContents: data)
    }
}

// In SettingsView / BackupRestoreView:
.fileExporter(
    isPresented: $isExporting,
    document: BackupDocument(data: exportedData),
    contentType: .json,
    defaultFilename: "TripTracker-Backup-\(Date.now.ISO8601Format()).json"
) { result in
    // handle success/failure
}
```

### Pattern 5: ShareLink for Share-Sheet Export

```swift
// Source: swiftwithmajid.com/2023/03/28/sharing-content-in-swiftui/ + Apple forums
// NOTE: ShareLink does NOT reliably offer "Save to Files" for Transferable items
// (confirmed bug FB11766691, unfixed as of iOS 18). Use fileExporter as the primary
// Save-to-Files path. ShareLink is the secondary path for AirDrop, Mail, Messages, etc.
// [CITED: developer.apple.com/forums/thread/719429]

// Simplest approach: pass the temp file URL directly to ShareLink
// (URL natively supports sharing and shows "Save to Files" reliably)
if let exportURL {
    ShareLink(item: exportURL, preview: SharePreview("TripTracker Backup"))
}
```

**Recommendation for D-08:** Export UX should show two buttons:
1. "Save to Files" → triggers `fileExporter` (reliable Save-to-Files path)
2. "Share..." → triggers share sheet via `ShareLink(item: exportURL)` (AirDrop, Mail, Messages)

The URL-based `ShareLink` approach works because iOS reliably offers "Save to Files" when sharing a file URL. The `Transferable`-based `ShareLink` does NOT. [CITED: developer.apple.com/forums/thread/719429]

### UTType Recommendation

**Use `.json` (system-provided).** Do NOT declare a custom branded UTType for v1.0.

Rationale:
- `.json` (`public.json`) is recognized by iOS, Files app, AirDrop, and every document picker without any Info.plist declaration.
- A custom type (e.g., `com.lauterstar.triptracker.backup`) would require `UTExportedTypeDeclarations` in Info.plist (similar to the KMZ type already present), and the Files app would show it as an unknown type unless the user has TripTracker installed.
- For a backup file, maximum interoperability matters more than branding.
- `fileImporter` with `allowedContentTypes: [.json]` correctly filters to any `.json` file.

If a branded type is added in a future version, it can be declared as conforming to `public.json` to remain interoperable. [ASSUMED — reasoning from Apple UTType documentation; no official source prohibiting branded backup types]

### Pattern 6: Restore Merge-by-UUID

```swift
// Source: Derived from D-05, D-06, D-07 decisions; mirrors ImportBatchActor explicit-save pattern
func restore(from data: Data) throws -> RestoreResult {
    let envelope = try JSONDecoder().decode(BackupEnvelope.self, from: data)

    // D-04: exact-match version check
    guard envelope.schemaVersion == "4.0.0" else {
        throw BackupError.schemaMismatch(
            found: envelope.schemaVersion,
            expected: "4.0.0"
        )
    }

    // Fetch existing IDs for O(1) duplicate check
    let existingPlaceIDs = Set(try modelContext.fetch(FetchDescriptor<SavedPlace>()).map(\.id))
    let existingRecordIDs = Set(try modelContext.fetch(FetchDescriptor<CompletionRecord>()).map(\.id))
    let existingPlanIDs = Set(try modelContext.fetch(FetchDescriptor<TripPlan>()).map(\.id))
    let existingItemIDs = Set(try modelContext.fetch(FetchDescriptor<ItineraryItem>()).map(\.id))

    var result = RestoreResult()

    // Insert SavedPlaces
    for dto in envelope.savedPlaces {
        if existingPlaceIDs.contains(dto.id) { result.placesSkipped += 1; continue }
        modelContext.insert(SavedPlace(from: dto))
        result.placesInserted += 1
    }

    // Insert CompletionRecords — D-07: tolerate dangling entityID
    for dto in envelope.completionRecords where !existingRecordIDs.contains(dto.id) {
        modelContext.insert(CompletionRecord(from: dto))
        result.recordsInserted += 1
    }

    // Insert TripPlans first, then ItineraryItems (wire plan relationship by planID)
    var insertedPlans: [UUID: TripPlan] = [:]
    for dto in envelope.tripPlans where !existingPlanIDs.contains(dto.id) {
        let plan = TripPlan(from: dto)
        modelContext.insert(plan)
        insertedPlans[dto.id] = plan
        result.plansInserted += 1
    }
    for dto in envelope.itineraryItems where !existingItemIDs.contains(dto.id) {
        let item = ItineraryItem(from: dto)
        // Wire plan relationship if plan was just inserted — D-07: tolerate dangling
        if let plan = insertedPlans[dto.planID] {
            item.plan = plan
        }
        modelContext.insert(item)
        result.itemsInserted += 1
    }

    // Apply park/trail flags (update existing records; D-02)
    // Fetch all parks/trails by stable ID and apply visited/completed status
    let parks = try modelContext.fetch(FetchDescriptor<NationalPark>())
    let parkMap = Dictionary(uniqueKeysWithValues: parks.map { ($0.parkCode, $0) })
    for flag in envelope.parkFlags {
        if let park = parkMap[flag.parkCode], flag.isVisited {
            park.isVisited = true
            park.visitedAt = flag.visitedAt
            result.parkFlagsApplied += 1
        }
    }

    let trails = try modelContext.fetch(FetchDescriptor<Trail>())
    for flag in envelope.trailFlags {
        if let trail = trails.first(where: { $0.name == flag.name && $0.region == flag.region }),
           flag.isCompleted {
            trail.isCompleted = true
            trail.completedAt = flag.completedAt
            result.trailFlagsApplied += 1
        }
    }

    // REQUIRED: explicit save — background ModelActor contexts do not autosave (Phase 4 Pitfall 7)
    try modelContext.save()
    return result
}
```

### Anti-Patterns to Avoid

- **Encoding `@Model` directly with JSONEncoder:** The `@Model` macro adds `@_PersistedProperty` and `@Transient` properties that break automatic `Codable` synthesis. Manually implementing `Codable` on `@Model` types is fragile and drifts from DTOs. Use separate structs. [CITED: donnywals.com/making-your-swiftdata-models-codable/]
- **Encoding TripPlan with nested ItineraryItems:** Creates an encoding cycle via the `@Relationship` property. Flatten all items into `envelope.itineraryItems` with a `planID` back-reference. [ASSUMED]
- **Passing URL across actor boundary for security-scoped resource:** Security-scoped access must be released before the `defer` scope exits on the actor where it was acquired. Read `Data` from the URL on `@MainActor`, then pass `Data` to `BackupRestoreActor`. [VERIFIED: Apple security-scoped resource docs]
- **Using `ShareLink(item: customTransferable)` for Save-to-Files:** Known unfixed bug (FB11766691) where custom `Transferable` types don't surface "Save to Files" in the share sheet. Use `fileExporter` for the Save-to-Files path and `ShareLink(item: fileURL)` for the share path. [CITED: developer.apple.com/forums/thread/719429]
- **Calling `try context.save()` with `?` in a `@ModelActor`:** Background contexts do NOT autosave. Always `try context.save()` (no `?`) after the insert loop. [VERIFIED: Phase 4 codebase, ImportBatchActor.swift]

---

## Don't Hand-Roll

| Problem | Don't Build | Use Instead | Why |
|---------|-------------|-------------|-----|
| Zip-based "binary archive" backup format | Custom archiver with multiple files | Single JSON file (`JSONEncoder`) | JSON is human-readable, debuggable, and sufficient for all user data at any realistic scale |
| Custom dedup hashing beyond UUID match | Proximity/hash deduplication on restore | UUID id-match only (D-05, D-06) | Proximity dedup is a Phase 7+ enhancement; UUID match is sufficient and fast |
| Custom UTType for .triptracker files | UTExportedTypeDeclarations + conformance chains | `.json` system UTType | System-recognized type works everywhere; branding can be added later |
| Streaming/chunked JSON export | Custom streaming encoder | `JSONEncoder` + `Data.write(to:)` | User data at the scale this app can generate fits comfortably in memory |
| Custom binary progress tracking | Incremental insert with UI updates | Batch insert + single save + `async`/`await` result | For hundreds of records, a single batch + result summary is the right UX |

---

## Common Pitfalls

### Pitfall 1: Encoding @Model Directly Breaks Codable Synthesis
**What goes wrong:** Conforming a `@Model` class to `Codable` causes a compiler error because the macro generates `@_PersistedProperty` wrapper properties that the synthesizer cannot encode. If you manually implement `init(from:)` and `encode(to:)`, the code compiles but the @Relationship arrays (like `TripPlan.items`) will encode the full graph, including a back-reference from `ItineraryItem.plan` back to `TripPlan`, creating a cycle that terminates with a `EncodingError.invalidValue` at runtime.
**Why it happens:** SwiftData's `@Model` macro is a persistence macro, not a serialization primitive. Its `@Relationship` wiring assumes you never need to traverse both directions in a serialization context.
**How to avoid:** Use plain `struct` DTOs. Flat out `items` into `envelope.itineraryItems` with a `planID`.
**Warning signs:** Compiler error "type does not conform to protocol 'Decodable'" on a `@Model` class; or `EncodingError` crash at runtime during encode.
[CITED: donnywals.com/making-your-swiftdata-models-codable/, fatbobman.com/en/posts/considerations-for-using-codable-and-enums-in-swiftdata-models/]

### Pitfall 2: Security-Scoped Resource Released Before Data Is Read
**What goes wrong:** `fileImporter` provides a URL that is security-scoped. If `startAccessingSecurityScopedResource()` is called and then the URL is passed to an actor (which resumes on a different thread/context), the `defer { stopAccessingSecurityScopedResource() }` executes when the original scope exits — before the actor reads the file. The actor then gets a permission error.
**Why it happens:** Swift concurrency actor hops cross thread/dispatch queue boundaries; the `defer` runs before the hop completes.
**How to avoid:** Read the `Data` from the URL synchronously on the same actor that called `startAccessing`. Pass `Data` (Sendable) across the actor boundary, not the URL.
**Warning signs:** `Error Domain=NSCocoaErrorDomain Code=257 "The file X couldn't be opened because you don't have permission"` on the restore actor.
[VERIFIED: Apple security-scoped resource documentation pattern]

### Pitfall 3: Background @ModelActor Context Does Not Autosave
**What goes wrong:** Inserts added to a background `@ModelActor`'s `modelContext` are lost if the actor's function returns without an explicit `try modelContext.save()`. Unlike the primary MainActor context, background contexts have no autosave timer.
**Why it happens:** SwiftData only auto-saves the primary `ModelContext`; background contexts require explicit saves.
**How to avoid:** Always end import/restore functions with `try modelContext.save()`. This is documented in Phase 4's `ImportBatchActor.swift` with a comment.
**Warning signs:** Export reads the store immediately after restore and finds zero records.
[VERIFIED: codebase — ImportBatchActor.swift Pitfall 7 comment]

### Pitfall 4: Test Container Must Use SchemaV4.models (Cross-Version Cast Crash)
**What goes wrong:** A test that builds `Schema(SchemaV1.models)` or any older schema but inserts/fetches unqualified `SavedPlace` (= `SchemaV4.SavedPlace` via typealias) crashes the full test bundle with `Fatal error: Failed to cast model SchemaV3.SavedPlace ... to SavedPlace`. Passes in isolation; fails the full bundle.
**Why it happens:** SwiftData keys `@Model` metadata by entity name process-globally. Multiple versions load simultaneously in the bundle; the wrong class is found for the name.
**How to avoid:** Always build test containers with `Schema(SchemaV4.models)` — even in test files that test backup/restore logic, even if only testing DTO encoding (which doesn't touch SwiftData).
**Warning signs:** All tests in a new test file "Executed 0 tests" at 0.000s when run in the full bundle.
[VERIFIED: project memory reference_swiftdata_cross_version_test_cast.md]

### Pitfall 5: TestFlight Defaults to CloudKit Production
**What goes wrong:** A TestFlight build connects to CloudKit Production, not Development. If schema has not been deployed to Production, all CloudKit writes are silently rejected, and sync appears broken.
**Why it happens:** TestFlight is treated as a quasi-production build; it reads the `com.apple.developer.icloud-container-environment` entitlement which defaults to Production for non-debug builds.
**How to avoid:** Deploy schema to Production in CloudKit Console BEFORE uploading any TestFlight build. This is the "hard gate" in D-11.
**Warning signs:** App saves data locally, sync spinner shows, but records never appear on a second device logged into the same Apple ID.
[CITED: fatbobman.com/en/snippet/why-core-data-or-swiftdata-cloud-sync-stops-working-after-app-store-login/]

### Pitfall 6: CloudKit Dev→Prod Records Do NOT Transfer
**What goes wrong:** Developer expects all their test data created in the Development environment to automatically appear in Production after schema promotion. It does not.
**Why it happens:** Production and Development are fully isolated CloudKit environments. Schema promotion copies the record type definitions only — no data.
**How to avoid:** Document this explicitly in `LAUNCH-RUNBOOK.md`. Start fresh in production. Use the DEBUG seed generator to quickly re-populate test data against a production-configured build.
**Warning signs:** Schema deploys successfully; app launches against production; no records appear.
[CITED: fatbobman.com/en/snippet/why-core-data-or-swiftdata-cloud-sync-stops-working-after-app-store-login/]

### Pitfall 7: migrationPlan: Crash
**What goes wrong:** Passing `migrationPlan:` to `ModelContainer` causes an Obj-C `NSException` that Swift `do/catch` cannot intercept. The process dies silently.
**Why it happens:** SwiftData's migration plan validates adjacent schema checksums; storage-equivalent versions hash identically → "Duplicate version checksums detected" crash.
**How to avoid:** Never pass `migrationPlan:`. Plan-less `ModelContainer(for:configurations:)` handles all additive changes via inferred lightweight migration. The backup feature must NOT add new `@Model` fields — all serialization work lives in DTO structs.
**Warning signs:** App crashes immediately after schema version bump during development.
[VERIFIED: project memory reference_fitnesstracker_schema_playbook.md]

---

## Code Examples

### DTO Init Converter (SavedPlace → SavedPlaceDTO)

```swift
// Source: derived from SchemaV4.swift field inventory
extension SavedPlaceDTO {
    init(_ model: SavedPlace) {
        self.id = model.id
        self.name = model.name
        self.typeRaw = model.typeRaw
        self.latitude = model.latitude
        self.longitude = model.longitude
        self.address = model.address
        self.locality = model.locality
        self.region = model.region
        self.country = model.country
        self.sourceURL = model.sourceURL
        self.sourceKindRaw = model.sourceKindRaw
        self.notes = model.notes
        self.priorityRaw = model.priorityRaw
        self.statusRaw = model.statusRaw
        self.createdAt = model.createdAt
        self.updatedAt = model.updatedAt
        self.visitedAt = model.visitedAt
    }
}

extension SavedPlace {
    convenience init(from dto: SavedPlaceDTO) {
        self.init(
            id: dto.id,
            name: dto.name,
            type: PlaceType(rawValue: dto.typeRaw) ?? .other,
            latitude: dto.latitude,
            longitude: dto.longitude,
            address: dto.address,
            locality: dto.locality,
            region: dto.region,
            country: dto.country,
            sourceURL: dto.sourceURL,
            sourceKind: PlaceSourceKind(rawValue: dto.sourceKindRaw) ?? .manual,
            notes: dto.notes,
            priority: PlacePriority(rawValue: dto.priorityRaw) ?? .normal,
            status: PlaceStatus(rawValue: dto.statusRaw) ?? .saved,
            createdAt: dto.createdAt,
            updatedAt: dto.updatedAt,
            visitedAt: dto.visitedAt
        )
    }
}
```

### SettingsView Backup Section (wiring point)

```swift
// Source: SettingsView.swift lines 86-89 — existing placeholder
Section("Backup") {
    // REPLACE the placeholder with:
    Button("Export Backup...") {
        Task { await prepareExport() }
    }
    .tint(theme.colors.accent)
    .listRowBackground(theme.colors.surface)

    Button("Restore from Backup...") {
        isShowingImporter = true
    }
    .tint(theme.colors.accent)
    .listRowBackground(theme.colors.surface)
}
// Modifiers on the List or NavigationStack:
.fileImporter(isPresented: $isShowingImporter, allowedContentTypes: [.json]) { result in
    handleImport(result: result)
}
.fileExporter(isPresented: $isShowingExporter, document: exportDocument,
              contentType: .json,
              defaultFilename: "TripTracker-Backup.json") { result in
    handleExportResult(result: result)
}
```

### DEBUG Seed Generator

```swift
// Source: Mirrors TrailSeedLoader.swift + ImportBatchActor.swift patterns
// Location: TripTracker/Debug/SeedGenerator.swift

#if DEBUG
import SwiftData
import CoreLocation

/// Inserts 500 synthetic SavedPlaces spread across 5 US regions for performance testing.
/// Entry point: accessible from SettingsView under a DEBUG-only "Developer" section,
/// or via a hidden gesture on the map (e.g., triple-tap).
///
/// Uses @ModelActor for bulk insert + explicit save (Phase 4 pattern).
@ModelActor
actor SeedGenerator {

    func seed500Places() throws {
        let regions: [(name: String, lat: Double, lon: Double)] = [
            ("Southern Utah", 37.3, -111.5),
            ("Pacific Northwest", 47.6, -122.3),
            ("Colorado Rockies", 39.5, -106.0),
            ("Southwest Texas", 29.3, -103.5),
            ("Montana", 47.0, -110.0)
        ]
        let types: [PlaceType] = [.hike, .viewpoint, .food, .pullOff, .activity, .lodging]

        for i in 0..<500 {
            let region = regions[i % regions.count]
            let jitter = Double.random(in: -1.5...1.5)
            let place = SavedPlace(
                name: "Test Place \(i + 1)",
                type: types[i % types.count],
                latitude: region.lat + jitter,
                longitude: region.lon + jitter * 1.2,
                locality: region.name,
                region: region.name,
                notes: "DEBUG seed #\(i + 1)"
            )
            modelContext.insert(place)
        }
        try modelContext.save()
    }
}
#endif
```

**Entry point placement:** A `#if DEBUG` `Section("Developer")` at the bottom of `SettingsView`, appearing only in Debug scheme builds. This mirrors the established idiom for debug-only settings; no `#if DEBUG` fragmentation in release UI code.

---

## PrivacyInfo.xcprivacy

### Required-Reason API Categories for TripTracker

TripTracker uses three of the five required-reason API categories:

| NSPrivacyAccessedAPIType | Used By | Reason Code | Why |
|--------------------------|---------|-------------|-----|
| `NSPrivacyAccessedAPICategoryUserDefaults` | `SyncStatusManager` (`@AppStorage("appleUserID")`), `ThemeManager` (@AppStorage-backed), `ImportQueueManager` (App Group UserDefaults) | `CA92.1` | Storing app-restricted per-user state that the user directly controls |
| `NSPrivacyAccessedAPICategoryFileTimestamp` | `FileManager` calls in `BackupRestoreActor` (temp file write), potentially `TrailSeedLoader` (`Data(contentsOf:)`) | `3B52.1` | Managing user-created backup files; no tracking purpose |
| Location (not a required-reason API — declared via `NSLocationWhenInUseUsageDescription` in Info.plist) | `SavedPlacesMapView`, nearby search | Already in Info.plist | Not a required-reason API; declared separately |

`NSPrivacyAccessedAPICategorySystemBootTime` and `NSPrivacyAccessedAPICategoryDiskSpace` are NOT used by TripTracker's own code. Third-party SDKs (Firebase Crashlytics/Analytics, if added in a future phase) may require additional declarations in their own manifests.

[CITED: bugfender.com/blog/apple-privacy-requirements/ for reason code values]
[ASSUMED: That TripTracker does not use boot time or disk space APIs directly — verified by file-by-file inspection above, but new code in Phase 6 should be checked before submission]

### PrivacyInfo.xcprivacy XML

```xml
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN"
  "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
    <!-- Required Reason APIs -->
    <key>NSPrivacyAccessedAPITypes</key>
    <array>
        <!-- UserDefaults: @AppStorage (ThemeManager, SyncStatusManager),
             App Group UserDefaults (ImportQueueManager) — app-restricted data only -->
        <dict>
            <key>NSPrivacyAccessedAPIType</key>
            <string>NSPrivacyAccessedAPICategoryUserDefaults</string>
            <key>NSPrivacyAccessedAPITypeReasons</key>
            <array>
                <string>CA92.1</string>
            </array>
        </dict>
        <!-- File timestamp: FileManager backup temp file write, Data(contentsOf:) reads -->
        <dict>
            <key>NSPrivacyAccessedAPIType</key>
            <string>NSPrivacyAccessedAPICategoryFileTimestamp</string>
            <key>NSPrivacyAccessedAPITypeReasons</key>
            <array>
                <string>3B52.1</string>
            </array>
        </dict>
    </array>
    <!-- Data collection: TripTracker does not collect or share user data with third parties.
         No NSPrivacyTracking = true. All user-owned data stays in CloudKit private DB. -->
    <key>NSPrivacyTracking</key>
    <false/>
    <key>NSPrivacyTrackingDomains</key>
    <array/>
    <key>NSPrivacyCollectedDataTypes</key>
    <array/>
</dict>
</plist>
```

### How to Add PrivacyInfo.xcprivacy to the Project

1. In Xcode: File → New → File from Template → Resource → App Privacy → name it `PrivacyInfo.xcprivacy`.
2. Add to the **main app target** (`TripTracker`) — check the box in the "Targets" sheet.
3. Add to the **Share Extension target** (`TripTrackerShareExtension`) — the extension uses App Group UserDefaults, which is a required-reason API.
4. Verify in Build Phases → Copy Bundle Resources that `PrivacyInfo.xcprivacy` appears for both targets.

[ASSUMED — step-by-step Xcode UI flow; Apple's documentation confirms the file must be added as a bundle resource to each target, but Xcode 16 UI details may differ slightly]

---

## CloudKit Dev → Prod Promotion (LAUNCH-RUNBOOK.md inputs)

### The Hard Gate (D-11, D-12 from CONTEXT.md)

Before any TestFlight or App Store build is submitted:
- CloudKit Production schema must be deployed from Development
- TestFlight defaults to Production — no deployment = all sync silently fails
- Records from Development do NOT transfer to Production

### Exact Steps for LAUNCH-RUNBOOK.md

1. **Finish all schema changes in Development first.** Run the app in Xcode on a device or simulator at least once so CloudKit JIT schema creation has written all record types.
2. **Open CloudKit Console.** Navigate to `icloud.developer.apple.com` → CloudKit Console → select container `iCloud.com.lauterstar.TripTracker`.
3. **Select the Development environment** in the top-left environment switcher.
4. **Navigate to Schema → Record Types.** Verify all six record types are present: `CD_SavedPlace`, `CD_NationalPark`, `CD_Trail`, `CD_CompletionRecord`, `CD_TripPlan`, `CD_ItineraryItem`. (SwiftData prefixes record types with `CD_`.)
5. **Click "Deploy Schema Changes to Production."** The button is in the upper-right area of the Schema section.
6. **Confirm the deployment** in the dialog. The system shows which record types will be added.
7. **Switch to Production environment** in the console and verify all six record types appear.
8. **Archive and upload the build** to TestFlight (or App Store) only AFTER step 7 is confirmed.

### 2-Device Sync Test Procedure

1. **Device A:** Install the app (TestFlight or development build with Production entitlement). Sign in with Apple. Save one new place.
2. **Wait ≤ 30 seconds** on stable Wi-Fi.
3. **Device B:** Same Apple ID. The new place must appear without any manual refresh.
4. **Edit the place name on Device A.** Verify the edit propagates to Device B within 30 seconds.
5. **Delete the place on Device A.** Verify the place disappears from Device B within 30 seconds.
6. **Repeat A→B in the B→A direction** (save on Device B, verify on Device A).

### CloudKit Console → Production Entitlement Note

For a Development-signed build (Xcode run), the app connects to the Development CloudKit environment by default. For App Store / TestFlight builds, it connects to Production. If you need a TestFlight build to connect to Development (for internal testing pre-schema-deploy), add:

```xml
<!-- TripTracker.entitlements — DEVELOPMENT ONLY — revert before App Store submission -->
<key>com.apple.developer.icloud-container-environment</key>
<array>
    <string>Development</string>
</array>
```

**REMOVE this entitlement** before creating the App Store submission build.
[CITED: fatbobman.com/en/snippet/why-core-data-or-swiftdata-cloud-sync-stops-working-after-app-store-login/]

---

## State of the Art

| Old Approach | Current Approach | When Changed | Impact |
|--------------|------------------|--------------|--------|
| `CLGeocoder` for geocoding | `MKGeocodingRequest` (new iOS 26) | WWDC25 | `CLGeocoder` is deprecated; Phase 6 backup code does not geocode, no impact |
| `FileDocument` + `fileExporter` only | `ShareLink(item: fileURL)` for share sheet + `fileExporter` for Save-to-Files | iOS 16+ | Both are in-use simultaneously; ShareLink with `Transferable` still has the Save-to-Files bug (FB11766691, unfixed in iOS 18) |
| Manual `PrivacyInfo.xcprivacy` required | Required since May 1, 2024 for App Store | May 2024 | This phase adds the first manifest; required for any App Store submission |

**Deprecated/outdated:**
- `ShareLink(item: customTransferable, subject:)` for Save-to-Files: Known bug (FB11766691), avoid for the "Save to Files" UX path. Use `fileExporter` instead. [CITED: developer.apple.com/forums/thread/719429]
- `NSPersistentCloudKitContainer.initializeCloudKitSchema()`: Not relevant (project uses `ModelConfiguration(cloudKitDatabase: .automatic)`). Mentioned here because it's a common search result that does not apply to SwiftData-based CloudKit sync.

---

## Assumptions Log

| # | Claim | Section | Risk if Wrong |
|---|-------|---------|---------------|
| A1 | DTO flattening of TripPlan/ItineraryItems avoids encoding cycle | Architecture Patterns / Pattern 1 | If wrong, the encoding cycle produces a runtime `EncodingError`. Fix: verify with a unit test before wiring UI. Low risk — the pattern is mechanically sound. |
| A2 | `NSPrivacyAccessedAPICategoryFileTimestamp` is triggered by `FileManager` temp-file writes in `BackupRestoreActor` | PrivacyInfo.xcprivacy | If incorrect category is listed: App Store rejection with corrective feedback. Apple's review typically identifies missing/wrong reason codes rather than silently rejecting. Mitigation: consult current Apple Required Reasons page before submission. |
| A3 | No disk space or boot time APIs are used by TripTracker's own code | PrivacyInfo.xcprivacy | If a transitive dependency or new Phase 6 code introduces these, the manifest will need updating. Risk: low, as no new SDKs are introduced. |
| A4 | ShareLink `item: fileURL` consistently offers "Save to Files" (URL-based sharing) | Pattern 5 | Apple may change behavior in iOS 26. `fileExporter` is the fallback for Save-to-Files so this is low-risk. |
| A5 | Custom branded `.triptracker` UTType is not needed for v1.0 | UTType Recommendation | If App Review flags `.json` backup files as confusing to reviewers, a branded type would need to be added. Extremely low risk. |

---

## Open Questions (RESOLVED)

1. **Does Phase 6 code introduce any new `NSPrivacyAccessedAPICategoryFileTimestamp` triggers beyond what's listed?**
   - What we know: `FileManager.temporaryDirectory` + `Data.write(to:)` in `BackupRestoreActor` are file-timestamp-adjacent APIs.
   - What's unclear: Apple's exact definition of which syscalls trigger this category; the official Required Reasons page should be checked at implementation time.
   - Recommendation: Audit all new `FileManager`, `Data(contentsOf:)`, and file attribute calls in Phase 6 code before submitting to App Store.
   - RESOLVED: Delegated to the App Review pre-flight step — the FileManager/file-attribute audit is an explicit line item in `docs/APP-REVIEW-CHECKLIST.md` (plan 06-03 T2), and the `3B52.1` file-timestamp reason code is declared in `PrivacyInfo.xcprivacy` (plan 06-04 T2). No plan-blocking impact.

2. **Does the Share Extension target need `PrivacyInfo.xcprivacy`?**
   - What we know: The extension uses App Group `UserDefaults` (a required-reason API). The extension process is a separate binary.
   - What's unclear: Whether Apple's App Store tooling validates the extension's binary separately from the main app.
   - Recommendation: Add `PrivacyInfo.xcprivacy` to the Share Extension target as well to be safe. This is documented in D-13 intent.
   - RESOLVED: CONTEXT.md D-13 + plan 06-04 T2 add the manifest to the app target; dual-target (Share Extension) membership is called out for the human verifier in the 06-04 checkpoint and the App Review checklist. Implemented per recommendation.

3. **SwiftUI `fileExporter` behavior in iOS 26 Liquid Glass UI — any visual regressions?**
   - What we know: `fileExporter` is a stable API since iOS 17. iOS 26 renames/reskins UI but the underlying file-picker is OS-provided.
   - What's unclear: Whether iOS 26's new design system changes the document picker appearance in ways that affect usability.
   - Recommendation: Test on iOS 26 device/simulator during implementation; no code change expected.
   - RESOLVED: No code change required (OS-provided picker). Visual check folded into the manual export/restore UAT in `06-VALIDATION.md`. Non-blocking.

---

## Environment Availability

| Dependency | Required By | Available | Version | Fallback |
|------------|------------|-----------|---------|----------|
| Xcode with iOS 26 SDK | Build + test | (developer must verify) | Xcode 26 beta | — |
| iCloud account on device | 2-device sync test | Manual gate | — | — |
| CloudKit Console access | Schema promotion | Web browser | — | — |
| Two physical devices + same Apple ID | 2-device sync verification | Manual gate (human) | — | Cannot simulate cross-device sync reliably in simulator |

---

## Validation Architecture

### Test Framework

| Property | Value |
|----------|-------|
| Framework | Swift Testing (`import Testing`) — established pattern across all phases |
| Config file | Xcode project test target; no separate config file |
| Quick run command | `Cmd+U` (single test class) or `swift test --filter BackupTests` |
| Full suite command | `Cmd+U` (full test suite in Xcode) |

### Phase Requirements → Test Map

| Req ID | Behavior | Test Type | Automated Command | File Exists? |
|--------|----------|-----------|-------------------|--------------|
| SETT-02 | Export produces valid JSON with `schemaVersion: "4.0.0"` and correct type arrays | unit | `swift test --filter BackupEnvelopeTests/testExportProducesValidJSON` | ❌ Wave 0 |
| SETT-02 | Exported JSON round-trips: decode envelope, verify counts match inserted models | unit | `swift test --filter BackupEnvelopeTests/testRoundTrip` | ❌ Wave 0 |
| SETT-03 | Import with matching schemaVersion inserts new records | unit | `swift test --filter BackupEnvelopeTests/testRestoreInsertsNewRecords` | ❌ Wave 0 |
| SETT-03 | Import with UUID collision skips duplicate, does not double-insert | unit | `swift test --filter BackupEnvelopeTests/testRestoreSkipsDuplicates` | ❌ Wave 0 |
| SETT-03 | Import with mismatched schemaVersion throws `BackupError.schemaMismatch` | unit | `swift test --filter BackupEnvelopeTests/testVersionMismatchThrows` | ❌ Wave 0 |
| SETT-03 | Import with dangling ItineraryItem.planID succeeds (D-07 tolerance) | unit | `swift test --filter BackupEnvelopeTests/testDanglingPlanIDTolerated` | ❌ Wave 0 |
| D-02 | Park/trail flags only export visited/completed status; no NPS metadata fields | unit | `swift test --filter BackupEnvelopeTests/testParkFlagsContainNoMetadata` | ❌ Wave 0 |

### Critical Test Constraints (from project memory)

All `BackupEnvelopeTests` containers MUST use `Schema(SchemaV4.models)`:
```swift
private func makeContainer() throws -> ModelContainer {
    let schema = Schema(SchemaV4.models)    // ALWAYS SchemaV4 — not V1/V2/V3
    let config = ModelConfiguration(schema: schema, isStoredInMemoryOnly: true)
    return try ModelContainer(for: schema, configurations: [config])
}
```

Never pass `migrationPlan:` to `ModelContainer` in tests. [VERIFIED: project memory]

### Sampling Rate

- **Per task commit:** Run `BackupEnvelopeTests` suite (< 5 seconds, pure in-memory)
- **Per wave merge:** Full test suite — all existing + new backup tests
- **Phase gate:** Full suite green before `/gsd:verify-work`

### Wave 0 Gaps

- [ ] `TripTrackerTests/BackupTests/BackupEnvelopeTests.swift` — 7 tests covering REQ SETT-02, SETT-03, D-02, D-07
- [ ] No framework install needed — Swift Testing already wired

---

## Security Domain

### Applicable ASVS Categories

| ASVS Category | Applies | Standard Control |
|---------------|---------|-----------------|
| V2 Authentication | No | Backup is per-user data; SIWA already handles identity |
| V3 Session Management | No | Not applicable to file export/import |
| V4 Access Control | Yes (limited) | `fileImporter` is user-initiated; no server-side access control needed |
| V5 Input Validation | Yes | JSON decode must handle malformed backup files without crash; version mismatch must be caught and surfaced, not thrown to crash |
| V6 Cryptography | No | Backup files are unencrypted JSON (plain user data, user controls the file) |

### Known Threat Patterns

| Pattern | STRIDE | Standard Mitigation |
|---------|--------|---------------------|
| Malformed JSON backup causes crash | Denial of Service | `try JSONDecoder().decode(...)` wrapped in `do/catch`; surface error as user-readable message, never propagate as crash |
| Version mismatch silent ignore | Tampering | Explicit `guard envelope.schemaVersion == "4.0.0" else { throw BackupError.schemaMismatch(...) }` (D-04) |
| Oversized backup file exhausting memory | Denial of Service | Unlikely at this app's data scale; no mitigation needed for v1.0 |
| Accidental API key or private credential in backup | Information Disclosure | TripTracker stores no API keys in SwiftData models (keys are in xcconfig/Info.plist only); no mitigation needed |

---

## Sources

### Primary (HIGH confidence)
- `TripTracker/Models/SchemaV4.swift` — canonical field inventory for all six `@Model` types
- `TripTracker/Services/ImportBatchActor.swift` — `@ModelActor` bulk insert + explicit save pattern
- `TripTracker/Features/Capture/KMZImportReviewView.swift` — `fileImporter`, confirm UX, security-scoped URL pattern
- `TripTracker/App/TripTrackerApp.swift` — plan-less `ModelContainer`, schema registration
- Project memory `reference_swiftdata_cross_version_test_cast.md` — test container must use `SchemaV4.models`
- Project memory `reference_fitnesstracker_schema_playbook.md` — never use `migrationPlan:`, all fields optional/default

### Secondary (MEDIUM confidence)
- [fatbobman.com — CloudKit sync stops working after App Store login](https://fatbobman.com/en/snippet/why-core-data-or-swiftdata-cloud-sync-stops-working-after-app-store-login/) — TestFlight → Production pitfall, schema deployment steps
- [fatbobman.com — Codable and enums in SwiftData](https://fatbobman.com/en/posts/considerations-for-using-codable-and-enums-in-swiftdata-models/) — `@Model` Codable pitfalls
- [donnywals.com — Making SwiftData models Codable](https://www.donnywals.com/making-your-swiftdata-models-codable/) — custom encode/decode on `@Model`; relationship cycle risk
- [bugfender.com — Apple privacy requirements](https://bugfender.com/blog/apple-privacy-requirements/) — required-reason API types and reason codes
- [Apple Developer Forum — ShareLink Save to Files bug](https://developer.apple.com/forums/thread/719429) — `Transferable`-based ShareLink missing Save-to-Files; URL-based ShareLink works
- [useyourloaf.com — SwiftUI importing and exporting files](https://useyourloaf.com/blog/swiftui-importing-and-exporting-files/) — `fileExporter`, `fileImporter`, security-scoped resource access patterns

### Tertiary (LOW confidence)
- WebSearch result summaries on UTType, PrivacyInfo.xcprivacy XML structure, CloudKit Console UI steps — cross-verified with codebase patterns; individual steps may differ slightly from current Xcode 26 / CloudKit Console UI.

---

## Metadata

**Confidence breakdown:**
- Standard stack: HIGH — all APIs are already in use in the project; no new dependencies
- DTO architecture: HIGH — SwiftData Codable pitfalls are well-documented; DTO pattern is mechanically sound
- Privacy manifest: MEDIUM — reason codes verified from secondary source (bugfender.com); official Apple Required Reasons page should be checked at submit time
- CloudKit promotion: HIGH — core steps confirmed from multiple sources; exact Console UI may differ
- Test patterns: HIGH — exact test container pattern is project memory (verified from existing test files)
- ShareLink/fileExporter: HIGH — Save-to-Files bug confirmed via Apple forum; URL-based ShareLink workaround is documented

**Research date:** 2026-06-19
**Valid until:** 2026-07-19 (30 days) — iOS 26 is in beta; CloudKit Console UI may shift slightly
