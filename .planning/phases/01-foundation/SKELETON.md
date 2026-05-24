# Walking Skeleton — TripTracker

**Phase:** 1
**Generated:** 2026-05-23

## Capability Proven End-to-End

A user launches TripTracker, the app initializes a CloudKit-enabled SwiftData ModelContainer, a SavedPlace can be written and read back from the in-memory store without error, the sync status banner renders at the top of RootView (driven by a live CKAccountStatus check), and a Sign in with Apple button is reachable in Settings — all with SWIFT_STRICT_CONCURRENCY = complete and the test suite green.

## Architectural Decisions

| Decision | Choice | Rationale |
|---|---|---|
| Language | Swift 6, SWIFT_STRICT_CONCURRENCY = complete | Mandated; strict concurrency is correct for a CloudKit-sync app and catches actor-crossing bugs at compile time |
| Deployment target | iOS 26.2 | Mandated; unlocks SwiftData class inheritance, MKGeocodingRequest, GeoToolbox |
| Persistence | SwiftData with VersionedSchema (SchemaV1) | Mandated; VersionedSchema is required before any CloudKit sync touches a real device — field names are permanent once synced |
| Sync | CloudKit private database via ModelConfiguration(.automatic) | Mandated; private DB is user-scoped, no server cost, integrates natively with SIWA identity |
| Auth | Sign in with Apple (ASAuthorizationAppleIDProvider) | Mandated; Apple-ecosystem-first; CloudKit private DB provides implicit user isolation |
| Identity store | UserDefaults key "tt.auth.appleUserID" (String) | No UserProfile @Model needed — CloudKit private DB scopes records to the iCloud account automatically |
| Observable pattern | @Observable + @MainActor class, injected via .environment() | Mirrors ThemeManager (already established); SyncStatusManager follows identical shape |
| Background DB operations | @ModelActor macro | Mandated in CLAUDE.md; Phase 4 (import) will use it heavily; scaffolded here |
| Service testability | Sendable protocol stubs in Services/, mocks in TripTrackerTests/ only | TDD constraint; mockable from day one without live API calls |
| Directory layout | App/ Core/ Models/ Services/ Features/{feature}/ Theme/ | Established in Phase 0; Phase 1 populates Core/ and Services/ for the first time |
| Test framework | Swift Testing (@Test, #expect) | Already bootstrapped in TripTrackerTests.swift |

## Stack Touched in Phase 1

- [x] Project scaffold — Swift 6, iOS 26.2, SWIFT_STRICT_CONCURRENCY = complete
- [x] Data layer — SchemaV1 VersionedSchema + ModelContainer with CloudKit config; in-memory round-trip test
- [x] Auth — Sign in with Apple credential flow; credential state check on launch
- [x] Sync infrastructure — SyncStatusManager observing CKAccountChanged; banner overlay on RootView
- [x] Service contracts — PlaceLookupService, ImportService, PlannerEngine as Sendable protocols + mock implementations
- [ ] Deployment — local simulator only; CloudKit container must be verified in Dashboard before cross-device test

## Out of Scope (Deferred to Later Slices)

- Manual place save flow (Phase 2)
- Map view with pins (Phase 2)
- URL import / share extension (Phase 4)
- Trip planner logic (Phase 5)
- JSON export/import backup (Phase 6)
- CloudKit production promotion — development environment only in Phase 1 (Phase 6 gate)
- @ModelActor PlaceDataActor heavy usage — actor defined as infrastructure stub; first real use in Phase 4

## Subsequent Slice Plan

Each later phase adds one vertical slice on top of this skeleton without altering these architectural decisions:

- Phase 2: Core Save Loop — manual place save, full-bleed map, geographic filter, list view, theme picker
- Phase 3: Adventure Tracking — mark visited, Flighty-style fill map, national parks, trails, stats dashboard
- Phase 4: Import & Capture — share sheet extension, on-device extraction pipeline, KMZ/KML import
- Phase 5: Trip Planning — day trip generator, multi-day builder, feasibility engine, map export
- Phase 6: Pre-Launch Polish — JSON backup, CloudKit production promotion gate, 2-device sync, performance
