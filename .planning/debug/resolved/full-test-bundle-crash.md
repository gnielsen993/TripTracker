---
slug: full-test-bundle-crash
status: resolved
trigger: "Full `xcodebuild test` bundle crashes on the iOS 26.2 simulator — SwiftData 'Failed to cast model SchemaV3.SavedPlace to SavedPlace' + CloudKit CKAccountStatusNoAccount; per-class serial runs pass, full/parallel bundle fails."
created: 2026-06-14
updated: 2026-06-14
---

# Debug Session: full-test-bundle-crash

## Symptoms

- **Expected:** `xcodebuild test -scheme TripTracker` runs the whole test bundle green.
- **Actual:** When the full bundle runs (or under parallel cloned simulators), every test reports `Executed 0 tests, with 0 failures` / fails at 0.000s — the test host process dies. `** TEST FAILED **`.
- **Errors:**
  - `SwiftData/ModelContext.swift:712: Fatal error: Failed to cast model TripTracker.SchemaV3.SavedPlace for PersistentIdentifier(...) to SavedPlace.`
  - `[CloudKit] CoreData+CloudKit: ... Unable to initialize without an iCloud account (CKAccountStatusNoAccount).` (NSCocoaErrorDomain Code=134400)
- **Timeline:** Pre-existing; surfaced 2026-06-11 during the Phase 4 regression gate. NOT caused by Phase 4's changes (KMZ parser / NLTagger) — those don't touch SwiftData models, ModelContainer, or CloudKit.
- **Reproduction:**
  - FAILS: `xcodebuild test -scheme TripTracker -destination 'platform=iOS Simulator,name=iPhone 17'` (full bundle; Xcode spins up parallel "Clone N" simulators).
  - FAILS: `-only-testing:TripTrackerTests -parallel-testing-enabled NO` (still crashes with the SwiftData cast fatal once many persistence classes share one process).
  - PASSES: `-only-testing:<SingleClass> -parallel-testing-enabled NO` — e.g. AddPlaceViewModelTests alone (TEST SUCCEEDED); all 6 Phase-4 ImportTests classes together serially (25 tests, TEST SUCCEEDED).
- **Affected test classes (persistence):** AddPlaceViewModelTests, PlaceDetailTests, MarkVisitedTests, StatsComputationTests, NPSParserTests, SchemaV2Tests. These build in-memory ModelContainers over SchemaV3 / SavedPlace.

## Leading Hypotheses (to test, not assume)

1. The app's main ModelContainer uses CloudKit `.automatic` and initializes during the test host app launch; with no iCloud account in the simulator it errors (CKAccountStatusNoAccount), destabilizing the shared store. Tests should use an in-memory, CloudKit-disabled container.
2. Multiple test classes each create in-memory ModelContainers registering the same `@Model` types in one process → SwiftData global model registration conflict → "Failed to cast model SchemaV3.SavedPlace to SavedPlace" when an object from one container is used against another's type metadata.

## Current Focus

- hypothesis: CONFIRMED — refinement of Hypothesis 2. Cross-schema-version type aliasing in tests, not container count, is the cause.
- test: inspected production ModelContainer, all three schema version files, and every persistence test's container setup + type usage.
- expecting: tests that build a `Schema(SchemaVN.models)` container but fetch/insert the unqualified `SavedPlace` (a typealias to `SchemaV3.SavedPlace`) cause a cross-version cast.
- next_action: apply fix — align test containers with the type they fetch/insert.
- reasoning_checkpoint: Hypothesis 1 (CloudKit) is a red herring — see Eliminated.

## Evidence

- timestamp: 2026-06-14
  what: `TripTracker/App/TripTrackerApp.swift` ModelContainer already guards XCTest via `XCTestConfigurationFilePath` → uses `ModelConfiguration(isStoredInMemoryOnly: true)`. Production path (CloudKit `.automatic`) is only taken when NOT under test. So the host-app container is NOT the fatal cause.
- timestamp: 2026-06-14
  what: Three distinct `@Model` classes named `SavedPlace` exist in the binary — `SchemaV1.SavedPlace`, `SchemaV2.SavedPlace`, `SchemaV3.SavedPlace` — byte-identical frozen copies (same field names, defaults, init). `SchemaV3.swift` defines top-level `typealias SavedPlace = SchemaV3.SavedPlace` (also NationalPark/Trail/CompletionRecord).
