---
phase: 04-import-capture
plan: 02
subsystem: import-capture
tags: [share-extension, url-import, extraction, confirmation-ui, tdd, ios26]
requirements: [IMPORT-01, IMPORT-02, IMPORT-03, IMPORT-04, IMPORT-05, IMPORT-07]

dependency-graph:
  requires:
    - 04-01  # ImportService protocol, ImportQueueManager, ImportConfidence, ImportedPlaceCandidate
  provides:
    - TripTrackerShareExtension target (thin URL trigger)
    - URLExtractionService (LPMetadataProvider → NLTagger → MKLocalSearch pipeline)
    - ImportConfirmView (confirmation sheet with confidence badge, map preview, duplicate check)
    - RootView scenePhase drain + import sheet presentation
    - ImportQueueManager injected at app root
  affects:
    - TripTracker/App/RootView.swift
    - TripTracker/App/TripTrackerApp.swift
    - TripTracker/Features/Capture/AddPlaceViewModel.swift

tech-stack:
  added:
    - LPMetadataProvider (LinkPresentation) — page title fetch, shouldFetchSubresources=false
    - NLTagger with .nameType scheme — on-device place entity extraction (new instance per call)
    - URLExtractionService — @MainActor ImportService conformer
    - TripTrackerShareExtension — UIViewController-based App Extension target (com.apple.share-services)
    - URL: Identifiable extension — required for .sheet(item: $pendingImportURL)
  patterns:
    - TDD RED → GREEN on Task 2 (URLExtractionService) and Task 3 (ImportConfirmView/IMPORT-04 guard)
    - FIFO URL queue drain via .onChange(of: scenePhase) two-param form + .onOpenURL fallback
    - @MainActor isolation for LPMetadataProvider (requires main thread WKWebView)
    - nonisolated static helpers for NLTagger extraction + confidence classification (testability)
    - MKMapItem consumed immediately in @MainActor scope (not Sendable — never stored/returned)

key-files:
  created:
    - TripTrackerShareExtension/ShareViewController.swift
    - TripTrackerShareExtension/Info.plist
    - TripTrackerShareExtension/TripTrackerShareExtension.entitlements
    - TripTracker/Services/URLExtractionService.swift
    - TripTracker/Services/KMZParser.swift (TDD RED stub for Plan 03 compile)
    - TripTracker/Features/Capture/ImportConfirmView.swift
    - TripTrackerTests/ImportTests/ImportConfirmViewTests.swift
  modified:
    - TripTracker.xcodeproj/project.pbxproj (TripTrackerShareExtension target + embed)
    - TripTracker/Features/Capture/AddPlaceViewModel.swift (save() + sourceURL/sourceKind params)
    - TripTracker/App/RootView.swift (scenePhase drain + importQueueManager + pendingImportURL)
    - TripTracker/App/TripTrackerApp.swift (importQueueManager @State + environment injection)
    - TripTrackerTests/Mocks/MockNPSService.swift (@unchecked Sendable fix)
    - TripTrackerTests/ImportTests/URLExtractionTests.swift (RED → GREEN)
    - TripTrackerTests/ImportTests/ConfidenceClassificationTests.swift (RED → GREEN)

decisions:
  - id: D-EXT-PBXPROJ
    title: Manually authored PBX objects for Share Extension target
    rationale: PBXFileSystemSynchronizedRootGroup is used by the main/test targets for auto-sync,
      but new app extension targets require explicit PBX objects (Native Target, build phases,
      build configs, group). Used BB000001–BB000017 ID namespace to avoid collisions.
  - id: D-MAINACTOR-LPMP
    title: URLExtractionService is @MainActor
    rationale: LPMetadataProvider internally creates a WKWebView; must run on main thread.
      Static helpers (extractPlaceName, classifyConfidence) are nonisolated for test access.
  - id: D-URL-IDENTIFIABLE
    title: URL: Identifiable via @retroactive extension in RootView.swift
    rationale: .sheet(item: $pendingImportURL) requires URL: Identifiable. URL is a value type
      that uniquely identifies by absoluteString. Using @retroactive to avoid "potential future
      conformance" warning while keeping the extension local to the app target.
  - id: D-KMZPARSER-STUB
    title: KMZParser.swift stub created in Plan 02
    rationale: Plan 03 KML test stubs (KMLParserTests, KMLCategoryMappingTests) reference KMZParser
      and KMZCategoryMapper. These types did not exist, causing test compilation failure.
      Created a TDD RED stub in Services/ so the test target compiles; Plan 03 replaces with
      real implementation.

