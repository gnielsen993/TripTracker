# Phase 1: Foundation - Research

**Researched:** 2026-05-23
**Domain:** SwiftData VersionedSchema, Swift 6 strict concurrency, CloudKit sync, Sign in with Apple, service protocol stubs
**Confidence:** HIGH

---

<user_constraints>
## User Constraints (from CONTEXT.md)

### Locked Decisions

- **D-01:** Store Apple User ID as a `String` in `AppStorage` / `UserDefaults` only. No `UserProfile` `@Model`. CloudKit private database provides user isolation automatically — no explicit user record is needed.
- **D-02:** Sign-out preserves all local SwiftData records. The app clears the stored Apple User ID from AppStorage and transitions to local-only mode. No data is deleted. Re-signing in reconnects CloudKit sync.
- **D-03:** A `SyncStatusManager` (or equivalent `@Observable`) observes CloudKit account status and notifies the UI of `notSignedIn`, `iCloudUnavailable`, and `synced` states.
- **D-04:** Sync state surfaces as a **floating banner at the top of the active screen** — non-blocking, overlays content without navigation. Two variants: *Not signed in* (includes "Sign In" action, persistent), *iCloud unavailable* (informational only).
- **D-05:** When iCloud comes back online, the banner briefly flips to a **"Synced" confirmation state** (green) then auto-dismisses. "iCloud unavailable" banner does not require user dismissal.
- **D-06:** Protocol depth is **minimal stubs** — just enough signatures to compile and be mockable. Actual async signatures refined in Phase 2, 4, and 5.
- **D-07:** Protocol files live in `TripTracker/Services/`. Mock implementations live in `TripTrackerTests/` only.
- **D-08:** Phase 1's `VersionedSchema` contains **`SavedPlace` only** (schema V1). Future phases bump to V2, V3, etc.
- **D-09:** `TripTrackerApp` switches from `modelContainer(for: SavedPlace.self)` to a `ModelConfiguration(cloudKitDatabase: .automatic)` setup with explicit `ModelContainer(for: schema, configurations: [config])`.

### Claude's Discretion

- Identity store choice (AppStorage string vs UserProfile model): Claude decided AppStorage only.
- Migration strategy (per-phase versions vs additive): Claude decided per-phase versions.

### Deferred Ideas (OUT OF SCOPE)

None — discussion stayed within phase scope.
</user_constraints>

---

<phase_requirements>
## Phase Requirements

| ID | Description | Research Support |
|----|-------------|------------------|
| FOUND-01 | App data model is wrapped in `VersionedSchema` before any CloudKit sync reaches a real device | VersionedSchema pattern confirmed; @Attribute(.unique) conflict with CloudKit is a critical finding that must be resolved in V1 schema |
| FOUND-02 | User can sign in with Apple; app stores identity via CloudKit private database | SIWA with `SignInWithAppleButton`, `getCredentialState` on launch, AppStorage string for user ID all confirmed |
| FOUND-03 | User's saved places sync across Apple devices via CloudKit | `ModelConfiguration(cloudKitDatabase: .automatic)` confirmed; CloudKit schema rules for SavedPlace identified |
| FOUND-04 | App degrades gracefully to local-only if user is not signed in to iCloud | `CKAccountStatus` observation via `CKAccountChanged` notification confirmed; SyncStatusManager pattern mirrors ThemeManager |
| FOUND-05 | All service dependencies are mockable protocols for TDD | Swift 6 `Sendable` protocol pattern confirmed; Swift Testing framework already in use in test target |
</phase_requirements>

---

## Summary

Phase 1 establishes the four load-bearing pillars every subsequent phase depends on: a versioned and CloudKit-compatible SwiftData schema, Swift 6 strict concurrency enforced at the project level, Sign in with Apple authentication with graceful local-only degradation, and three service protocol stubs that make all business logic testable from day one.

The most critical finding is a **schema-breaking conflict** in the existing `SavedPlace.swift`: the `@Attribute(.unique)` on the `id` property is incompatible with CloudKit sync. CloudKit cannot enforce uniqueness constraints and will refuse to load the `ModelContainer` with `.automatic` CloudKit database if any model carries `@Attribute(.unique)`. The field must be removed in the V1 `VersionedSchema` definition and replaced with application-layer deduplication. All other `SavedPlace` fields are already CloudKit-compatible (raw-string enums, optional coordinates, optional URL).

The existing project is well-positioned for this phase. Swift 6 language mode is already set (`SWIFT_VERSION = 6.0`), the iOS 26.2 deployment target is locked, SIWA and CloudKit entitlements are already present in `TripTracker.entitlements`, the directory skeleton (`Services/`, `Core/`, `Features/`) already exists, and the Swift Testing framework is already configured in the test target.

**Primary recommendation:** Address the `@Attribute(.unique)` incompatibility first, then wrap `SavedPlace` in `SchemaV1`, wire `ModelConfiguration(cloudKitDatabase: .automatic)`, implement `SyncStatusManager` mirroring the `ThemeManager` pattern, add SIWA flows, and define three `Sendable` protocol stubs.

---

## Architectural Responsibility Map

| Capability | Primary Tier | Secondary Tier | Rationale |
|------------|-------------|----------------|-----------|
| SwiftData VersionedSchema | Data / Persistence | — | Schema versioning is a pure data layer concern; no UI or service dependency |
| CloudKit sync enablement | Data / Persistence | — | `ModelConfiguration` wires the persistence layer directly to CloudKit; no app logic mediates it |
| Sign in with Apple auth | App / Core | UI | Identity is established at app boot, stored in AppStorage (Core), surfaced via a button (UI) |
| iCloud account status observation | App / Core | UI | `SyncStatusManager` owns CloudKit monitoring; UI reads it via environment |
| Sync status banner | UI (RootView overlay) | Core (SyncStatusManager) | Banner is a `.overlay` on `RootView`; state comes from `SyncStatusManager` in environment |
| Service protocol definitions | Services | Tests (mocks) | Protocol files in `Services/`; mock implementations confined to test target |
| `SWIFT_STRICT_CONCURRENCY` enforcement | Build / Xcode settings | — | A build setting change; no runtime code needed |

