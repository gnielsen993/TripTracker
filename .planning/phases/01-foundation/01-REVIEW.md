---
phase: 01-foundation
reviewed: 2026-05-24T00:00:00Z
depth: standard
files_reviewed: 16
files_reviewed_list:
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
  - TripTrackerTests/FoundationTests/SIWAFlowTests.swift
  - TripTrackerTests/FoundationTests/SchemaV1Tests.swift
  - TripTrackerTests/FoundationTests/SyncStatusManagerTests.swift
  - TripTrackerTests/Mocks/MockImportService.swift
  - TripTrackerTests/Mocks/MockPlaceLookupService.swift
  - TripTrackerTests/Mocks/MockPlannerEngine.swift
findings:
  critical: 3
  warning: 5
  info: 4
  total: 12
status: issues_found
---

# Phase 01: Code Review Report

**Reviewed:** 2026-05-24
**Depth:** standard
**Files Reviewed:** 16
**Status:** issues_found

## Summary

The foundation layer establishes the SwiftData schema, CloudKit/SIWA wiring, sync status observation, and service protocol stubs. The overall structure is sound and follows the project's stated MVVM + CloudKit-first approach. However, three blockers require fixing before this foundation can be built upon safely: a UserDefaults key collision between test instances, a missing `@unknown default` gap in the SIWA credential check, and the `SyncStatusManager.start()` task leak that prevents proper lifecycle management. Five additional warnings cover correctness and robustness concerns.

## Critical Issues

### CR-01: Test suite writes real UserDefaults — tests are not isolated

**File:** `TripTrackerTests/FoundationTests/SIWAFlowTests.swift:19-46`, `TripTrackerTests/FoundationTests/SyncStatusManagerTests.swift:20-26`

**Issue:** `SyncStatusManager.appleUserID` reads and writes `UserDefaults.standard` under the key `"tt.auth.appleUserID"`. Every test that sets `manager.appleUserID = "test.user.id.123"` writes to the real `UserDefaults.standard` of the test host process. Tests share this key — a value written in one test bleeds into the next if assertions fail mid-way. Additionally, `signedInStateReflectsStoredUserID` assumes the initial state is `nil`, but if a previous test crashed before clearing, the key holds a stale value. The tests never perform setup/teardown cleanup. This is a data contamination bug that can produce intermittent false passes or false failures depending on test execution order.

**Fix:** Inject a `UserDefaults` instance into `SyncStatusManager` so tests can use an isolated suite:

```swift
// SyncStatusManager.swift
@Observable
@MainActor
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
    // ... rest unchanged
}

// In tests:
let suite = UserDefaults(suiteName: UUID().uuidString)!
let manager = SyncStatusManager(defaults: suite)
// suite is ephemeral; discarded after the test
```

---

### CR-02: `SyncStatusManager.start()` spawns an unowned, untrackable Task — lifecycle leak

**File:** `TripTracker/Core/SyncStatusManager.swift:57-61`

**Issue:** `start()` creates a detached `Task { [weak self] in ... }` that loops forever on `NotificationCenter.default.notifications(named: .CKAccountChanged)`. This task is never stored and cannot be cancelled. Consequences:

1. Calling `start()` a second time (e.g., if `RootView` re-appears after a scene disconnect) spawns a second parallel observer. Both fire on every `CKAccountChanged` — producing duplicate `checkAccountStatus()` calls and a race on `self.status`.
2. In the test `startDoesNotCrash`, `start()` is called and the spawned task continues running after the test completes, observing notifications and mutating state during other tests.
3. There is no way for the owning `RootView` or the app to cancel the stream on teardown.

**Fix:** Store the task and provide a `stop()` method; guard against double-start:

```swift
private var observationTask: Task<Void, Never>?

func start() async throws {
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

---

### CR-03: SIWA credential check silently ignores `.transferred` state — user stays signed in after app transfer

**File:** `TripTracker/App/TripTrackerApp.swift:78-85`

**Issue:** `ASAuthorizationAppleIDProvider.credentialState(forUserID:)` can return `.transferred` when the app has been transferred to a new developer team. The current `switch` handles `.authorized`, `.revoked`, `.notFound`, and a `default` that explicitly does nothing ("leave stored ID unchanged"). `.transferred` falls into the `default` branch, so a transferred-app user appears fully signed in even though the credential is no longer valid for the new bundle. This is an edge case but it is a silent authentication bypass — the app behaves as authenticated when it should re-prompt.

**Fix:** Handle `.transferred` explicitly alongside `.revoked` / `.notFound`:

```swift
case .revoked, .notFound, .transferred:
    syncStatusManager.appleUserID = nil
