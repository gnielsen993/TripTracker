---
phase: 01-foundation
plan: "05"
subsystem: app-shell
tags: [siwa, sync-status, banner, settings, overlay, swift6, cloudkit, authentication, foundation]
dependency_graph:
  requires:
    - 01-04 (SyncStatusManager + SyncStatus — created in Plan 04)
    - 01-02 (RootView, TripTrackerApp base structure)
  provides:
    - TripTracker/App/SyncStatusBanner.swift
    - TripTracker/App/TripTrackerApp.swift (SyncStatusManager wired)
    - TripTracker/App/RootView.swift (banner overlay + manager start)
    - TripTracker/Features/Settings/SettingsView.swift (Account section)
  affects:
    - All views relying on SyncStatusManager via .environment()
    - Settings > Account section behavior for all users
tech_stack:
  added:
    - AuthenticationServices (imported in TripTrackerApp, SyncStatusBanner, SettingsView)
  patterns:
    - "SyncStatusBanner as .overlay(alignment: .top) on RootView TabView — non-blocking top banner"
    - "@Environment(SyncStatusManager.self) pattern — mirrors @Environment(ThemeManager.self)"
    - "ASAuthorizationAppleIDProvider.credentialState on-launch check — session invalidation (T-05-02)"
    - "SignInWithAppleButton with empty requestedScopes — minimal SIWA per D-01"
    - "Sign-out = appleUserID = nil only — data not deleted per D-02"
    - ".task { try? await syncStatusManager.start() } on RootView for CKAccountChanged subscription"
key_files:
  created:
    - TripTracker/App/SyncStatusBanner.swift
  modified:
    - TripTracker/App/TripTrackerApp.swift
    - TripTracker/App/RootView.swift
    - TripTracker/Features/Settings/SettingsView.swift
decisions:
  - "Used .overlay(alignment: .top) for banner placement — non-blocking per D-04; .safeAreaInset was considered but overlay matches plan spec"
  - "SyncStatusBanner handles nil case defensively with EmptyView — RootView guards on status != nil before rendering"
  - "bannerStyle modifier extracted as private View extension — keeps per-row body lean"
  - "ThemeRadii uses sm/md/lg/pill names (not s/m) — discovered at implementation time, corrected before first build"
  - "Credential check in WindowGroup .task — runs once on launch, not on every scene phase change"
metrics:
  duration: "~25 minutes"
  completed_date: "2026-05-24"
  tasks_completed: 2
  tasks_total: 3
  files_created: 1
  files_modified: 3
requirements:
  - FOUND-02
  - FOUND-04
---

# Phase 1 Plan 05: SyncStatusBanner + App Shell Wiring Summary

**One-liner:** SyncStatusBanner.swift wired into RootView as a three-state .overlay (notSignedIn with inline SIWA button, iCloudUnavailable informational, synced auto-dismiss); TripTrackerApp injects SyncStatusManager and checks credential state on launch; SettingsView Account section replaces Sync placeholder with live SIWA sign-in/sign-out rows.

## Tasks Completed

| Task | Name | Commit | Files |
|------|------|--------|-------|
| 1 | Create SyncStatusBanner and update TripTrackerApp + RootView | 6141a4b | TripTracker/App/SyncStatusBanner.swift (created), TripTracker/App/TripTrackerApp.swift (modified), TripTracker/App/RootView.swift (modified) |
| 2 | Add SIWA Account section to SettingsView | b5144e4 | TripTracker/Features/Settings/SettingsView.swift (modified) |

## What Was Built

### SyncStatusBanner.swift (new)

`TripTracker/App/SyncStatusBanner.swift`:
- `struct SyncStatusBanner: View` — three-state top-of-screen floating banner
- `@Environment(SyncStatusManager.self)` — reads live status and triggers SIWA
- `@Environment(\.theme)` — themed with surface colors, accent, spacing, and radii tokens
- `.notSignedIn`: HStack with icloud.slash icon, text, Spacer, and `SignInWithAppleButton(.signIn)` at `width: 130, height: 36`; no scopes (D-01)
- `.iCloudUnavailable`: informational HStack with icloud.slash icon and text; no action
- `.synced`: HStack with checkmark.icloud icon and text; auto-dismisses when SyncStatusManager sets status back to nil
- `nil`: defensive `EmptyView()` — caller guards on `status != nil` before rendering
- `bannerStyle(theme:)` private View extension applies padding, surface background, corner radius, and shadow

### TripTrackerApp.swift (modified)

- Added `import AuthenticationServices`
- Added `@State private var syncStatusManager = SyncStatusManager()` adjacent to themeManager
- Added `.environment(syncStatusManager)` to WindowGroup RootView modifier chain
- Added `.task { if let userID = syncStatusManager.appleUserID { await checkSIWACredential(userID: userID) } }` on WindowGroup
- Added `private func checkSIWACredential(userID: String) async` — creates `ASAuthorizationAppleIDProvider`, checks `credentialState(forUserID:)`, sets `appleUserID = nil` on `.revoked` or `.notFound`; satisfies T-05-02