metrics:
  duration: ~4 hours (including context window continuation)
  completed: 2026-05-30T01:04:45Z
  tasks_completed: 3
  files_created: 7
  files_modified: 7
---

# Phase 4 Plan 02: URL Import Vertical Slice Summary

**One-liner:** Full URL import slice — Share Extension thin trigger + LPMetadataProvider/NLTagger/MKLocalSearch extraction + ImportConfirmView confidence badge + scenePhase FIFO drain with IMPORT-04 no-auto-save guard.

## What Was Built

This plan delivered the complete URL import end-to-end path:

1. **Share Extension** (`TripTrackerShareExtension`) — thin UIViewController that writes the shared URL to App Group UserDefaults (`group.lauterstar.TripTracker`, key `pendingImportURLs`) and calls `completeRequest()`. No SwiftData, no ModelContainer, no TripTracker module import.

2. **URLExtractionService** — `@MainActor final class URLExtractionService: ImportService`. LPMetadataProvider fetches page title (shouldFetchSubresources=false per T-04-02-INFO), NLTagger extracts `.placeName` entities (new instance per call, never stored), MKLocalSearch geocodes the entity/title. `nonisolated static` helpers (extractPlaceName, classifyConfidence) tested directly without @MainActor hop.

3. **ImportConfirmView** — Sheet with immediate ProgressView overlay (D-01/D-03), `.task` pipeline that never calls save (IMPORT-04), confidence pill badge (high→green/medium→amber/low→danger), editable-by-default TextField for low confidence (D-13), Map preview with Marker, re-search sheet (D-05), type picker, inline duplicate warning (IMPORT-07), mandatory Save button only.

4. **App wiring** — RootView: `.onChange(of: scenePhase)` two-param drain (Pitfall 5), `.onOpenURL` fallback (Research A5), `.sheet(item: $pendingImportURL)` FIFO presentation. TripTrackerApp: `@State private var importQueueManager = ImportQueueManager()` injected via `.environment(importQueueManager)`.

## Task Commits

| Task | Description | Commit |
|------|-------------|--------|
| Task 1 | Create TripTrackerShareExtension thin trigger target | `208a2cb` |
| Task 2 RED/GREEN | URLExtractionService + KMZParser stub | `5f57875` |
| Task 3 RED | IMPORT-04 test + AddPlaceViewModel.save() extension | `6750869` |
| Task 3 GREEN | ImportConfirmView + RootView drain + app wiring | `2ef27da` |

## Deviations from Plan

### Auto-fixed Issues

**1. [Rule 1 - Bug] Info.plist missing required bundle keys**
- **Found during:** Task 1 (build failure: "Embedded binary's bundle identifier is not prefixed with parent app's bundle identifier")
- **Issue:** GENERATE_INFOPLIST_FILE=NO requires the custom plist to contain all CFBundle* keys; the initial Info.plist only had NSExtension content
- **Fix:** Added CFBundleIdentifier=$(PRODUCT_BUNDLE_IDENTIFIER), CFBundleExecutable=$(EXECUTABLE_NAME), CFBundlePackageType=XPC!, CFBundleDisplayName, CFBundleShortVersionString, CFBundleVersion to Info.plist
- **Files modified:** TripTrackerShareExtension/Info.plist
- **Commit:** 208a2cb

**2. [Rule 3 - Blocking] KMLParserTests/KMLCategoryMappingTests referenced undefined KMZParser/KMZCategoryMapper symbols**
- **Found during:** Task 2 test run
- **Issue:** Plan 03 TDD RED stubs imported undefined types from the main target; test target failed to compile
- **Fix:** Created TripTracker/Services/KMZParser.swift with TDD RED stubs providing KMLPlacemark, KMZParser, KMZCategoryMapper. Added nonisolated to KMZCategoryMapper.map() to prevent @MainActor inference (SWIFT_DEFAULT_ACTOR_ISOLATION=MainActor build setting).
- **Files modified:** TripTracker/Services/KMZParser.swift (created)
- **Commit:** 5f57875