```

---

## Warnings

### WR-01: `checkAccountStatus()` has a race window — status can be observed mid-transition as `.synced` when account is actually unavailable

**File:** `TripTracker/Core/SyncStatusManager.swift:66-86`

**Issue:** The `.available` branch sets `status = .synced`, then awaits `Task.sleep(for: .seconds(2))`, then sets `status = nil`. If a second `CKAccountChanged` notification fires during those 2 seconds (e.g., the device loses iCloud mid-display), a second concurrent call to `checkAccountStatus()` begins while the first is suspended in `Task.sleep`. The two coroutines interleave writes to `self.status` on `@MainActor`, but the final `status = nil` from the first call can overwrite the `.notSignedIn` set by the second. This produces a UI state where the account-unavailable banner never appears.

**Fix:** Cancel any in-flight sleep when a new account check begins. Use a dedicated sub-task for the timed dismiss:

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
            dismissTask = Task {
                try? await Task.sleep(for: .seconds(2))
                if !Task.isCancelled { status = nil }
            }
        // ... other cases unchanged
        }
    } catch {
        status = nil
    }
}
```

---

### WR-02: `SyncStatusBanner` previews do not set `status` — previews always show `EmptyView`

**File:** `TripTracker/App/SyncStatusBanner.swift:104-125`

**Issue:** Both `#Preview` blocks construct a `SyncStatusManager()` but never set `manager.status`. `SyncStatusManager.status` starts as `nil`. `RootView` gates the banner on `syncStatusManager.status != nil` and `SyncStatusBanner.body` also switches on `status`, rendering `EmptyView` when `nil`. The previews therefore display nothing — they are broken as visual tests and provide no preview value. The titles "Not Signed In" and "iCloud Unavailable" imply they should show those states.

**Fix:** Set status before returning from each preview:

```swift
#Preview("Not Signed In") {
    let manager = SyncStatusManager()
    manager.status = .notSignedIn   // requires removing private(set)
    // ... or expose an init that accepts initial status
    return VStack { SyncStatusBanner().environment(manager) ... }
}
```

Because `status` is `private(set)`, either expose a `#if DEBUG` init parameter or add a `func setStatusForPreview(_ s: SyncStatus?)` debug helper.

---

### WR-03: `TripTrackerApp` final CloudKit container fallback uses `force_try` with a single model type — silently drops all other models

**File:** `TripTracker/App/TripTrackerApp.swift:49`

**Issue:** The final fallback is:
```swift
return try! ModelContainer(for: SchemaV1.SavedPlace.self)
```
This creates a container inferred from a single model class rather than from `Schema(SchemaV1.models)`. When Phase 2 or later adds more `@Model` types to `SchemaV1.models`, this fallback will silently create a container that only knows about `SavedPlace`. Any write to another model type will crash at runtime with a "model not registered" assertion — and because this is the fallback path, it only happens in degraded states (e.g., iCloud unavailable simulator), making it very hard to catch in testing.

**Fix:** Use the schema object consistently in all fallback paths:

```swift
// Final safety net — always uses full schema
if let c = try? ModelContainer(for: schema, configurations: [memConfig]) { return c }
fatalError("TripTracker: ModelContainer init failed in all fallback strategies")
```

Remove the `try! ModelContainer(for: SchemaV1.SavedPlace.self)` line entirely.

---

### WR-04: `PlaceLookupResult` has optional lat/lon with no documented contract for "unresolved" results

**File:** `TripTracker/Services/PlaceLookupService.swift:14-21`

**Issue:** `PlaceLookupResult.latitude` and `longitude` are both `Optional<Double>`. The protocol's `search(query:)` returns `[PlaceLookupResult]` — callers have no way to know whether a result with `nil` coordinates is valid (a named place not yet geocoded) or an error state. Phase 2's capture flow will build on this protocol; if implementations return partially-resolved results and callers assume non-nil coordinates, `SavedPlace` records will be inserted with `nil` lat/lon, silently producing unpinnable places on the map.

**Fix:** Either document the nil contract explicitly in the protocol (and add a test for nil-coordinate handling in the capture flow), or model the distinction with a typed result:

```swift
enum PlaceLookupResult: Sendable {
    case resolved(name: String, latitude: Double, longitude: Double)
    case nameOnly(name: String)   // geocoding deferred
}
```

---

### WR-05: `SchemaV1Tests.savedPlaceRoundTrip` does not test raw-value enum persistence

