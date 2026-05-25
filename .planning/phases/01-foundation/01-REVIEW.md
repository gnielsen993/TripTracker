---
phase: 01-foundation
reviewed: 2026-05-24T12:00:00Z
depth: standard
files_reviewed: 17
files_reviewed_list:
  - TripTracker.xcodeproj/project.pbxproj
  - TripTracker/App/RootView.swift
  - TripTracker/App/SyncStatusBanner.swift
  - TripTracker/App/TripTrackerApp.swift
  - TripTracker/Core/SyncStatus.swift
  - TripTracker/Core/SyncStatusManager.swift
  - TripTracker/Features/Settings/SettingsView.swift
  - TripTracker/Models/SchemaV1.swift
  - TripTracker/Services/ImportService.swift
  - TripTracker/Services/PlaceLookupService.swift
  - TripTracker/Services/PlannerEngine.swift
  - TripTrackerTests/FoundationTests/SchemaV1Tests.swift
  - TripTrackerTests/FoundationTests/SIWAFlowTests.swift
  - TripTrackerTests/FoundationTests/SyncStatusManagerTests.swift
  - TripTrackerTests/Mocks/MockImportService.swift
  - TripTrackerTests/Mocks/MockPlaceLookupService.swift
  - TripTrackerTests/Mocks/MockPlannerEngine.swift
findings:
  critical: 4
  warning: 5
  info: 4
  total: 13
status: issues_found
---

# Phase 01: Code Review Report

**Reviewed:** 2026-05-24T12:00:00Z
**Depth:** standard
**Files Reviewed:** 17
**Status:** issues_found

## Summary

The foundation layer wires SwiftData, CloudKit/SIWA, sync-status observation, and service protocol stubs. The architectural decisions are sound — `@Observable` `@MainActor` managers, CloudKit-compatible schema defaults, in-memory test containers — but the implementation ships four blockers and five warnings that must be resolved before this layer is safe to build on.

The most dangerous defects are: (1) tests share a global `UserDefaults.standard` key without isolation, causing non-deterministic test results in parallel execution; (2) `SyncStatusManager.start()` spawns an unowned background `Task` with no cancellation handle, creating a listener-leak and making re-entrant calls additive rather than idempotent; (3) the `ModelContainer` last-resort fallback constructs a container from a single model type rather than the full schema; and (4) the SIWA credential check ignores the `.transferred` state, silently leaving a transferred-app user authenticated against the wrong team identity.

---

## Narrative Findings (AI reviewer)

## Critical Issues

### CR-01: Tests share `UserDefaults.standard` — parallel test runs are non-deterministic

**File:** `TripTrackerTests/FoundationTests/SIWAFlowTests.swift:19-46`, `TripTrackerTests/FoundationTests/SyncStatusManagerTests.swift:20-26`

**Issue:** `SyncStatusManager.appleUserID` directly reads and writes `UserDefaults.standard` under the hard-coded key `"tt.auth.appleUserID"`. Both `SIWAFlowTests` and `SyncStatusManagerTests` create fresh `SyncStatusManager()` instances and assign to `appleUserID`, but all writes land in the same shared `UserDefaults.standard` store. The Swift Testing framework (`swift-testing`) runs tests in parallel by default. When `signOutClearsUserID` and `signedInStateReflectsStoredUserID` execute concurrently, the initial assertion `#expect(manager.appleUserID == nil)` in `signedInStateReflectsStoredUserID` can fail because another test just wrote `"test.user.id.123"` to the same key. If a test aborts mid-sequence (before its `nil` cleanup), the key remains set in `UserDefaults.standard`, polluting all subsequent tests in the same process, including future test runs via the host-app process that boots with this stored value.

**Fix:** Inject `UserDefaults` into `SyncStatusManager` so each test can use an isolated, ephemeral suite:

```swift
// SyncStatusManager.swift
final class SyncStatusManager {
    private static let userIDKey = "tt.auth.appleUserID"
    private let defaults: UserDefaults

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
    }

    var appleUserID: String? {
        get { defaults.string(forKey: Self.userIDKey) }
        set {
            if let id = newValue {
                defaults.set(id, forKey: Self.userIDKey)
            } else {
                defaults.removeObject(forKey: Self.userIDKey)
            }
        }
    }
}

// In tests:
let suite = UserDefaults(suiteName: UUID().uuidString)!
let manager = SyncStatusManager(defaults: suite)
// suite is discarded after the test; nothing persists
```

---

### CR-02: `SyncStatusManager.start()` leaks an untrackable background Task — re-entrant calls accumulate parallel observers

**File:** `TripTracker/Core/SyncStatusManager.swift:57-61`