---

## Standard Stack

### Core (Apple Frameworks — no third-party packages this phase)

| Framework | Version | Purpose | Why Standard |
|-----------|---------|---------|--------------|
| SwiftData | iOS 17+ (full iOS 18+) | Persistence and CloudKit sync | Mandated by project; `VersionedSchema`, `SchemaMigrationPlan`, `ModelConfiguration` are all in this framework |
| CloudKit | iOS 17+ | Cross-device private database sync | Mandated; private DB is correct for user-owned data; `CKContainer.accountStatus` drives `SyncStatusManager` |
| AuthenticationServices | iOS 13+ | Sign in with Apple | `SignInWithAppleButton`, `ASAuthorizationAppleIDProvider`, `ASAuthorizationAppleIDCredential` |
| Observation | iOS 17+ | `@Observable` macro for `SyncStatusManager` | Same framework used by the existing `ThemeManager`; mirrors established project pattern |
| Swift Testing | Xcode 16 / Swift 6 | Unit tests | Already bootstrapped in `TripTrackerTests.swift`; `@testable import TripTracker` is in place |

**No external packages are installed or required in Phase 1.** All capabilities are covered by Apple frameworks.

### Package Legitimacy Audit

No external packages are installed in this phase. Section not applicable.

---

## Architecture Patterns

### System Architecture Diagram

```
[TripTrackerApp]
    |
    +-- creates ModelContainer
    |       via SchemaV1 + ModelConfiguration(.automatic)
    |       |
    |       +-- [CloudKit Private DB] <--- auto-sync (when iCloud available)
    |       |
    |       +-- [On-Device SwiftData store] (always present)
    |
    +-- @State SyncStatusManager (observes CKAccountChanged)
    |       |
    |       v
    |   .notSignedIn / .iCloudUnavailable / .synced
    |
    +-- injects .environment(syncStatusManager)
    +-- injects .environment(themeManager)
    |
    v
[RootView]
    +-- TabView (5 tabs, unchanged from Phase 0)
    +-- .overlay(alignment: .top) { SyncStatusBanner }
            |
            reads syncStatusManager.status
            if .notSignedIn -> show banner + "Sign In" button (triggers SIWA flow)
            if .iCloudUnavailable -> show banner, no action
            if .synced (brief) -> show green "Synced", auto-dismiss
            if nil -> no banner

[SyncStatusManager] (@Observable, @MainActor)
    var status: SyncStatus?   // nil = no banner shown
    observes: NotificationCenter CKAccountChanged
    calls: CKContainer.default().accountStatus on launch + on notification

[SIWA flow]
    triggered by banner "Sign In" button or Settings
    ASAuthorizationAppleIDProvider -> ASAuthorizationController
    on success: store userID in @AppStorage("tt.auth.appleUserID")
    on sign-out: clear @AppStorage key (no data deleted)
    on launch: check getCredentialState(forUserID:) -> revoked = clear key

[Services/] (protocol stubs, compiled into main target)
    PlaceLookupService protocol (Sendable)
    ImportService protocol (Sendable)
    PlannerEngine protocol (Sendable)

[TripTrackerTests/] (mocks, test target only)
    MockPlaceLookupService
    MockImportService
    MockPlannerEngine
```

### Recommended Project Structure Changes

```
TripTracker/
  App/
    TripTrackerApp.swift    -- replace .modelContainer(for:) with full ModelContainer init
    RootView.swift          -- add .overlay(alignment: .top) { SyncStatusBanner() }
  Core/
    SyncStatusManager.swift -- new: @Observable, @MainActor, mirrors ThemeManager pattern
    SyncStatus.swift        -- new: enum SyncStatus { notSignedIn, iCloudUnavailable, synced }
  Features/
    Settings/
      SettingsView.swift    -- add sign-in/sign-out row (Auth UI surface #2)
  Models/
    SchemaV1.swift          -- new: enum SchemaV1: VersionedSchema { static var models... }
    SavedPlace.swift        -- KEEP (used as SchemaV1.SavedPlace; see note on @Attribute)
    PlaceEnums.swift        -- unchanged
  Services/
    PlaceLookupService.swift -- new: protocol PlaceLookupService: Sendable
    ImportService.swift      -- new: protocol ImportService: Sendable
    PlannerEngine.swift      -- new: protocol PlannerEngine: Sendable
  Theme/                    -- unchanged
TripTrackerTests/
  Mocks/
    MockPlaceLookupService.swift
    MockImportService.swift
    MockPlannerEngine.swift
  FoundationTests/
    SchemaV1Tests.swift     -- round-trip save/fetch with in-memory container
    SyncStatusManagerTests.swift
    SIWAFlowTests.swift     -- credential state logic (not live auth)
```

### Pattern 1: VersionedSchema with nested @Model

**What:** Each schema version is an enum conforming to `VersionedSchema`. Model types are defined as nested types inside the enum (in an extension). A top-level `typealias` keeps call sites clean.

**When to use:** Required whenever CloudKit sync is enabled — must be in place before any real device ever touches the CloudKit container.

```swift
// Source: fatbobman.com/en/posts + atomicrobot.com SwiftData migrations guide
// Models/SchemaV1.swift

import SwiftData

enum SchemaV1: VersionedSchema {
    static var versionIdentifier = Schema.Version(1, 0, 0)

    static var models: [any PersistentModel.Type] {
        [SchemaV1.SavedPlace.self]
    }
}

extension SchemaV1 {
    @Model
    final class SavedPlace {
        // NOTE: @Attribute(.unique) REMOVED — incompatible with CloudKit
        var id: UUID            // still present, just not constrained unique at DB level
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

        init(...) { ... }  // same as existing
        // computed properties (type, sourceKind, priority, status) unchanged
    }
}

// Top-level alias — all app code uses SavedPlace, not SchemaV1.SavedPlace
typealias SavedPlace = SchemaV1.SavedPlace
```