### RootView.swift (modified)

- Added `@Environment(SyncStatusManager.self) private var syncStatusManager`
- Added `.task { try? await syncStatusManager.start() }` on TabView — calls once when RootView appears; registers CKAccountChanged stream
- Added `.overlay(alignment: .top) { if syncStatusManager.status != nil { SyncStatusBanner() } }` — non-blocking top overlay per D-04
- Updated `#Preview` to include `.environment(SyncStatusManager())`

### SettingsView.swift (modified)

- Added `import AuthenticationServices`
- Added `@Environment(SyncStatusManager.self) private var syncStatusManager`
- Replaced `Section("Sync")` placeholder with `Section("Account")`:
  - Signed-in: `LabeledContent("iCloud Sync", value: "Active")` + destructive `Button` that sets `appleUserID = nil` (D-02: data not deleted)
  - Not-signed-in: `SignInWithAppleButton(.signIn)` with empty scopes (D-01), height 44
  - Both branches apply `listRowBackground` and `listRowInsets` per established styling pattern
- Updated `#Preview` to include `.environment(SyncStatusManager())`

## Verification Results

| Check | Result |
|-------|--------|
| `xcodebuild build` Task 1 | PASS — BUILD SUCCEEDED |
| `xcodebuild build` Task 2 | PASS — BUILD SUCCEEDED |
| `grep "struct SyncStatusBanner"` | PASS |
| All three SyncStatus cases handled | PASS |
| `grep "SignInWithAppleButton"` SyncStatusBanner | PASS |
| `grep "@State private var syncStatusManager"` | PASS |
| `grep ".environment(syncStatusManager)"` | PASS |
| `grep "checkSIWACredential"` | PASS |
| `grep "AuthenticationServices"` TripTrackerApp | PASS |
| `grep "Environment(SyncStatusManager.self)"` RootView | PASS |
| `.task { syncStatusManager.start() }` | PASS |
| `.overlay` in RootView | PASS |
| `SyncStatusManager()` in RootView #Preview | PASS |
| `grep "Environment(SyncStatusManager.self)"` SettingsView | PASS |
| `Section("Account")` in SettingsView | PASS |
| `role: .destructive` sign-out button | PASS |
| `appleUserID = nil` sign-out action (no model context call) | PASS |
| `requestedScopes = []` in banner | PASS |
| `requestedScopes = []` in settings | PASS |
| Human checkpoint (Task 3) | PENDING — awaiting user visual verification |

## Checkpoint: PENDING

Task 3 is a `type="checkpoint:human-verify"` gate. Execution has paused here.
The user must run the app in simulator to confirm:
1. Banner appears / does not appear based on iCloud sign-in state
2. Settings > Account section renders (sign-in or sign-out state)
3. No crash on launch
4. 5-tab navigation works normally

## Deviations from Plan

### Auto-fixed Issues

**1. [Rule 1 - Bug] ThemeRadii property name correction**
- **Found during:** Task 1 — writing SyncStatusBanner before first build
- **Issue:** Plan specified `theme.radii.m` and `theme.radii.s` for corner radii; the actual `ThemeRadii` struct (read from `Theme.swift`) uses `sm`, `md`, `lg`, `pill` — not `s`, `m`.
- **Fix:** Updated `SyncStatusBanner.swift` to use `theme.radii.sm` and `theme.radii.md` before first build attempt.
- **Files modified:** `TripTracker/App/SyncStatusBanner.swift`
- **Commit:** 6141a4b (incorporated into Task 1 commit before build)

## Known Stubs

None. All implemented views use live `SyncStatusManager` state — no hardcoded placeholders remain in the files modified by this plan.

## Threat Flags

No new threat surface beyond the plan's threat model. All STRIDE mitigations implemented:
- T-05-01: `requestedScopes = []` in both banner and settings (no email/name requested)
- T-05-02: `checkSIWACredential` runs on every launch; .revoked/.notFound clears stored ID
- T-05-04: `appleUserID` stored in UserDefaults app sandbox; no egress

## Self-Check: PASSED

Files confirmed present:
- FOUND: TripTracker/App/SyncStatusBanner.swift
- FOUND: TripTracker/App/TripTrackerApp.swift (modified)
- FOUND: TripTracker/App/RootView.swift (modified)
- FOUND: TripTracker/Features/Settings/SettingsView.swift (modified)

Commits confirmed:
- FOUND: 6141a4b (Task 1 — feat(01-05): SyncStatusBanner, TripTrackerApp wiring, RootView overlay)
- FOUND: b5144e4 (Task 2 — feat(01-05): add Account section to SettingsView)
