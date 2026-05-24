# Phase 1: Foundation - Pattern Map

**Mapped:** 2026-05-23
**Files analyzed:** 16
**Analogs found:** 14 / 16

---

## File Classification

| New/Modified File | Role | Data Flow | Closest Analog | Match Quality |
|---|---|---|---|---|
| `TripTracker/Models/SchemaV1.swift` | model | CRUD | `TripTracker/Models/SavedPlace.swift` + `PlaceEnums.swift` | role-match (wraps existing model) |
| `TripTracker/Models/SavedPlace.swift` | model | CRUD | self (modify) | exact |
| `TripTracker/App/TripTrackerApp.swift` | config/app-entry | request-response | self (modify) | exact |
| `TripTracker/Core/SyncStatusManager.swift` | provider/store | event-driven | `TripTracker/Theme/ThemeManager.swift` | exact |
| `TripTracker/Core/SyncStatus.swift` | utility/enum | — | `TripTracker/Theme/ThemeMode.swift` | exact |
| `TripTracker/App/RootView.swift` | component | request-response | self (modify) | exact |
| `TripTracker/Features/Settings/SettingsView.swift` | component | request-response | self (modify) | exact |
| `TripTracker/Services/PlaceLookupService.swift` | service (protocol) | request-response | `TripTracker/Models/PlaceEnums.swift` (Sendable enums) | partial (no existing service protocols) |
| `TripTracker/Services/ImportService.swift` | service (protocol) | transform | none (no existing service protocols) | no analog |
| `TripTracker/Services/PlannerEngine.swift` | service (protocol) | transform | none (no existing service protocols) | no analog |
| `TripTrackerTests/Mocks/MockPlaceLookupService.swift` | test/mock | request-response | `TripTrackerTests/TripTrackerTests.swift` | partial (test file structure) |
| `TripTrackerTests/Mocks/MockImportService.swift` | test/mock | transform | `TripTrackerTests/TripTrackerTests.swift` | partial (test file structure) |
| `TripTrackerTests/Mocks/MockPlannerEngine.swift` | test/mock | transform | `TripTrackerTests/TripTrackerTests.swift` | partial (test file structure) |
| `TripTrackerTests/FoundationTests/SchemaV1Tests.swift` | test | CRUD | `TripTrackerTests/TripTrackerTests.swift` | role-match (test file structure) |
| `TripTrackerTests/FoundationTests/SyncStatusManagerTests.swift` | test | event-driven | `TripTrackerTests/TripTrackerTests.swift` | role-match (test file structure) |
| `TripTrackerTests/FoundationTests/SIWAFlowTests.swift` | test | request-response | `TripTrackerTests/TripTrackerTests.swift` | role-match (test file structure) |

---

## Pattern Assignments

### `TripTracker/Models/SchemaV1.swift` (model, CRUD)

**Analog:** `TripTracker/Models/SavedPlace.swift` — the class body moves verbatim into this file as a nested type. `TripTracker/Models/PlaceEnums.swift` shows the raw-string CloudKit-safe enum pattern that computed properties depend on.

**File header / imports pattern** (`SavedPlace.swift` lines 1–11):
```swift
//
//  SchemaV1.swift
//  TripTracker
//
//  v1 VersionedSchema. Wraps SavedPlace as a nested @Model.
//  typealias at file bottom keeps all app code using plain SavedPlace.
//

import Foundation
import SwiftData
```

**VersionedSchema enum shell** (from RESEARCH.md Pattern 1):
```swift
enum SchemaV1: VersionedSchema {
    static var versionIdentifier = Schema.Version(1, 0, 0)

    static var models: [any PersistentModel.Type] {
        [SchemaV1.SavedPlace.self]
    }
}
```

**Nested @Model class — core pattern** (`SavedPlace.swift` lines 12–89, modified):
```swift
extension SchemaV1 {
    @Model
    final class SavedPlace {
        // CRITICAL: @Attribute(.unique) REMOVED — incompatible with CloudKit
        // (ModelContainer refuses to load with .automatic CloudKit database if present)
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

        init(
            id: UUID = UUID(),
            name: String,
            type: PlaceType = .other,
            // ... same parameter list as existing SavedPlace init
        ) { /* same body */ }

        // Computed property pattern from SavedPlace.swift lines 70–88:
        var type: PlaceType {
            get { PlaceType(rawValue: typeRaw) ?? .other }
            set { typeRaw = newValue.rawValue }
        }
        // ... same pattern for sourceKind, priority, status
    }
}

// Top-level alias — all app code continues to use SavedPlace unqualified
typealias SavedPlace = SchemaV1.SavedPlace
```