**Critical note on the V1 `@Attribute(.unique)` removal:** The existing `SavedPlace.swift` carries `@Attribute(.unique) var id: UUID`. This attribute is incompatible with CloudKit: the ModelContainer will fail to load with `.automatic` CloudKit database if this constraint is present. The V1 schema definition inside `SchemaV1` must omit this attribute. The UUID field (`var id: UUID`) is retained for application-level identity; uniqueness is enforced by application code (duplicate check before insert), not by the database. [VERIFIED: fatbobman.com/en/snippet/rules-for-adapting-data-models-to-cloudkit + multiple Apple Developer Forums threads]

### Pattern 2: ModelContainer with CloudKit + optional MigrationPlan

**What:** Replace the `.modelContainer(for:)` scene modifier with an explicit `ModelContainer` created in `TripTrackerApp`, wired to the `SchemaV1` schema and CloudKit private database.

**When to use:** Phase 1 is the only time this is set up from scratch. Subsequent phases add `SchemaMigrationPlan` entries.

```swift
// Source: Manikanta Sirumalla / Donny Wals SwiftData migration guides
// App/TripTrackerApp.swift

import SwiftUI
import SwiftData

@main
struct TripTrackerApp: App {
    @State private var themeManager = ThemeManager()
    @State private var syncStatusManager = SyncStatusManager()

    let container: ModelContainer = {
        let schema = Schema(SchemaV1.models)
        let config = ModelConfiguration(
            schema: schema,
            cloudKitDatabase: .automatic
        )
        do {
            return try ModelContainer(for: schema, configurations: [config])
        } catch {
            fatalError("Failed to create ModelContainer: \(error)")
        }
    }()

    var body: some Scene {
        WindowGroup {
            RootView()
                .environment(themeManager)
                .environment(syncStatusManager)
                .preferredColorScheme(themeManager.mode.preferredColorScheme)
        }
        .modelContainer(container)
    }
}
```

**V1 only — no migration plan needed yet.** A `SchemaMigrationPlan` is only required when a V2 schema is introduced. Phase 1 has a single schema version; SwiftData handles first-install schema creation automatically. [VERIFIED: Donny Wals deep-dive + atomicrobot.com guide]

**When Phase 2 adds TripPlan model (V2):**
```swift
enum AppMigrationPlan: SchemaMigrationPlan {
    static var schemas: [any VersionedSchema.Type] = [SchemaV1.self, SchemaV2.self]
    static var stages: [MigrationStage] = [
        MigrationStage.lightweight(fromVersion: SchemaV1.self, toVersion: SchemaV2.self)
    ]
}
// Then: ModelContainer(for: schema, migrationPlan: AppMigrationPlan.self, configurations: [config])
```

### Pattern 3: @ModelActor for background contexts

**What:** The `@ModelActor` macro creates an actor with a serial executor tied to a private background queue. It provides a `modelContext` property for safe background SwiftData operations. `PersistentIdentifier` (not model instances) is used to cross actor boundaries.

**When to use:** Any time work happens off the main actor — import parsing, sync conflict resolution, bulk operations. Phase 1 creates this as infrastructure; Phase 4 (import) will use it heavily.

```swift
// Source: fatbobman.com/en/posts/concurret-programming-in-swiftdata
// This is infrastructure for future phases; Phase 1 may define the actor shell

@ModelActor
actor PlaceDataActor {
    func insertPlace(_ place: SchemaV1.SavedPlace) throws -> PersistentIdentifier {
        modelContext.insert(place)
        try modelContext.save()
        return place.persistentModelID
    }

    func fetchPlace(id: PersistentIdentifier) -> SchemaV1.SavedPlace? {
        self[id, as: SchemaV1.SavedPlace.self]
    }
}

// Callers pass PersistentIdentifier across actor boundaries, not model instances
// ModelContainer and PersistentIdentifier are Sendable; @Model instances are not
```

### Pattern 4: SyncStatusManager (@Observable, @MainActor)

**What:** An `@Observable @MainActor` class that mirrors `ThemeManager`. Observes `CKAccountChanged` notifications and calls `CKContainer.default().accountStatus` to determine current state. Injected via `.environment()` in `TripTrackerApp`.

```swift
// Source: cocoacasts.com CloudKit account status + ThemeManager pattern (codebase)
// Core/SyncStatusManager.swift

import Observation
import CloudKit
import SwiftUI

enum SyncStatus {
    case notSignedIn       // iCloud account absent; "Sign In" banner, persistent
    case iCloudUnavailable // restricted or temporarily unavailable; info banner only
    case synced            // just came back online; auto-dismisses after ~2s
}

@Observable
@MainActor
final class SyncStatusManager {
    private(set) var status: SyncStatus? = nil  // nil = no banner shown

    func start() {
        Task { await checkAccountStatus() }
        NotificationCenter.default.addObserver(
            self,
            selector: #selector(accountDidChange),
            name: Notification.Name.CKAccountChanged,
            object: nil
        )
    }

    @objc private func accountDidChange(_ notification: Notification) {
        Task { @MainActor in
            await checkAccountStatus()
        }
    }

    private func checkAccountStatus() async {
        do {
            let accountStatus = try await CKContainer.default().accountStatus()
            switch accountStatus {
            case .available:
                // briefly show "Synced" then clear
                status = .synced
                try? await Task.sleep(for: .seconds(2))
                status = nil
            case .noAccount:
                status = .notSignedIn
            case .restricted, .temporarilyUnavailable:
                status = .iCloudUnavailable
            case .couldNotDetermine:
                status = nil
            @unknown default:
                status = nil
            }
        } catch {
            status = nil
        }
    }
}
```