**File:** `TripTrackerTests/FoundationTests/SchemaV1Tests.swift:22-32`

**Issue:** The round-trip test verifies `name` and `type` survive a SwiftData save/fetch cycle. However, the schema stores enums as raw `String` values (e.g., `typeRaw`, `statusRaw`, `priorityRaw`). The test does not verify that `status`, `priority`, `sourceKind`, or `visitedAt` survive the round-trip. More importantly, it does not test that an unknown raw string value (e.g., from a future schema version or a CloudKit record written by a newer app) falls back to the `?? .other` / `?? .saved` defaults rather than crashing. This gap means the fallback logic in the computed properties is untested.

**Fix:** Add round-trip assertions for all persisted enum fields, plus a regression test for unknown raw values:

```swift
@Test func enumFallbackOnUnknownRawValue() async throws {
    let container = try makeContainer()
    let context = ModelContext(container)
    let place = SavedPlace(name: "Test")
    context.insert(place)
    try context.save()
    // Directly corrupt the raw value to simulate a future unknown case
    let fetched = try context.fetch(FetchDescriptor<SavedPlace>()).first!
    fetched.typeRaw = "museum"   // not a current PlaceType case
    try context.save()
    let refetched = try context.fetch(FetchDescriptor<SavedPlace>()).first!
    #expect(refetched.type == .other)   // fallback must apply
}
```

---

## Info

### IN-01: `SyncStatusBanner` applies `.cornerRadius` (deprecated modifier) instead of `.clipShape`

**File:** `TripTracker/App/SyncStatusBanner.swift:57`, `TripTracker/App/SyncStatusBanner.swift:95`

**Issue:** `.cornerRadius(_:)` is deprecated in iOS 18+ in favor of `.clipShape(.rect(cornerRadius:))`. Two call sites: the `SignInWithAppleButton` frame and the `bannerStyle` modifier. Not a crash, but will generate deprecation warnings once the deployment target is solidified.

**Fix:**
```swift
.clipShape(.rect(cornerRadius: theme.radii.sm))  // replaces .cornerRadius(theme.radii.sm)
.clipShape(.rect(cornerRadius: theme.radii.md))  // replaces .cornerRadius(theme.radii.md) in bannerStyle
```

---

### IN-02: `SettingsView` hardcodes version string `"1.0"`

**File:** `TripTracker/Features/Settings/SettingsView.swift:82`

**Issue:** `LabeledContent("Version", value: "1.0")` is a magic string. It will not reflect the actual bundle version as the project progresses, and requires a manual code change for every release.

**Fix:**
```swift
let version = Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "—"
LabeledContent("Version", value: version)
```

---

### IN-03: `SchemaV1` property defaults use `Date.distantPast` instead of `Date.now` — creates misleading audit trail

**File:** `TripTracker/Models/SchemaV1.swift:49-50`

**Issue:** The property-level defaults for `createdAt` and `updatedAt` are `Date.distantPast`. These defaults exist to satisfy CloudKit's requirement that non-optional attributes have a property-level default. However, if any code path constructs a `SavedPlace` and inserts it without going through the designated initializer (e.g., CloudKit reconstruction), the record will have `createdAt = Date.distantPast` instead of a valid timestamp. The schema comment explains the CloudKit requirement but does not explain why `distantPast` is chosen over `Date()`. If `Date()` works as a property-level default, it is a safer choice.

**Fix:** Verify `Date()` (which evaluates at model instantiation time) is acceptable as a CloudKit-compatible default, and if so, replace:
```swift
var createdAt: Date = Date()
var updatedAt: Date = Date()
```

---

### IN-04: `PlaceLookupResult` and `ImportedPlaceCandidate` lack `Equatable` conformance — will complicate testing

**File:** `TripTracker/Services/PlaceLookupService.swift:14`, `TripTracker/Services/ImportService.swift:13`

**Issue:** Both result structs are `Sendable` but not `Equatable`. Test assertions that compare returned results (e.g., `#expect(result == expected)`) will not compile when Phase 2 and Phase 4 write unit tests for the real service implementations. Adding `Equatable` now is trivial (all stored properties are `Equatable` or `Optional<Equatable>`).

**Fix:**
```swift
struct PlaceLookupResult: Sendable, Equatable { ... }
struct ImportedPlaceCandidate: Sendable, Equatable { ... }
```

---

_Reviewed: 2026-05-24_
_Reviewer: Claude (gsd-code-reviewer)_
_Depth: standard_