**Issue:** `start()` spawns `Task { [weak self] in for await _ in NotificationCenter ... }` without storing or returning the task handle. Consequences:

1. **Re-entrant accumulation.** `.task {}` in SwiftUI re-runs when its identity changes. If `RootView` disappears and reappears (scene disconnect, split-view resize), `.task` is cancelled and restarted, calling `start()` again. The previous notification loop is still running (it holds no `Task` reference to cancel). After two appearances, two concurrent loops fire `checkAccountStatus()` on every `CKAccountChanged` notification.
2. **Test contamination.** `SyncStatusManagerTests.startDoesNotCrash` calls `start()` and the spawned notification-loop `Task` continues running after the test function returns — mutating manager state during other tests.
3. **No shutdown path.** The app has no way to stop the observer; `SyncStatusManager` provides no `stop()` or `deinit`-time cancellation.

**Fix:** Store the task; guard against double-start:

```swift
private var observationTask: Task<Void, Never>?

func start() async {
    guard observationTask == nil else { return }   // idempotent
    await checkAccountStatus()
    observationTask = Task { [weak self] in
        for await _ in NotificationCenter.default.notifications(named: .CKAccountChanged) {
            await self?.checkAccountStatus()
        }
    }
}

func stop() {
    observationTask?.cancel()
    observationTask = nil
}
```

Also remove the `throws` from the current signature — `start()` declares `throws` but contains no `throw` site. The callers use `try?`, which masks this, but the signature is misleading and the compiler cannot verify the contract.

---

### CR-03: SIWA credential check ignores `.transferred` state — authentication bypass after app transfer

**File:** `TripTracker/App/TripTrackerApp.swift:78-85`

**Issue:** `ASAuthorizationAppleIDProvider.credentialState(forUserID:)` returns `.transferred` when the app has moved to a new developer team. The current `switch` handles `.authorized`, `.revoked`, `.notFound`, and then falls to `default: break` with the comment "leave stored ID unchanged". `.transferred` falls into this `default` branch, so a user whose app was team-transferred appears fully authenticated despite the credential now belonging to a different team identity. This is a silent authentication bypass: features gated on `appleUserID != nil` (Settings "Sign Out" button, CloudKit sync state) behave as if the user is signed in when they are not.

**Fix:** Treat `.transferred` the same as `.revoked`:

```swift
case .revoked, .notFound:
    syncStatusManager.appleUserID = nil
// Add:
case .transferred:
    syncStatusManager.appleUserID = nil
```

Or collapse all three:

```swift
case .revoked, .notFound, .transferred:
    syncStatusManager.appleUserID = nil
```

---

### CR-04: `TripTrackerApp` last-resort `ModelContainer` fallback uses a single model type — silently breaks when more models are added to `SchemaV1`

**File:** `TripTracker/App/TripTrackerApp.swift:49`

**Issue:** The final fallback is:

```swift
return try! ModelContainer(for: SchemaV1.SavedPlace.self)
```

This constructs a container inferred from `SavedPlace.self` alone, not from `Schema(SchemaV1.models)`. Currently `SchemaV1.models` only contains `SavedPlace.self`, so the two are equivalent. However, as soon as Phase 2 adds `TripPlan`, `ItineraryItem`, or `CompletionRecord` to `SchemaV1.models`, this fallback silently creates a container that is unaware of those models. Any insertion or fetch of those types against this container crashes at runtime with a model-not-found assertion. This failure only triggers in degraded states (all three of CloudKit, local persistent store, and in-memory store init failed), making it invisible in normal testing.

Additionally, Strategy 3 (the in-memory fallback immediately above this line) already covers the "always boots" guarantee using `memConfig` and the full schema. The final `try!` line is unreachable in practice but would be harmful if reached.

**Fix:** Remove the `try!` line entirely. Replace with `fatalError` to make the "truly impossible" path explicit:

```swift
// Strategy 3: In-memory fallback — always boots, data not persisted.
if let c = try? ModelContainer(for: schema, configurations: [memConfig]) { return c }
fatalError("TripTracker: ModelContainer init failed in all fallback strategies")
```

---

## Warnings

### WR-01: `checkAccountStatus()` has a 2-second sleep race — a concurrent call can nullify an error status

**File:** `TripTracker/Core/SyncStatusManager.swift:66-86`

**Issue:** The `.available` branch sets `status = .synced`, suspends on `Task.sleep(for: .seconds(2))`, then sets `status = nil`. Because `start()` spawns a separate `Task` for the notification loop, when `CKAccountChanged` fires during that 2-second window, a second call to `checkAccountStatus()` begins on `@MainActor`. If the second call determines the account is now `noAccount`, it sets `status = .notSignedIn`. Then the first call's `Task.sleep` completes and sets `status = nil`, erasing the `.notSignedIn` banner. The user sees the iCloud-unavailable banner appear for a fraction of a second then vanish.