- timestamp: 2026-06-14
  what: Persistence tests mix schema versions against the unqualified (V3) alias:
    - `AddPlaceViewModelTests` → `Schema(SchemaV1.models)`, fetches `FetchDescriptor<SavedPlace>` (=V3). MISMATCH.
    - `PlaceDetailTests` → `Schema(SchemaV1.models)`, uses unqualified `SavedPlace`. MISMATCH.
    - `ViewportPredicateTests` → `Schema(SchemaV1.models)`, 6 unqualified `SavedPlace` refs. MISMATCH.
    - `SchemaV1Tests.savedPlaceRoundTrip` → `Schema(SchemaV1.models)`, inserts/fetches unqualified `SavedPlace` (=V3). MISMATCH.
    - `MarkVisitedTests` → `Schema(SchemaV2.models)`, uses unqualified `SavedPlace` (=V3). MISMATCH.
    - `StatsComputationTests` → `Schema(SchemaV2.models)`, 6 unqualified `SavedPlace` refs. MISMATCH.
    - `ImportConfirmViewTests` → `Schema(SchemaV3.models)`, uses unqualified `SavedPlace` (=V3). CONSISTENT (this is why ImportTests pass together).
- timestamp: 2026-06-14
  what: Mechanism — SwiftData keys model metadata by entity name ("SavedPlace") process-globally. When the full bundle loads V1/V2/V3 `SavedPlace` classes together, a container built over `Schema(SchemaV1.models)` materializes a stored object, but `FetchDescriptor<SavedPlace>` (=SchemaV3.SavedPlace) asks SwiftData to cast it to a different class → `ModelContext.swift:712 Fatal error: Failed to cast model TripTracker.SchemaV3.SavedPlace ... to SavedPlace`. The fatal kills the test host → "Executed 0 tests". Per-class serial runs pass because only one version's name→class mapping is exercised in that process slice.

## Eliminated

- timestamp: 2026-06-14
  hypothesis: H1 — CloudKit `CKAccountStatusNoAccount` is the fatal cause.
  why: The host-app container already routes to in-memory under XCTest. The CloudKit log is emitted by an incidental code path and is non-fatal noise; it does not produce the `ModelContext.swift:712` cast fatal. The cast fatal is the process killer.
- timestamp: 2026-06-14
  hypothesis: H2 (literal form) — merely registering the same `@Model` type in multiple in-memory containers conflicts.
  why: Refined. Registering the *same* class repeatedly is fine (ImportTests do this). The conflict is specifically registering one schema version's class while fetching/inserting a *different* version's identically-named class (cross-version aliasing).

## Resolution

- root_cause: Persistence tests build in-memory ModelContainers over historical `Schema(SchemaV1.models)` / `Schema(SchemaV2.models)` but insert and fetch the unqualified `SavedPlace` type, which is a `typealias` to `SchemaV3.SavedPlace`. All three `SchemaVN.SavedPlace` classes are distinct but share the entity name "SavedPlace". In a single-class serial run the name→class mapping stays consistent; in the full bundle all versions load together, so a fetch typed as `SchemaV3.SavedPlace` against a `SchemaV1/V2`-backed store hits `ModelContext.swift:712 Fatal error: Failed to cast model SchemaV3.SavedPlace to SavedPlace`, killing the test host. CloudKit's `CKAccountStatusNoAccount` is unrelated noise.
- fix: Repointed every persistence test container from `Schema(SchemaV1.models)` / `Schema(SchemaV2.models)` to `Schema(SchemaV3.models)`, so the only `SavedPlace`/`NationalPark`/`Trail`/`CompletionRecord` classes registered in the test process are the V3 classes the test bodies already instantiate/fetch via the top-level typealiases. This removes the cross-version entity-name collision. Files changed (8): CoreSaveLoopTests/{AddPlaceViewModelTests, PlaceDetailTests, ViewportPredicateTests}.swift, FoundationTests/SchemaV1Tests.swift, TrackingTests/{MarkVisitedTests, StatsComputationTests, NPSParserTests, SchemaV2Tests, GeoJSONLoaderTests, TrailSeedLoaderTests}.swift. Production CloudKit-backed ModelContainer in TripTrackerApp.swift was NOT touched; no product schema field names changed. Historical `SchemaV1/V2.versionIdentifier` assertions reference the version enums directly and remain valid.
- verification: Full bundle now passes in both previously-failing configurations on iPhone 17 (iOS 26.2): serial `-only-testing:TripTrackerTests -parallel-testing-enabled NO` and the default parallel/cloned-simulator run — both report `** TEST SUCCEEDED **` (65 tests, 21 suites). The `ModelContext.swift:712 Failed to cast` fatal no longer occurs. Residual CloudKit `Code=134407 store was removed from the coordinator` log lines are benign in-memory-store teardown noise; tests pass.
- specialist_hint: swift