**Integration point:** `RootView` reads `syncStatusManager.status` and applies `.overlay(alignment: .top)` with `SyncStatusBanner`. [ASSUMED: CKContainer.accountStatus async/await API shape; documented callback form is confirmed — async overload should exist in iOS 17+ but exact signature not verified via official docs in this session]

### Pattern 5: Sign in with Apple

**What:** `SignInWithAppleButton` in SwiftUI triggers `ASAuthorizationAppleIDProvider`. On first sign-in, Apple provides the user ID string and optionally name/email. Only the user ID string is stored. On subsequent launches, `getCredentialState(forUserID:)` is called to verify the credential is still valid.

```swift
// Source: createwithswift.com SIWA guide + Apple Developer Documentation

// In banner "Sign In" button or Settings:
SignInWithAppleButton(.signIn) { request in
    request.requestedScopes = []  // D-01: no email/name requested — CloudKit private DB provides identity isolation
} onCompletion: { result in
    switch result {
    case .success(let auth):
        guard let credential = auth.credential as? ASAuthorizationAppleIDCredential else { return }
        // Store only the user ID string — name/email not needed for CloudKit-only identity
        UserDefaults.standard.set(credential.user, forKey: "tt.auth.appleUserID")
    case .failure:
        break
    }
}

// On app launch — check credential is still valid:
func checkSIWACredential(userID: String) async {
    let provider = ASAuthorizationAppleIDProvider()
    do {
        let state = try await provider.credentialState(forUserID: userID)
        switch state {
        case .authorized: break                              // still valid
        case .revoked, .notFound:
            UserDefaults.standard.removeObject(forKey: "tt.auth.appleUserID")
        default: break
        }
    } catch { }
}
```

**Name/email handling:** Apple sends `fullName` and `email` only on first authorization. The app does NOT need to store them — per D-01, only the user ID string is kept. [VERIFIED: createwithswift.com guide + multiple SIWA implementation sources]

### Pattern 6: Sendable service protocol stubs

**What:** Three protocols in `TripTracker/Services/` conforming to `Sendable`. Phase 1 stubs have placeholder `async throws` methods — just enough to compile and accept mock implementations in the test target.

```swift
// Source: Swift Forums + swift.org concurrency documentation
// Services/PlaceLookupService.swift

public protocol PlaceLookupService: Sendable {
    func search(query: String) async throws -> [PlaceLookupResult]
}

// Services/ImportService.swift
public protocol ImportService: Sendable {
    func extractPlace(from url: URL) async throws -> ImportedPlaceCandidate
}

// Services/PlannerEngine.swift
public protocol PlannerEngine: Sendable {
    func generateDayTrip(from places: [PersistentIdentifier], startingAt origin: CLLocationCoordinate2D) async throws -> TripPlan
}

// TripTrackerTests/Mocks/MockPlaceLookupService.swift
struct MockPlaceLookupService: PlaceLookupService {
    func search(query: String) async throws -> [PlaceLookupResult] { [] }
}
```

**Swift 6 protocol + Sendable rule:** Protocol methods with `async` parameters that are not `Sendable` (e.g., `FetchDescriptor`) cannot cross actor boundaries. Phase 1 stubs avoid this by using only `Sendable`-safe parameter types: `String`, `URL`, `PersistentIdentifier`, `CLLocationCoordinate2D`. [ASSUMED: exact parameter types — Phase 2/4/5 will refine these]

### Anti-Patterns to Avoid

- **`@Attribute(.unique)` on CloudKit-synced models:** Causes ModelContainer to refuse to load. Remove from all models before enabling CloudKit. Use application-layer deduplication instead.
- **`.deleteRule: .deny` on relationships:** Not supported by CloudKit. All relationship delete rules must be `.cascade`, `.nullify`, or `.noAction`.
- **Non-optional relationships without default values:** CloudKit requires all properties to be optional or have defaults. Any relationship added in V2+ must be `var trips: [TripPlan]? = nil`, not `var trips: [TripPlan]`.
- **Passing `@Model` instances across actor boundaries:** `@Model` objects are not `Sendable`. Always pass `PersistentIdentifier` and re-fetch on the receiving actor.
- **Creating `ModelContext` on the wrong actor:** Always create `ModelContext` on the actor that will use it. Do not pass a context created on `@MainActor` into a background `@ModelActor`.
- **Putting mock implementations in the production target:** Mocks belong exclusively in `TripTrackerTests/`. The production target must not have any mock types compiled into it.
- **Checking `CKAccountStatus` only once at launch:** Account status can change mid-session (user signs out of iCloud in Settings). Always observe `CKAccountChanged` notifications for the lifetime of the app.
- **Using `modelContainer(for: SavedPlace.self)` scene modifier with CloudKit:** This convenience modifier does not accept a custom `ModelConfiguration`. Replace with an explicit `ModelContainer` created before `WindowGroup`.

---

## Don't Hand-Roll

| Problem | Don't Build | Use Instead | Why |
|---------|-------------|-------------|-----|
| Cross-device sync | Custom sync engine | `ModelConfiguration(cloudKitDatabase: .automatic)` | Handles conflict resolution, delta sync, and retry automatically |
| Schema migrations | Custom migration code for V1→V2 | `MigrationStage.lightweight(fromVersion:toVersion:)` | SwiftData lightweight migration handles additive changes (new optional fields, new models) with zero code |
| Actor-safe database operations | Custom threading with `DispatchQueue` | `@ModelActor` macro | Macro generates `DefaultSerialModelExecutor` wiring; hand-rolling this is error-prone |
| iCloud account monitoring | Polling timer | `CKAccountChanged` notification + `CKContainer.accountStatus` | System-delivered notification; no polling needed |
| Apple auth session management | Custom token refresh / JWT validation | `ASAuthorizationAppleIDProvider.getCredentialState` | Apple manages token validity; app only needs to verify on launch |