**Enum pattern for raw-string fields** (`PlaceEnums.swift` lines 11–12 — the Sendable + rawValue pattern all computed props depend on):
```swift
enum PlaceType: String, CaseIterable, Codable, Sendable {
    case hike
    case restaurant
    // ...
}
```

---

### `TripTracker/Models/SavedPlace.swift` (model, CRUD — modify)

**Analog:** self

**Change:** Delete this file entirely after moving the class body into `SchemaV1.swift`. Avoids the "invalid redeclaration of 'SavedPlace'" compiler error (RESEARCH.md Pitfall 4). Option (a) from the research — cleaner than keeping both.

---

### `TripTracker/App/TripTrackerApp.swift` (config/app-entry — modify)

**Analog:** self (existing file at lines 1–22 is the base)

**Current pattern to replace** (`TripTrackerApp.swift` lines 1–22):
```swift
import SwiftUI
import SwiftData

@main
struct TripTrackerApp: App {
    @State private var themeManager = ThemeManager()

    var body: some Scene {
        WindowGroup {
            RootView()
                .environment(themeManager)
                .preferredColorScheme(themeManager.mode.preferredColorScheme)
        }
        .modelContainer(for: SavedPlace.self)   // <-- this line is replaced
    }
}
```

**New pattern — add SyncStatusManager @State and replace container** (from RESEARCH.md Pattern 2):
```swift
import SwiftUI
import SwiftData

@main
struct TripTrackerApp: App {
    @State private var themeManager = ThemeManager()
    @State private var syncStatusManager = SyncStatusManager()  // new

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
                .environment(syncStatusManager)    // new
                .preferredColorScheme(themeManager.mode.preferredColorScheme)
        }
        .modelContainer(container)               // explicit container
    }
}
```

**Key constraints from `ThemeManager.swift` @State injection pattern** (lines 11–17):
- `@State private var themeManager = ThemeManager()` — no argument, init inside App struct body
- Injected via `.environment(themeManager)` — not `environmentObject`, not a binding
- `SyncStatusManager` follows the exact same pattern, adding `.environment(syncStatusManager)`

---

### `TripTracker/Core/SyncStatusManager.swift` (provider/store, event-driven)

**Analog:** `TripTracker/Theme/ThemeManager.swift` — exact structural match: `@Observable @MainActor final class`, `@AppStorage`-backed state, injected via `.environment()` at app root.

**Full analog** (`ThemeManager.swift` lines 1–47):
```swift
import SwiftUI
import Observation

@Observable
@MainActor
final class ThemeManager {
    private static let presetKey = "tt.theme.preset"
    private static let modeKey   = "tt.theme.mode"

    var preset: ThemePreset {
        didSet { UserDefaults.standard.set(preset.rawValue, forKey: Self.presetKey) }
    }
    var mode: ThemeMode {
        didSet { UserDefaults.standard.set(mode.rawValue, forKey: Self.modeKey) }
    }

    init() {
        let storedPreset = UserDefaults.standard.string(forKey: Self.presetKey)
            .flatMap(ThemePreset.init(rawValue:))
        let storedMode = UserDefaults.standard.string(forKey: Self.modeKey)
            .flatMap(ThemeMode.init(rawValue:))
        self.preset = storedPreset ?? .forest
        self.mode   = storedMode   ?? .system
    }
    // ...
}
```