**3. [Rule 3 - Blocking] MockNPSService Sendable compile error**
- **Found during:** Task 2 test run
- **Issue:** "Stored property 'stubbedError' of 'Sendable'-conforming class 'MockNPSService' is mutable" — Swift 6 strict concurrency violation
- **Fix:** Added @unchecked Sendable to MockNPSService class declaration
- **Files modified:** TripTrackerTests/Mocks/MockNPSService.swift
- **Commit:** 5f57875

**4. [Rule 1 - Bug] Secrets.xcconfig missing in worktree**
- **Found during:** Task 1 build attempt
- **Issue:** project.pbxproj referenced Secrets.xcconfig (AA000002); worktree had no copy
- **Fix:** Copied Secrets.xcconfig from main repo to worktree root
- **Files modified:** Secrets.xcconfig (worktree copy)
- **Commit:** 208a2cb

**5. [Rule 1 - Bug] URL not Identifiable in Swift**
- **Found during:** Task 3 implementation of .sheet(item: $pendingImportURL)
- **Issue:** URL does not conform to Identifiable; .sheet(item:) requires Identifiable binding
- **Fix:** Added `extension URL: @retroactive Identifiable { public var id: String { absoluteString } }` in RootView.swift
- **Files modified:** TripTracker/App/RootView.swift
- **Commit:** 2ef27da

**6. [Rule 3 - Blocking] Duplicate Info.plist in Resources build phase**
- **Found during:** Task 1 pbxproj authoring
- **Issue:** Initial pbxproj had BB000015 (Info.plist in Resources) causing "duplicate output file" warning
- **Fix:** Removed BB000015 build file entry from Resources phase; INFOPLIST_FILE build setting handles processing
- **Files modified:** TripTracker.xcodeproj/project.pbxproj
- **Commit:** 208a2cb

**7. [Rule 3 - Blocking] Test runner crashed with CODE_SIGNING_ALLOWED=NO**
- **Found during:** Task 2 test run
- **Issue:** "Early unexpected exit, operation never finished bootstrapping" — simulator tests require normal signing
- **Fix:** Removed CODE_SIGNING_ALLOWED=NO from extension build settings; normal signing used
- **Files modified:** TripTracker.xcodeproj/project.pbxproj
- **Commit:** 5f57875

## Known Stubs

- `TripTracker/Services/KMZParser.swift` — KMZParser.parse(kmlData:), KMZParser.parse(kmzData:), KMZCategoryMapper.map(styleUrl:category:) are TDD RED stubs that throw/return defaults. Plan 03 replaces with real KMZ/KML parsing implementation.

## Threat Flags

No new threat surface introduced beyond the plan's `<threat_model>` register. All mitigations applied:
- T-04-02-EXT: ShareViewController imports only UIKit + UniformTypeIdentifiers; no SwiftData
- T-04-02-INFO: shouldFetchSubresources = false; URLExtractionError descriptions omit URL contents
- T-04-02-SILENT: No save path in .task; ImportConfirmViewTests proves the IMPORT-04 guard

## What Needs Manual Verification (Task 4 Checkpoint)

The checkpoint covers two assumptions that cannot be unit-tested:
- A1: TikTok og:title quality — does the extraction pipeline yield medium/high confidence on real TikTok travel URLs?
- UX timing: Does ImportConfirmView open immediately after foregrounding from the share sheet?
- IMPORT-07: Does the duplicate warning fire correctly for a URL import near an existing pin?

## Self-Check: PASSED

All created files exist on disk. All task commits verified in git log.

| Item | Status |
|------|--------|
| ImportConfirmView.swift | FOUND |
| URLExtractionService.swift | FOUND |
| ShareViewController.swift | FOUND |
| ImportConfirmViewTests.swift | FOUND |
| 04-02-SUMMARY.md | FOUND |
| Commit 208a2cb (Task 1) | FOUND |
| Commit 5f57875 (Task 2) | FOUND |
| Commit 6750869 (Task 3 RED) | FOUND |
| Commit 2ef27da (Task 3 GREEN) | FOUND |