**Key insight:** Every infrastructure piece in Phase 1 has a first-party Apple API. Custom solutions in this domain add complexity without benefit and create upgrade friction.

---

## Common Pitfalls

### Pitfall 1: @Attribute(.unique) breaks CloudKit ModelContainer load
**What goes wrong:** Calling `try ModelContainer(for: schema, configurations: [cloudKitConfig])` crashes with an error about unique constraints not being supported by CloudKit, even in development.
**Why it happens:** CloudKit's architecture is distributed — unique constraint enforcement requires cross-device atomic transactions that CloudKit does not support.
**How to avoid:** Remove `@Attribute(.unique)` from the `SchemaV1.SavedPlace` definition. The UUID field stays but without the database-level constraint. Add a pre-insert duplicate check in the save path.
**Warning signs:** `ModelContainer` initialization throws immediately on first launch with CloudKit enabled.

### Pitfall 2: CKAccountStatus.available does not mean CloudKit is syncing
**What goes wrong:** `SyncStatusManager` shows "Synced" immediately when `available` is returned, but CloudKit may still be doing initial push/pull.
**Why it happens:** `available` means the account is accessible, not that the current operation completed. SwiftData's CloudKit sync is background and eventual.
**How to avoid:** The "Synced" banner is purely a response to transitioning back to `.available` after being in a degraded state — not a confirmation of a specific write. This is the correct behavior per D-05; no changes needed, just set the right expectation.
**Warning signs:** Users report "it shows synced but my other device doesn't have the data yet" — this is expected behavior, not a bug.

### Pitfall 3: CKAccountChanged notification not received in simulator
**What goes wrong:** `SyncStatusManager` appears to not observe account changes during development testing.
**Why it happens:** The iOS Simulator may not reliably deliver `CKAccountChanged` for sign-in/sign-out in iCloud Settings.
**How to avoid:** Test account status changes on a real device or verify the `SyncStatusManager` logic via unit tests with a mock CKContainer wrapper.
**Warning signs:** Sign-out in simulator iCloud settings does not trigger the banner update.

### Pitfall 4: SchemaV1 model and existing SavedPlace.swift coexist
**What goes wrong:** The app has `SavedPlace` defined in `Models/SavedPlace.swift` AND `SchemaV1.SavedPlace` in `Models/SchemaV1.swift`, causing a duplicate type name.
**Why it happens:** The typealias pattern requires the original `SavedPlace.swift` definition to be removed or converted.
**How to avoid:** Either (a) move the `@Model final class SavedPlace` body into `Models/SchemaV1.swift` as `SchemaV1.SavedPlace` and delete the original file, or (b) keep the class in `SavedPlace.swift` but move it into the `SchemaV1` enum extension and add `typealias SavedPlace = SchemaV1.SavedPlace` at file scope. Option (a) is cleaner.
**Warning signs:** Compiler error: "invalid redeclaration of 'SavedPlace'" or "ambiguous use of 'SavedPlace'".

### Pitfall 5: SWIFT_STRICT_CONCURRENCY = complete reveals pre-existing issues
**What goes wrong:** Adding the build setting produces dozens of warnings or errors in `RootView.swift`, `ThemeManager.swift`, and other Phase 0 files that are not part of Phase 1's scope.
**Why it happens:** Phase 0 may have been developed without strict concurrency. `@Observable` classes not annotated `@MainActor` are a common source.
**How to avoid:** Add the build setting and fix all new errors before committing. The existing `ThemeManager` already has `@MainActor` — confirm all other `@Observable` classes are similarly annotated.
**Warning signs:** Warnings about non-`Sendable` types captured in `Task` closures, or `@State` access from non-main-actor context.

### Pitfall 6: VersionedSchema model version identifier collision
**What goes wrong:** Creating `SchemaV1` and `SchemaV2` in Phase 2 fails because both versions have the same `Schema.Version(1, 0, 0)` identifier.
**Why it happens:** Copy-paste error when scaffolding the V2 schema.
**How to avoid:** V1 uses `Schema.Version(1, 0, 0)`, V2 uses `Schema.Version(2, 0, 0)`. Enforce this in code review.
**Warning signs:** Runtime error: "current and next model references cannot be equal" when `SchemaMigrationPlan` is evaluated.