**Fix:** Use a cancellable sub-task for the timed dismiss so a new account check can interrupt it:

```swift
private var dismissTask: Task<Void, Never>?

private func checkAccountStatus() async {
    dismissTask?.cancel()
    dismissTask = nil
    do {
        let accountStatus = try await CKContainer.default().accountStatus()
        switch accountStatus {
        case .available:
            status = .synced
            dismissTask = Task { [weak self] in
                try? await Task.sleep(for: .seconds(2))
                guard !Task.isCancelled else { return }
                self?.status = nil
            }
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
```

---

### WR-02: `SyncStatusBanner` previews always show `EmptyView` — broken as development tools

**File:** `TripTracker/App/SyncStatusBanner.swift:104-125`

**Issue:** Both `#Preview` blocks construct `SyncStatusManager()` without setting `status`. `SyncStatusManager.status` initialises to `nil`. `SyncStatusBanner.body` switches on `syncStatusManager.status` and renders `EmptyView` for the `nil` case. `RootView` also gates the entire banner on `syncStatusManager.status != nil`. The result: both previews — titled "Not Signed In" and "iCloud Unavailable" — display nothing. They are non-functional as visual development/design tools.

**Fix:** Expose an initialiser parameter or a `#if DEBUG` setter to inject the initial status:

```swift
// Option A: debug initialiser
extension SyncStatusManager {
    #if DEBUG
    convenience init(previewStatus: SyncStatus?) {
        self.init()
        self.status = previewStatus
    }
    #endif
}

// In previews:
let manager = SyncStatusManager(previewStatus: .notSignedIn)
```

Note: this also requires removing or relaxing the `private(set)` on `status` for preview purposes, or using `unsafeMutablePointer`/`Mirror` hacks — the cleaner solution is a debug init.

---

### WR-03: `PlaceLookupResult` has undocumented optional lat/lon — callers cannot distinguish "not yet geocoded" from "geocoding failed"

**File:** `TripTracker/Services/PlaceLookupService.swift:14-21`

**Issue:** `latitude: Double?` and `longitude: Double?` are both optional. The `search(query:)` protocol says it returns "zero or more matching results, ranked by relevance" but does not define what a result with `nil` coordinates means. Phase 2 capture flow will insert `SavedPlace` records from these results. If an implementation returns a `PlaceLookupResult` with `nil` coordinates (a name matched but geocoding deferred), a `SavedPlace` is inserted with `nil` lat/lon — the pin does not appear on the map and sorting by proximity fails silently. There is no mechanism for callers to distinguish this from a fully-resolved result.

**Fix:** Document the nil contract explicitly in the protocol doc-comment, and add a computed helper:

```swift
struct PlaceLookupResult: Sendable {
    let name: String
    /// WGS-84 latitude. nil means geocoding is deferred or failed — do not insert as a map pin.
    let latitude: Double?
    /// WGS-84 longitude. nil when latitude is nil.
    let longitude: Double?
    /// True only when both coordinates are available.
    var isGeocoded: Bool { latitude != nil && longitude != nil }
}
```

Enforce at the call site: only insert `SavedPlace` when `isGeocoded == true`, or handle the deferred-geocoding case explicitly.

---

### WR-04: `SchemaV1Tests.savedPlaceRoundTrip` does not test enum persistence or fallback on unknown raw values

**File:** `TripTrackerTests/FoundationTests/SchemaV1Tests.swift:22-32`

**Issue:** The round-trip test verifies only `name` and `type` survive a SwiftData save/fetch cycle. The schema stores all four enums (`type`, `sourceKind`, `priority`, `status`) as raw strings. None of the other fields are verified. More critically, no test exercises the `?? .other` / `?? .saved` fallbacks in the computed properties — the code that protects against future schema additions returning unrecognised raw strings. Without a test, the fallback logic could be accidentally broken (e.g., changed to a force-unwrap) without any CI signal.

**Fix:** Add targeted assertions and a regression test for unknown raw values:

```swift
@Test func allEnumFieldsRoundTrip() async throws {
    let container = try makeContainer()
    let context = ModelContext(container)
    let place = SavedPlace(
        name: "Test",
        type: .restaurant,
        sourceKind: .tiktok,
        priority: .mustDo,
        status: .visited
    )
    context.insert(place)
    try context.save()
    let fetched = try context.fetch(FetchDescriptor<SavedPlace>()).first!
    #expect(fetched.type == .restaurant)
    #expect(fetched.sourceKind == .tiktok)
    #expect(fetched.priority == .mustDo)
    #expect(fetched.status == .visited)
}

@Test func unknownEnumRawValueFallsBackToDefault() async throws {
    let container = try makeContainer()
    let context = ModelContext(container)
    let place = SavedPlace(name: "Future")
    context.insert(place)
    try context.save()
    let fetched = try context.fetch(FetchDescriptor<SavedPlace>()).first!
    fetched.typeRaw = "museum"   // hypothetical future case
    try context.save()
    let refetched = try context.fetch(FetchDescriptor<SavedPlace>()).first!
    #expect(refetched.type == .other)   // fallback must apply
}
```

---

### WR-05: `SyncStatusManager.start()` declares `throws` but contains no throw site — misleading signature

**File:** `TripTracker/Core/SyncStatusManager.swift:51`

**Issue:** `func start() async throws` is declared as throwing but nothing inside the function body throws. `checkAccountStatus()` catches its own errors internally. The spawned `Task { }` block doesn't propagate throws. The callers use `try?` (RootView) and `try?` (SyncStatusManagerTests), which silently discards any errors. The `throws` qualifier is dead — it provides no error information to callers and creates the false impression that callers should handle error paths.

**Fix:** Remove `throws` from the signature:

```swift
func start() async {
```

Callers using `try? await manager.start()` will need the `try?` removed; `try? await` on a non-throwing async function is an error in Swift 6 strict concurrency (`SWIFT_STRICT_CONCURRENCY = complete`).

---

## Info

### IN-01: `.cornerRadius()` is deprecated in iOS 18+ — two uses in `SyncStatusBanner`

**File:** `TripTracker/App/SyncStatusBanner.swift:57`, `TripTracker/App/SyncStatusBanner.swift:95`

**Issue:** `.cornerRadius(_:)` was deprecated in iOS 18 in favour of `.clipShape(.rect(cornerRadius:))`. With an iOS 26 deployment target, both usages generate deprecation warnings and will eventually be removed from the SDK.

**Fix:**
```swift
// Line 57:
.clipShape(.rect(cornerRadius: theme.radii.sm))

// Line 95 (in bannerStyle):
.clipShape(.rect(cornerRadius: theme.radii.md))
```

---

### IN-02: `SettingsView` hardcodes version string `"1.0"` — will go stale silently

**File:** `TripTracker/Features/Settings/SettingsView.swift:82`

**Issue:** `LabeledContent("Version", value: "1.0")` is a magic string that will not track `MARKETING_VERSION` in the project settings. Every release requires a manual code edit separate from the version bump, and the value will drift when that edit is forgotten.

**Fix:**
```swift
let version = (Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String) ?? "—"
LabeledContent("Version", value: version)
```

---

### IN-03: `SchemaV1` property-level date defaults use `Date.distantPast` — produces misleading audit timestamps

**File:** `TripTracker/Models/SchemaV1.swift:49-50`

**Issue:** Property-level defaults are required by CloudKit's SwiftData integration. The chosen default is `Date.distantPast`. If CloudKit instantiates a `SavedPlace` without going through the designated initialiser (e.g., reconstructing a record from the server after a schema migration), `createdAt` and `updatedAt` will be set to January 1, year 1 CE rather than the actual record date. `Date()` or `Date.now` are equally valid as property-level defaults and produce a timestamp that at least approximates when the record was created on-device, rather than a sentinel that breaks any date-based sorting or display logic.

**Fix:**
```swift
var createdAt: Date = Date()
var updatedAt: Date = Date()
```

Verify this is accepted by `ModelContainer(cloudKitDatabase: .automatic)` at init time (it should be, as `Date()` is a valid default expression for `Date`).

---

### IN-04: `PlaceLookupResult` and `ImportedPlaceCandidate` lack `Equatable` — test assertions against them will not compile

**File:** `TripTracker/Services/PlaceLookupService.swift:14`, `TripTracker/Services/ImportService.swift:13`

**Issue:** Both result value types are `Sendable` but not `Equatable`. Phase 2 and Phase 4 will write unit tests against real `ImportService` and `PlaceLookupService` implementations. Any `#expect(result == expected)` assertion requires `Equatable`. All stored properties are already `Equatable` or `Optional<Equatable>`, so adding the conformance is trivial and free.

**Fix:**
```swift
struct PlaceLookupResult: Sendable, Equatable { ... }
struct ImportedPlaceCandidate: Sendable, Equatable { ... }
```

---

_Reviewed: 2026-05-24T12:00:00Z_
_Reviewer: Claude (gsd-code-reviewer)_
_Depth: standard_