**New file pattern — copy ThemeManager structure, replace domain logic**:
```swift
import Observation
import CloudKit
import SwiftUI

@Observable
@MainActor
final class SyncStatusManager {
    private static let userIDKey = "tt.auth.appleUserID"  // mirrors tt.theme.* key prefix

    private(set) var status: SyncStatus? = nil  // nil = no banner

    // AppStorage pattern for Apple User ID (mirrors ThemeManager lines 19–25):
    var appleUserID: String? {
        get { UserDefaults.standard.string(forKey: Self.userIDKey) }
        set {
            if let id = newValue {
                UserDefaults.standard.set(id, forKey: Self.userIDKey)
            } else {
                UserDefaults.standard.removeObject(forKey: Self.userIDKey)
            }
        }
    }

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
        Task { @MainActor in await checkAccountStatus() }
    }

    private func checkAccountStatus() async {
        do {
            let accountStatus = try await CKContainer.default().accountStatus()
            switch accountStatus {
            case .available:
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

---

### `TripTracker/Core/SyncStatus.swift` (utility/enum)

**Analog:** `TripTracker/Theme/ThemeMode.swift` — exact structural match: raw-string enum with `Sendable`, `CaseIterable`, `Codable` conformances and a `displayName` computed property.

**Full analog** (`ThemeMode.swift` lines 1–28):
```swift
import SwiftUI

enum ThemeMode: String, CaseIterable, Codable, Sendable {
    case system
    case light
    case dark

    var displayName: String {
        switch self {
        case .system: "System"
        case .light:  "Light"
        case .dark:   "Dark"
        }
    }

    var preferredColorScheme: ColorScheme? { ... }
}
```

**New file pattern — mirror ThemeMode enum structure**:
```swift
import Foundation

// SyncStatus does NOT need rawValue or CaseIterable — it is not persisted
// It mirrors ThemeMode's @Observable property pattern, not its storage role
enum SyncStatus {
    case notSignedIn        // iCloud account absent; show "Sign In" banner (persistent)
    case iCloudUnavailable  // restricted or temporarily unavailable; info banner only
    case synced             // just came back online; auto-dismisses after ~2 s

    var displayName: String {
        switch self {
        case .notSignedIn:       "Not signed in to iCloud"
        case .iCloudUnavailable: "iCloud unavailable"
        case .synced:            "Synced"
        }
    }
}
```

**Note:** Unlike `ThemeMode`, `SyncStatus` is not persisted to `UserDefaults` and does not need `rawValue`. Omit `String` raw type, `Codable`, and `CaseIterable` unless a later phase requires them.

---

### `TripTracker/App/RootView.swift` (component, request-response — modify)

**Analog:** self (existing file at lines 1–38 is the base)

**Current pattern** (`RootView.swift` lines 1–38):
```swift
import SwiftUI

struct RootView: View {
    @Environment(ThemeManager.self) private var themeManager
    @Environment(\.colorScheme) private var systemScheme

    var body: some View {
        let theme = themeManager.theme(for: systemScheme)
        TabView {
            HomeView()
                .tabItem { Label("Home", systemImage: "house") }
            // ... four more tabs
        }
        .tint(theme.colors.accent)
        .environment(\.theme, theme)
    }
}
```

**Modification — add SyncStatusManager environment read and banner overlay**:
```swift
struct RootView: View {
    @Environment(ThemeManager.self) private var themeManager
    @Environment(SyncStatusManager.self) private var syncStatusManager  // new
    @Environment(\.colorScheme) private var systemScheme

    var body: some View {
        let theme = themeManager.theme(for: systemScheme)
        TabView {
            // ... tabs unchanged
        }
        .tint(theme.colors.accent)
        .environment(\.theme, theme)
        .overlay(alignment: .top) {                      // new
            if syncStatusManager.status != nil {
                SyncStatusBanner()                       // new view
            }
        }
    }
}
```

**Preview pattern to extend** (`RootView.swift` lines 35–38):
```swift
#Preview {
    RootView()
        .environment(ThemeManager())
        .environment(SyncStatusManager())   // add to preview
}
```

---

### `TripTracker/Features/Settings/SettingsView.swift` (component, request-response — modify)

**Analog:** self (existing file at lines 1–51 is the base)

**Section pattern to follow** (`SettingsView.swift` lines 29–33):
```swift
Section("Sync") {
    Text("Sign in with Apple + iCloud sync.")
        .foregroundStyle(theme.colors.textSecondary)
}
```

**Modification — replace placeholder Sync section with SIWA row**:
```swift
// Add environment read at top of struct:
@Environment(SyncStatusManager.self) private var syncStatusManager