### Pitfall 7: CloudKit container iCloud.com.lauterstar.TripTracker must be created in development first
**What goes wrong:** CloudKit sync silently does nothing — no errors, no data transfer.
**Why it happens:** The CloudKit container listed in the entitlements file (`iCloud.com.lauterstar.TripTracker`) must be created in the CloudKit Dashboard under the development environment before first use.
**How to avoid:** Visit [CloudKit Dashboard](https://icloud.developer.apple.com/dashboard/). Confirm the container exists. When running with `.automatic`, SwiftData will attempt schema deployment automatically in development — but the container must exist first.
**Warning signs:** No records appear in CloudKit Dashboard; no errors in console either.

---

## Code Examples

### VersionedSchema V1 definition

```swift
// Source: atomicrobot.com/blog/an-unauthorized-guide-to-swiftdata-migrations
// Models/SchemaV1.swift

import SwiftData

enum SchemaV1: VersionedSchema {
    static var versionIdentifier = Schema.Version(1, 0, 0)
    static var models: [any PersistentModel.Type] { [SchemaV1.SavedPlace.self] }
}

extension SchemaV1 {
    @Model
    final class SavedPlace {
        var id: UUID       // @Attribute(.unique) REMOVED — CloudKit incompatible
        var name: String
        var typeRaw: String
        // ... all other fields from existing SavedPlace.swift
        // All fields are either optional or have defaults — CloudKit compatible
    }
}

typealias SavedPlace = SchemaV1.SavedPlace
```

### ModelContainer init (Phase 1 — no migration plan)

```swift
// Source: Donny Wals deep-dive on SwiftData migrations
let schema = Schema(SchemaV1.models)
let config = ModelConfiguration(schema: schema, cloudKitDatabase: .automatic)
let container = try ModelContainer(for: schema, configurations: [config])
```

### ModelContainer init (Phase 2+ — with migration plan, for reference)

```swift
// Source: Donny Wals / atomicrobot.com
let container = try ModelContainer(
    for: schema,
    migrationPlan: AppMigrationPlan.self,
    configurations: [config]
)
```

### CKAccountStatus check (async/await form)

```swift
// Source: cocoacasts.com handling account status changes with CloudKit
// Note: async overload is a Swift concurrency wrapper; callback form is the confirmed API
let status = try await CKContainer.default().accountStatus()
```

### getCredentialState on launch

```swift
// Source: Apple Developer Documentation ASAuthorizationAppleIDProvider
let provider = ASAuthorizationAppleIDProvider()
let state = try await provider.credentialState(forUserID: storedUserID)
// .authorized -> proceed; .revoked / .notFound -> clear stored ID
```

---

## State of the Art

| Old Approach | Current Approach | When Changed | Impact |
|--------------|------------------|--------------|--------|
| `@Model` without VersionedSchema + `modelContainer(for:)` | `VersionedSchema` + explicit `ModelContainer` with `ModelConfiguration` | Required before first CloudKit sync | Field names are permanent once synced; must be done pre-production |
| `.deleteRule: .cascade` was optional for apps not using CloudKit | Must use `.cascade` or `.nullify` — never `.deny` — for all CloudKit apps | CloudKit integration requirement (always been true) | Affects future phases when relationships are added |
| Polling iCloud status | `CKAccountChanged` notification | Always correct approach | No polling needed |
| XCTest as default test framework | Swift Testing (`@Test`, `#expect`) | Xcode 16 / iOS 18 | Project already uses Swift Testing — `import Testing` is in `TripTrackerTests.swift` |
| SWIFT_STRICT_CONCURRENCY not set (defaults to Minimal) | `SWIFT_STRICT_CONCURRENCY = complete` | Swift 6 enforcement | Project has `SWIFT_VERSION = 6.0` but the strict concurrency build setting is not yet set — Phase 1 must add it |

**Deprecated/outdated:**
- `.modelContainer(for: SavedPlace.self)` scene modifier: Still valid for non-CloudKit apps, but cannot accept a custom `ModelConfiguration` — must be replaced.
- `CLGeocoder`: Deprecated in iOS 26; replaced by `MKGeocodingRequest`. Not relevant to Phase 1 but noted for downstream phases.

---

## Open Questions (RESOLVED)

1. **CKAccountStatus async/await API surface**
   - What we know: `CKContainer.accountStatus(_:)` callback form is confirmed. Swift concurrency async overload should exist.
   - What's unclear: The exact async signature (`func accountStatus() async throws -> CKAccountStatus`) was not verified against official docs in this session.
   - Recommendation: When implementing, check Swift docs or use `withCheckedThrowingContinuation` to wrap the callback form if the async overload is absent.
   - RESOLVED: Plan 01-04 T1 adopts `withCheckedThrowingContinuation` fallback pattern — works regardless of whether async overload exists.

2. **@Attribute(.unique) removal — deduplication strategy for SavedPlace**
   - What we know: The attribute must be removed for CloudKit. The UUID `id` field is kept.
   - What's unclear: How aggressively Phase 1 should implement app-layer deduplication. Phase 1 only adds one place at a time (no import pipeline yet), so the risk of duplicates is low.
   - Recommendation: Phase 1 removes `@Attribute(.unique)` from the schema definition and documents the intent; application-layer deduplication (fetch by UUID before insert) can be added in Phase 2 when the save flow is built.
   - RESOLVED: Plan 01-02 T1 removes `@Attribute(.unique)` from `SchemaV1.SavedPlace`; app-layer deduplication deferred to Phase 2 save flow.

3. **SyncStatusManager: where to observe the .synced → nil transition**
   - What we know: D-05 says the "Synced" banner auto-dismisses. This requires a `Task.sleep` or `withAnimation` + `DispatchQueue.main.asyncAfter`.
   - What's unclear: Whether `Task.sleep(for:)` inside an `@Observable @MainActor` class is the right pattern or whether a timer is cleaner.
   - Recommendation: `Task.sleep(for: .seconds(2))` inside an `async` method on the `@MainActor` class is idiomatic Swift 6. Use that approach.
   - RESOLVED: Plan 01-04 T1 uses `Task.sleep(for: .seconds(2))` inside `checkAccountStatus()` on the `@MainActor` class.

---

## Environment Availability

| Dependency | Required By | Available | Version | Fallback |
|------------|------------|-----------|---------|----------|
| Xcode | All Swift compilation | Yes | 26.3 (17C529) | — |
| Swift | Language | Yes | 6.2.4 | — |
| iOS 26.2 Simulator | Local testing | Yes | iOS 26.2 (IPHONEOS_DEPLOYMENT_TARGET confirmed) | Real device |
| CloudKit container `iCloud.com.lauterstar.TripTracker` | FOUND-03 | Must be verified | Development | Entitlement present in `.entitlements`; container must exist in CloudKit Dashboard |
| Apple Developer account / signing | CloudKit + SIWA | Yes | Team ID JCWX4BK8GW (in project.pbxproj) | — |
| SWIFT_STRICT_CONCURRENCY = complete | FOUND-01 (success criterion) | Not yet set | Not set in pbxproj | Must be added |

**Missing dependencies with no fallback:**
- CloudKit container existence in Dashboard: The entitlement references `iCloud.com.lauterstar.TripTracker`. This container must exist in the CloudKit Dashboard (development environment) before first run. If it does not, CloudKit sync will silently do nothing. Verify before testing FOUND-03.

**Missing dependencies with fallback:**
- `SWIFT_STRICT_CONCURRENCY = complete` not yet set: Build setting must be added in Phase 1. Current project compiles fine without it (Minimal is the default). Phase 1 plan must add this as an explicit task.

---

## Validation Architecture

### Test Framework

| Property | Value |
|----------|-------|
| Framework | Swift Testing (already bootstrapped in `TripTrackerTests.swift`) |
| Config file | None — Swift Testing is zero-config in Xcode 16 |
| Quick run command | `xcodebuild test -scheme TripTracker -destination 'platform=iOS Simulator,name=iPhone 16'` |
| Full suite command | Same (no separate suites at Phase 1 scale) |

### Phase Requirements → Test Map

| Req ID | Behavior | Test Type | Automated Command | File Exists? |
|--------|----------|-----------|-------------------|-------------|
| FOUND-01 | `SchemaV1` models compile; `ModelContainer` with CloudKit config initializes | Unit (in-memory container) | `xcodebuild test -scheme TripTracker ...` | No — Wave 0 gap |
| FOUND-01 | `SavedPlace` round-trip: insert → fetch → verify fields | Unit (in-memory `ModelContext`) | Same | No — Wave 0 gap |
| FOUND-02 | SIWA credential state logic: authorized / revoked / notFound paths | Unit (mock provider) | Same | No — Wave 0 gap |
| FOUND-03 | CloudKit sync: cross-device is manual; container init with `.automatic` compiles | Unit (container init only) | Same | No — Wave 0 gap |
| FOUND-04 | SyncStatusManager transitions between status states correctly | Unit (mock CKAccountStatus values) | Same | No — Wave 0 gap |
| FOUND-05 | Mock protocol implementations compile and satisfy protocol requirements | Unit (compilation test) | Same | No — Wave 0 gap |

### Sampling Rate
- Per task commit: `xcodebuild build -scheme TripTracker -destination 'platform=iOS Simulator,name=iPhone 16'`
- Per wave merge: `xcodebuild test -scheme TripTracker -destination 'platform=iOS Simulator,name=iPhone 16'`
- Phase gate: Full suite green before `/gsd:verify-work`

### Wave 0 Gaps

- [ ] `TripTrackerTests/FoundationTests/SchemaV1Tests.swift` — covers FOUND-01 (in-memory round-trip)
- [ ] `TripTrackerTests/FoundationTests/SyncStatusManagerTests.swift` — covers FOUND-04
- [ ] `TripTrackerTests/FoundationTests/SIWAFlowTests.swift` — covers FOUND-02 credential state logic
- [ ] `TripTrackerTests/Mocks/MockPlaceLookupService.swift` — covers FOUND-05
- [ ] `TripTrackerTests/Mocks/MockImportService.swift` — covers FOUND-05
- [ ] `TripTrackerTests/Mocks/MockPlannerEngine.swift` — covers FOUND-05

Note: Cross-device sync (FOUND-03 full acceptance criterion) requires two real devices with a shared iCloud account. This cannot be automated in unit tests and must be verified manually as part of the phase gate.

---

## Security Domain

### Applicable ASVS Categories

| ASVS Category | Applies | Standard Control |
|---------------|---------|-----------------|
| V2 Authentication | Yes | Sign in with Apple (`ASAuthorizationAppleIDProvider`) — never roll custom auth |
| V3 Session Management | Yes | CloudKit private DB provides implicit session scoping; `getCredentialState` on launch handles revocation |
| V4 Access Control | Yes | CloudKit private DB is automatically user-scoped — no explicit ACL needed for Phase 1 |
| V5 Input Validation | No | Phase 1 creates no user-facing input forms |
| V6 Cryptography | No | No custom crypto; CloudKit and SIWA handle transport security |

### Known Threat Patterns for SwiftData + CloudKit + SIWA

| Pattern | STRIDE | Standard Mitigation |
|---------|--------|---------------------|
| API key leakage via committed secrets | Information Disclosure | No API keys in Phase 1 (CloudKit + SIWA require no embedded keys) |
| Location permission creep | Privacy | Phase 1 requests no location permission; document this explicitly |
| CloudKit container open to unauthenticated access | Tampering / Elevation | Private database is automatically scoped to authenticated iCloud user; no additional ACL needed |
| Stored Apple User ID exfiltration | Information Disclosure | User ID stored in `UserDefaults` only (not Keychain); acceptable for this use case since it is not a secret (it is a stable identifier, not a credential) |
| SIWA credential revoked mid-session | Spoofing | `CKAccountChanged` notification + `SyncStatusManager` handles mid-session revocation; on next launch `getCredentialState` clears stale ID |

**Note on Keychain vs UserDefaults for Apple User ID:** The Apple User ID (`credential.user`) is a stable, opaque identifier — not a token or secret. Storing it in `UserDefaults` is standard practice per Apple's SIWA integration guides. The `identityToken` (a JWT) should never be persisted; it is short-lived and not needed after initial verification. [ASSUMED: this is the conventional approach; Apple's documentation recommends server-side token verification which this app bypasses intentionally per D-01]

