# Phase 1: Foundation - Discussion Log

> **Audit trail only.** Do not use as input to planning, research, or execution agents.
> Decisions are captured in CONTEXT.md — this log preserves the alternatives considered.

**Date:** 2026-05-23
**Phase:** 1-Foundation
**Areas discussed:** User identity storage, Graceful degradation UX, Service protocol depth, ModelContainer model scope

---

## User Identity Storage

| Option | Description | Selected |
|--------|-------------|----------|
| Apple User ID only (AppStorage) | Store opaque Apple User ID in UserDefaults/AppStorage. No UserProfile model. CloudKit private DB handles sync implicitly. | ✓ (Claude) |
| UserProfile @Model in CloudKit | Create a UserProfile SwiftData model storing Apple User ID + display name captured on first sign-in. | |
| You decide | Claude picks. | ✓ |

**User's choice:** You decide (Claude selected: Apple User ID in AppStorage only)

**Notes:** User deferred both identity questions to Claude. Claude chose AppStorage-only storage because CloudKit private DB provides all user isolation automatically and a display name isn't needed in Phase 1. Sign-out preserves local data and clears AppStorage key — user confirmed "Preserve local data" approach.

---

## Graceful Degradation UX

| Option | Description | Selected |
|--------|-------------|----------|
| Floating banner (top of screen) | Non-blocking banner slides in at top of active screen when iCloud becomes unavailable. | ✓ |
| Settings tab badge + inline notice | Badge on Settings tab icon + status row inside Settings. | |
| Status row in Places + Map views only | Small sync-status indicator in Places/Map features only. | |

**User's choice:** Floating banner (top of screen)

**Notes on sync resume:** User chose "Show brief 'Synced' confirmation then dismiss" — banner flips to green Synced state briefly before auto-dismissing when iCloud comes back.

**Notes on banner triggers:** User chose two separate notices: "Not signed in" (with Sign In button) and "iCloud unavailable" (informational only).

---

## Service Protocol Depth

| Option | Description | Selected |
|--------|-------------|----------|
| Minimal stubs — just enough to compile and mock | Placeholder method signatures; Phase 2/4/5 refine actual signatures. | ✓ |
| Comprehensive — full signatures + error types now | Define all method signatures, async throws patterns, return types, domain error enums now. | |
| You decide | Claude picks. | |

**User's choice:** Minimal stubs — just enough to compile and mock

**File location:** User chose `Services/` for protocols, `TripTrackerTests/` for mocks (mocks never shipped in production target).

---

## ModelContainer Model Scope

| Option | Description | Selected |
|--------|-------------|----------|
| SavedPlace only | Only the existing model in VersionedSchema V1. Others added via versioned migrations per phase. | ✓ |
| All planned v1 models now | Add SavedPlace + TripPlan + ItineraryItem + CompletionRecord skeletons to V1 now. | |
| You decide | Claude picks. | |

**User's choice:** SavedPlace only

**Migration strategy:** User chose "New schema version per phase that adds models" — V1 → V2 → V3 etc. as phases introduce new models.

---

## Claude's Discretion

- **Identity store:** Claude chose AppStorage-only (no UserProfile model). Reasoning: CloudKit private DB provides implicit user isolation; a display name field isn't needed in Phase 1 and Apple only delivers it on first sign-in anyway.
- **Sign-out behavior:** Claude chose "Preserve local data" — directly satisfies FOUND-04, avoids any risk of data loss.
- **Migration versioning:** Claude chose explicit per-phase versions for clarity, even though SwiftData allows adding new models without a version bump. Explicit versions are safer and more auditable.

## Deferred Ideas

None — discussion stayed within Phase 1 scope.
