# Phase 1: Foundation - Context

**Gathered:** 2026-05-23
**Status:** Ready for planning

<domain>
## Phase Boundary

Phase 1 delivers the load-bearing infrastructure every subsequent phase builds on: `VersionedSchema` wrapping `SavedPlace` (V1), `SWIFT_STRICT_CONCURRENCY = complete`, CloudKit private database sync wired via `ModelConfiguration(cloudKitDatabase: .automatic)`, Sign in with Apple authentication with graceful degradation to local-only mode, and three service protocols (`PlaceLookupService`, `ImportService`, `PlannerEngine`) as minimal `Sendable` stubs with mock implementations in the test target.

**Requirements covered:** FOUND-01, FOUND-02, FOUND-03, FOUND-04, FOUND-05

</domain>

<decisions>
## Implementation Decisions

### User Identity & Auth
- **D-01:** Store Apple User ID as a `String` in `AppStorage` / `UserDefaults` only. No `UserProfile` `@Model`. CloudKit private database provides user isolation automatically — no explicit user record is needed.
- **D-02:** Sign-out preserves all local SwiftData records. The app clears the stored Apple User ID from AppStorage and transitions to local-only mode. No data is deleted. Re-signing in reconnects CloudKit sync. This directly satisfies FOUND-04.
- **D-03:** A `SyncStatusManager` (or equivalent `@Observable`) observes CloudKit account status and notifies the UI of `notSignedIn`, `iCloudUnavailable`, and `synced` states.

### Graceful Degradation UX
- **D-04:** Sync state surfaces as a **floating banner at the top of the active screen** — non-blocking, overlays content without navigation. Two distinct banner variants:
  - *Not signed in*: includes a "Sign In" action button, persistent until user acts.
  - *iCloud unavailable*: informational only, no action button.
- **D-05:** When iCloud comes back online, the banner briefly flips to a **"Synced" confirmation state** (green) then auto-dismisses. The "iCloud unavailable" banner does not require user dismissal.

### Service Protocols
- **D-06:** Protocol depth is **minimal stubs** — just enough signatures to compile and be mockable. Phase 2, 4, and 5 refine actual async signatures and return types when they know exactly what they need. FOUND-05 only requires mockable, not fully specified.
- **D-07:** Protocol files live in `TripTracker/Services/`. Mock implementations live in `TripTrackerTests/` only — never compiled into the production target.

### VersionedSchema & ModelContainer
- **D-08:** Phase 1's `VersionedSchema` contains **`SavedPlace` only** (schema V1). Subsequent phases that introduce new models (`TripPlan`, `ItineraryItem`, `CompletionRecord`) each bump to a new schema version (V1 → V2 → V3 etc.) via SwiftData lightweight migrations.
- **D-09:** `TripTrackerApp` switches from `modelContainer(for: SavedPlace.self)` to a `ModelConfiguration(cloudKitDatabase: .automatic)` setup. The container is created via `ModelContainer(for: schema, configurations: [config])`.

### Claude's Discretion
- Identity store choice (AppStorage string vs UserProfile model): Claude decided AppStorage only. CloudKit private DB provides implicit isolation; a display name is not needed in Phase 1.
- Migration strategy (per-phase versions vs additive): Claude decided per-phase versions for clarity, even though SwiftData can add models additively without a version bump.

</decisions>

<canonical_refs>
## Canonical References

**Downstream agents MUST read these before planning or implementing.**

### Project Requirements & Scope
- `.planning/REQUIREMENTS.md` — FOUND-01 through FOUND-05 requirements with acceptance criteria
- `.planning/ROADMAP.md` §Phase 1 — Phase goal, success criteria, and dependency chain

### Existing Code (Phase 0 deliverables)
- `TripTracker/Models/SavedPlace.swift` — existing `@Model` to be wrapped in `VersionedSchema`; all field names are final once synced
- `TripTracker/Models/PlaceEnums.swift` — `PlaceType`, `PlaceSourceKind`, `PlacePriority`, `PlaceStatus` raw-string enums (CloudKit-safe pattern already established)
- `TripTracker/App/TripTrackerApp.swift` — current `modelContainer(for:)` call to be replaced with CloudKit-enabled `ModelConfiguration` setup
- `TripTracker/TripTracker.entitlements` — SIWA + CloudKit entitlements already present; no additions needed for Phase 1

### Architecture Constraints
- `CLAUDE.md` §1 Tech/architecture — CloudKit + SIWA as foundation, `@ModelActor` for background contexts, never `.deleteRule: .deny` with CloudKit
- `CLAUDE.md` §3 Data model guardrails — `SavedPlace` fields are the canonical schema; keep additive and versioned

</canonical_refs>

<code_context>
## Existing Code Insights

### Reusable Assets
- `ThemeManager` (`@Observable`, `@AppStorage`-backed): Same pattern to use for `SyncStatusManager` — `@Observable` class with `@AppStorage` for persisted state (Apple User ID), injected via `.environment()`.
- `ThemeMode` / `@AppStorage`: Established `@AppStorage` key pattern in the theme system; mirror this for `appleUserID` storage.

### Established Patterns
- Raw-string enum fields on `@Model` (e.g., `typeRaw: String` with computed `var type: PlaceType`): CloudKit-safe schema pattern. All new model fields should follow this convention.
- `@Model final class` with `@Attribute(.unique) var id: UUID`: The established identity pattern for SwiftData models.

### Integration Points
- `TripTrackerApp.swift`: The `modelContainer` modifier is the sole container creation site — Phase 1 modifies this one call to add CloudKit config.
- `RootView.swift`: The tab shell is the injection point for `SyncStatusManager` environment and the banner overlay.
- `Services/` (currently empty): Phase 1 populates this directory with three protocol files.
- `Core/` (currently empty): Phase 1 may place `SyncStatusManager` here — it is shared infrastructure, not feature-specific.

</code_context>

<specifics>
## Specific Ideas

- The `SyncStatusManager` should mirror the `ThemeManager` pattern: `@Observable` class injected via `.environment()` in `TripTrackerApp`, accessible across all features without tight coupling.
- The floating sync banner should be implemented as a `.overlay(alignment: .top)` on `RootView` — sits above the tab bar content without disrupting navigation hierarchy.
- The "Sign In" button in the "Not signed in" banner should trigger the SIWA flow inline, not navigate to Settings.

</specifics>

<deferred>
## Deferred Ideas

None — discussion stayed within phase scope.

</deferred>

---

*Phase: 1-Foundation*
*Context gathered: 2026-05-23*