---

## Project Constraints (from CLAUDE.md)

These directives from `CLAUDE.md` apply to Phase 1 and must be verified by the planner:

- **Swift 6 language mode** — `SWIFT_VERSION = 6.0` is already set in the project. Confirmed.
- **iOS 26.x floor** — `IPHONEOS_DEPLOYMENT_TARGET = 26.2` is set. Confirmed.
- **SwiftData for local user-owned data** — Phase 1 uses SwiftData exclusively. Confirmed.
- **CloudKit private DB for sync** — `ModelConfiguration(cloudKitDatabase: .automatic)` targets the private database. Confirmed.
- **Sign in with Apple only** — No email/password, no third-party OAuth. SIWA is the only auth flow.
- **Local Theme/ module only** — Phase 1 does not introduce any external design dependencies.
- **No API keys committed** — Phase 1 has no external API dependencies. CloudKit and SIWA require no embedded keys.
- **`@ModelActor` for background contexts** — Phase 1 defines the actor infrastructure; heavy use begins in Phase 4.
- **Never `.deleteRule: .deny` with CloudKit** — Phase 1 schema has no relationships; this constraint applies from Phase 2 onward when `TripPlan` introduces relationships.
- **`VersionedSchema` must wrap models before CloudKit sync reaches a real device** — This is FOUND-01 and is the primary deliverable of Phase 1.
- **TDD — write tests as features are built** — Wave 0 test files must be created before implementation tasks begin.