// Replace the placeholder "Sync" section with:
Section("Account") {
    if let _ = syncStatusManager.appleUserID {
        // Signed in row
        LabeledContent("Signed in with Apple", value: "")
        Button(role: .destructive) {
            syncStatusManager.appleUserID = nil
        } label: {
            Text("Sign Out")
        }
    } else {
        SignInWithAppleButton(.signIn) { request in
            request.requestedScopes = []
        } onCompletion: { result in
            if case .success(let auth) = result,
               let credential = auth.credential as? ASAuthorizationAppleIDCredential {
                syncStatusManager.appleUserID = credential.user
            }
        }
        .frame(height: 44)
    }
}
```

**List row styling pattern to copy** (`SettingsView.swift` lines 16–22):
```swift
.listRowBackground(theme.colors.surface)
.listRowInsets(EdgeInsets(
    top: theme.spacing.l,
    leading: theme.spacing.l,
    bottom: theme.spacing.l,
    trailing: theme.spacing.l
))
```

---

### `TripTracker/Services/PlaceLookupService.swift` (service protocol, request-response)

**Analog:** `TripTracker/Models/PlaceEnums.swift` — the `Sendable` enum conformance pattern shows how the project marks types safe for Swift 6 actor boundaries. No existing service protocols exist; this is the first.

**Sendable pattern from PlaceEnums.swift** (lines 11–12):
```swift
enum PlaceType: String, CaseIterable, Codable, Sendable { ... }
```

**New file pattern** (from RESEARCH.md Pattern 6):
```swift
//
//  PlaceLookupService.swift
//  TripTracker
//
//  Protocol stub. Phase 2 refines async signatures and return types
//  once the capture flow defines what it needs.
//

import Foundation

// Result type placeholder — Phase 2 will define the real struct
struct PlaceLookupResult: Sendable {
    let name: String
    let latitude: Double?
    let longitude: Double?
}

protocol PlaceLookupService: Sendable {
    func search(query: String) async throws -> [PlaceLookupResult]
}
```

**Swift 6 protocol constraint:** All parameter and return types must be `Sendable`. Use only `String`, `URL`, `PersistentIdentifier`, or project-defined `Sendable` structs as parameters. Do not use `@Model` instances across protocol boundaries.

---

### `TripTracker/Services/ImportService.swift` (service protocol, transform)

**Analog:** none (first service protocol of this kind)

**New file pattern** (mirrors `PlaceLookupService.swift` structure):
```swift
//
//  ImportService.swift
//  TripTracker
//
//  Protocol stub. Phase 4 (import pipeline) refines this.
//

import Foundation

struct ImportedPlaceCandidate: Sendable {
    let name: String
    let sourceURL: URL
    let confidence: Double  // 0.0–1.0; Phase 4 replaces with real type
}

protocol ImportService: Sendable {
    func extractPlace(from url: URL) async throws -> ImportedPlaceCandidate
}
```

---

### `TripTracker/Services/PlannerEngine.swift` (service protocol, transform)

**Analog:** none (first service protocol of this kind)

**New file pattern** (mirrors `PlaceLookupService.swift` structure):
```swift
//
//  PlannerEngine.swift
//  TripTracker
//
//  Protocol stub. Phase 5 (trip planning) refines this.
//  CLLocationCoordinate2D — verify Sendable at implementation time
//  (C struct; expected to be Sendable but not verified in this session).
//

import Foundation
import SwiftData
import CoreLocation

protocol PlannerEngine: Sendable {
    func generateDayTrip(
        from places: [PersistentIdentifier],
        startingAt origin: CLLocationCoordinate2D
    ) async throws -> [PersistentIdentifier]  // Phase 5 replaces with TripPlan
}
```

---

### `TripTrackerTests/Mocks/MockPlaceLookupService.swift` (test/mock)

**Analog:** `TripTrackerTests/TripTrackerTests.swift` — establishes the test file header pattern and Swift Testing import.

**Test file header pattern** (`TripTrackerTests.swift` lines 1–9):
```swift
//
//  TripTrackerTests.swift
//  TripTrackerTests
//
//  Created by Gabriel Nielsen on 5/12/26.
//

import Testing
@testable import TripTracker
```

**New file pattern — mock struct implementing protocol**:
```swift
//
//  MockPlaceLookupService.swift
//  TripTrackerTests
//

import Foundation
@testable import TripTracker