---

## Assumptions Log

| # | Claim | Section | Risk if Wrong |
|---|-------|---------|---------------|
| A1 | `CKContainer.accountStatus()` has an async/await overload (`async throws -> CKAccountStatus`) | Code Examples | If only callback form exists, wrap with `withCheckedThrowingContinuation`. Low risk — easy fix. |
| A2 | `SyncStatusManager` can use `Task.sleep(for: .seconds(2))` inside an `@Observable @MainActor` class to auto-dismiss the "Synced" banner | Architecture Patterns | If this creates actor hop issues, use `DispatchQueue.main.asyncAfter` instead. Low risk. |
| A3 | The Apple User ID (`credential.user`) is appropriate to store in `UserDefaults` for this use case (non-secret stable identifier) | Security Domain | If security review requires Keychain, change the storage location. Low risk — no downstream impact beyond the key storage site. |
| A4 | Service protocol stub parameter types (`String`, `URL`, `PersistentIdentifier`, `CLLocationCoordinate2D`) are all `Sendable` | Pattern 6 | If `CLLocationCoordinate2D` is not `Sendable` in Swift 6 (it is a C struct — likely fine), use a custom `Sendable` struct wrapper. Verify at implementation time. |

---

## Sources

### Primary (HIGH confidence)
- `TripTracker/Models/SavedPlace.swift` — existing model field inventory, confirmed `@Attribute(.unique)` conflict
- `TripTracker/TripTracker.entitlements` — SIWA and CloudKit entitlements confirmed present
- `TripTracker.xcodeproj/project.pbxproj` — Swift 6, iOS 26.2 target confirmed; `SWIFT_STRICT_CONCURRENCY` not yet set confirmed
- `TripTrackerTests/TripTrackerTests.swift` — Swift Testing (`import Testing`) confirmed as test framework
- WWDC25 session transcript "SwiftData: Dive into inheritance and schema migration" (291) — VersionedSchema, SchemaMigrationPlan confirmed (via CLAUDE.md Technology Stack section, previously verified)
- WWDC24 session transcript "What's new in SwiftData" (10137) — `#Unique`, `#Index`, History API confirmed (via CLAUDE.md)

### Secondary (MEDIUM confidence)
- [fatbobman.com — Rules for Adapting Data Models to CloudKit](https://fatbobman.com/en/snippet/rules-for-adapting-data-models-to-cloudkit/) — CloudKit incompatibilities: no `@Attribute(.unique)`, no `.deny` delete rule, all relationships optional; cross-verified against multiple Apple Developer Forum threads
- [Donny Wals — A Deep Dive into SwiftData Migrations](https://www.donnywals.com/a-deep-dive-into-swiftdata-migrations/) — VersionedSchema enum shape, typealias pattern, ModelContainer init with migrationPlan
- [atomicrobot.com — An Unauthorized Guide to SwiftData Migrations](https://atomicrobot.com/blog/an-unauthorized-guide-to-swiftdata-migrations/) — VersionedSchema nesting pattern confirmed, V1-only = no migration plan needed
- [cocoacasts.com — Handling Account Status Changes With CloudKit](https://cocoacasts.com/handling-account-status-changes-with-cloudkit) — `CKAccountStatus` values, `CKAccountChanged` notification pattern
- [createwithswift.com — Sign in with Apple on a SwiftUI application](https://www.createwithswift.com/sign-in-with-apple-on-a-swiftui-application/) — `SignInWithAppleButton` pattern, credential handling
- [fatbobman.com — Concurrent Programming in SwiftData](https://fatbobman.com/en/posts/concurret-programming-in-swiftdata/) — `@ModelActor`, `PersistentIdentifier` cross-boundary pattern, `DefaultSerialModelExecutor`
- [Apple Developer Forums — @Attribute unique and CloudKit](https://developer.apple.com/forums/thread/731509) — confirms ModelContainer refuses to load with `@Attribute(.unique)` + CloudKit

### Tertiary (LOW confidence)
- Multiple Medium articles (Hacking with Swift, Manikanta Sirumalla) — corroborating migration patterns; treated as LOW because they are community sources, not official docs

---

## Metadata

**Confidence breakdown:**
- VersionedSchema / SchemaMigrationPlan pattern: HIGH — multiple sources, WWDC sessions (via CLAUDE.md)
- @Attribute(.unique) CloudKit incompatibility: HIGH — Apple Developer Forums + fatbobman authoritative CloudKit rules post + multiple corroborating sources
- ModelConfiguration(cloudKitDatabase: .automatic) API: HIGH — confirmed via Apple documentation title + multiple working examples
- SyncStatusManager / CKAccountStatus: MEDIUM — callback form confirmed; async overload assumed
- SIWA credential state pattern: MEDIUM — implementation guides agree; official doc titles confirmed
- Service protocol Sendable stubs: MEDIUM — Swift 6 concurrency rules well-established; specific parameter sendability for CLLocationCoordinate2D assumed

**Research date:** 2026-05-23
**Valid until:** 2026-06-23 (stable Apple SDK domain; 30-day window appropriate)