struct MockPlaceLookupService: PlaceLookupService {
    var stubbedResults: [PlaceLookupResult] = []
    var stubbedError: Error? = nil

    func search(query: String) async throws -> [PlaceLookupResult] {
        if let error = stubbedError { throw error }
        return stubbedResults
    }
}
```

**Key constraint:** This file is in `TripTrackerTests/` target only — never added to `TripTracker` production target membership.

---

### `TripTrackerTests/Mocks/MockImportService.swift` (test/mock)

**Analog:** `TripTrackerTests/TripTrackerTests.swift` + `MockPlaceLookupService.swift` (once created above)

**Pattern — mirror MockPlaceLookupService**:
```swift
//
//  MockImportService.swift
//  TripTrackerTests
//

import Foundation
@testable import TripTracker

struct MockImportService: ImportService {
    var stubbedCandidate: ImportedPlaceCandidate? = nil
    var stubbedError: Error? = nil

    func extractPlace(from url: URL) async throws -> ImportedPlaceCandidate {
        if let error = stubbedError { throw error }
        return stubbedCandidate ?? ImportedPlaceCandidate(
            name: "Mock Place", sourceURL: url, confidence: 1.0
        )
    }
}
```

---

### `TripTrackerTests/Mocks/MockPlannerEngine.swift` (test/mock)

**Pattern — mirror MockPlaceLookupService**:
```swift
//
//  MockPlannerEngine.swift
//  TripTrackerTests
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

---

### `TripTrackerTests/FoundationTests/SchemaV1Tests.swift` (test, CRUD)

**Analog:** `TripTrackerTests/TripTrackerTests.swift` — test struct with `@Test` functions

**Test file pattern** (`TripTrackerTests.swift` lines 1–17):
```swift
import Testing
@testable import TripTracker

struct TripTrackerTests {
    @Test func example() async throws { }
}
```

**New file pattern — in-memory ModelContainer round-trip**:
```swift
//
//  SchemaV1Tests.swift
//  TripTrackerTests
//

import Testing
import SwiftData
@testable import TripTracker

struct SchemaV1Tests {

    // In-memory container helper — never touches disk or CloudKit
    private func makeContainer() throws -> ModelContainer {
        let schema = Schema(SchemaV1.models)
        let config = ModelConfiguration(schema: schema, isStoredInMemoryOnly: true)
        return try ModelContainer(for: schema, configurations: [config])
    }

    @Test func savedPlaceRoundTrip() async throws {
        let container = try makeContainer()
        let context = ModelContext(container)
        let place = SavedPlace(name: "Zion Narrows", type: .hike, region: "Utah")
        context.insert(place)
        try context.save()
        let results = try context.fetch(FetchDescriptor<SavedPlace>())
        #expect(results.count == 1)
        #expect(results.first?.name == "Zion Narrows")
        #expect(results.first?.type == .hike)
    }

    @Test func schemaVersionIdentifier() {
        #expect(SchemaV1.versionIdentifier == Schema.Version(1, 0, 0))
    }
}
```

---

### `TripTrackerTests/FoundationTests/SyncStatusManagerTests.swift` (test, event-driven)

**Pattern — mirror SchemaV1Tests struct shape; test state transitions directly**:
```swift
//
//  SyncStatusManagerTests.swift
//  TripTrackerTests
//

import Testing
@testable import TripTracker

@MainActor
struct SyncStatusManagerTests {

    @Test func initialStatusIsNil() {
        let manager = SyncStatusManager()
        #expect(manager.status == nil)
    }

    // Note: CKContainer.accountStatus is not mockable without a wrapper.
    // Phase 1 tests verify: (a) initial nil state, (b) appleUserID storage/clear,
    // (c) that start() does not crash. Live account status tests require a real device.
}
```

---

### `TripTrackerTests/FoundationTests/SIWAFlowTests.swift` (test, request-response)

**Pattern — mirror test struct shape; test credential-state logic only (no live auth)**:
```swift
//
//  SIWAFlowTests.swift
//  TripTrackerTests
//

import Testing
@testable import TripTracker

@MainActor
struct SIWAFlowTests {

    @Test func signOutClearsUserID() {
        let manager = SyncStatusManager()
        manager.appleUserID = "test.user.id.123"
        #expect(manager.appleUserID == "test.user.id.123")
        manager.appleUserID = nil
        #expect(manager.appleUserID == nil)
    }

    @Test func signOutPreservesNoOtherState() {
        // D-02: sign-out only clears Apple User ID; no SwiftData records touched.
        // This test verifies the manager's own contract only.
        let manager = SyncStatusManager()
        manager.appleUserID = "abc"
        manager.appleUserID = nil
        #expect(manager.status == nil)  // sign-out does not change sync status
    }
}
```

---

## Shared Patterns

### @Observable @MainActor class injection
**Source:** `TripTracker/Theme/ThemeManager.swift` lines 13–15 + `TripTracker/App/TripTrackerApp.swift` lines 11, 17
**Apply to:** `SyncStatusManager.swift`, `TripTrackerApp.swift`
```swift
// Declaration:
@Observable
@MainActor
final class SomeManager { ... }

// In TripTrackerApp:
@State private var someManager = SomeManager()

// Injection:
RootView()
    .environment(someManager)

// Consumption in any child view:
@Environment(SomeManager.self) private var someManager
```

### UserDefaults key prefix convention
**Source:** `TripTracker/Theme/ThemeManager.swift` lines 17–18
**Apply to:** `SyncStatusManager.swift` for the Apple User ID key
```swift
private static let presetKey = "tt.theme.preset"
private static let modeKey   = "tt.theme.mode"
// New keys must follow: "tt.<domain>.<field>"
// Apple User ID: "tt.auth.appleUserID"
```

### Raw-string enum / CloudKit-safe field pattern
**Source:** `TripTracker/Models/PlaceEnums.swift` lines 11–12; `TripTracker/Models/SavedPlace.swift` lines 16, 70–73
**Apply to:** `SchemaV1.swift` — all enum-backed fields on `SavedPlace`, and any fields added in future schemas
```swift
// Storage field:
var typeRaw: String

// Computed accessor:
var type: PlaceType {
    get { PlaceType(rawValue: typeRaw) ?? .other }
    set { typeRaw = newValue.rawValue }
}
```

### Swift Testing test struct shape
**Source:** `TripTrackerTests/TripTrackerTests.swift` lines 1–17
**Apply to:** All new test files
```swift
import Testing
@testable import TripTracker

struct XxxTests {
    @Test func someTest() async throws {
        #expect(condition)
    }
}
```

### Sendable protocol conformance (Swift 6)
**Source:** `TripTracker/Models/PlaceEnums.swift` lines 11, 48, 61, 77
**Apply to:** All new protocol definitions in `Services/`, all result/candidate structs
```swift
// Every protocol in Services/ must declare Sendable:
protocol SomeService: Sendable { ... }

// Every struct crossing actor boundaries must be Sendable:
struct SomeResult: Sendable { ... }
```

### Preview environment injection
**Source:** `TripTracker/App/RootView.swift` lines 35–38; `TripTracker/Features/Settings/SettingsView.swift` lines 47–50
**Apply to:** Any new or modified View files that consume `@Environment`
```swift
#Preview {
    SomeView()
        .environment(ThemeManager())
        .environment(SyncStatusManager())
        .environment(\.theme, Theme.resolve(preset: .forest, scheme: .light))
}
```

---

## No Analog Found

Files with no close match in the codebase (planner should use RESEARCH.md patterns instead):

| File | Role | Data Flow | Reason |
|---|---|---|---|
| `TripTracker/Services/ImportService.swift` | service (protocol) | transform | No existing service protocols; no import pipeline yet |
| `TripTracker/Services/PlannerEngine.swift` | service (protocol) | transform | No existing service protocols; no planner logic yet |

Both files follow the same stub structure as `PlaceLookupService.swift` (the first protocol being created this phase), so `PlaceLookupService.swift` serves as a same-phase analog once it is written.

---

## Metadata

**Analog search scope:** `TripTracker/` (all Swift source files), `TripTrackerTests/`
**Files scanned:** 15 Swift files across main target (15) and test target (1)
**Key constraint carried forward:** `@Attribute(.unique)` must be absent from all CloudKit-synced `@Model` types. The existing `SavedPlace.swift` has it and must have it removed as part of the `SchemaV1.swift` wrapping task.
**Pattern extraction date:** 2026-05-23
