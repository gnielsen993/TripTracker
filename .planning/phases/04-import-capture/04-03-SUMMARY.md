---
phase: 04-import-capture
plan: "03"
subsystem: import-capture
tags: [kml, kmz, import, bulk-review, model-actor, zip]
dependency_graph:
  requires: [04-01, 04-02]
  provides: [KMZParser, ImportBatchActor, KMZImportReviewView, document-import-wiring]
  affects: [TripTracker/Services, TripTracker/Features/Capture, TripTracker/App]
tech_stack:
  added: [Compression framework (COMPRESSION_ZLIB for raw DEFLATE), Foundation.XMLParser (SAX KML parse)]
  patterns: [pure-Swift ZIP local-file-header reader, SAX XMLParserDelegate state machine, @ModelActor explicit save, nonisolated pure duplicate check, security-scoped resource access]
key_files:
  created:
    - TripTracker/Services/KMZParser.swift
    - TripTracker/Services/ImportBatchActor.swift
    - TripTracker/Features/Capture/KMZImportReviewView.swift
  modified:
    - TripTracker/App/RootView.swift
    - TripTracker/Info.plist
    - TripTrackerTests/ImportTests/KMLParserTests.swift
    - TripTrackerTests/ImportTests/KMLCategoryMappingTests.swift
decisions:
  - "DEFLATE decompression: used Apple Compression framework compression_decode_buffer(COMPRESSION_ZLIB) instead of NSData.decompressed(using: .zlib); the NSData approach requires a zlib-wrapped stream (header + Adler-32 trailer computed on decompressed data), but we only have the compressed bytes at unpack time — a chicken-and-egg that makes the NSData path infeasible without a second pass. COMPRESSION_ZLIB handles raw ZIP DEFLATE directly."
  - "KMLPlacemark.mappedPlaceType marked nonisolated: project uses -default-isolation=MainActor; without nonisolated the computed property cannot be accessed from @ModelActor context."
  - "KMZ review sheet uses Binding(get:set:) on optional array instead of Identifiable wrapper for simplicity."
metrics:
  duration: 1685
  completed_date: "2026-06-01"
  task_count: 3
  file_count: 7
---

# Phase 04 Plan 03: KMZ/KML Bulk Import Vertical Slice Summary

**One-liner:** Pure-Swift KMZ ZIP unpacker + KML SAX parser + checkbox bulk-review sheet with duplicate badges + background ModelActor bulk insert, wired end-to-end from Files/share sheet delivery to SwiftData persistence.

## Tasks Completed

| # | Task | Commit | Status |
|---|------|--------|--------|
| 1 | KMZParser — ZIP unpack, KML parse, category map | 086b6e9 | Done |
| 2 | ImportBatchActor + KMZImportReviewView | bdda749 | Done |
| 3 | Document import wiring (RootView + Info.plist) | 48398fd | Done |
| 4 | Human verify: A2 DEFLATE on real Google Maps KMZ | — | **Approved** (user-verified 2026-05-31) |

## What Was Built

### KMZParser.swift

`struct KMZParser` with `parse(kmzData:)` and `parse(kmlData:)`. Internally uses:

- `KMZUnpacker` (pure-Swift ZIP local-file-header reader): scans entries, finds the first `.kml` file, handles stored (method 0) and DEFLATE (method 8) compression. Rejects path-traversal filenames (`..`, leading `/`) with `KMZError.invalidEntry` (T-04-03-TRAVERSAL).
- `KMLParserDelegate` (SAX XMLParserDelegate): state machine over `<Placemark>`, `<name>`, `<styleUrl>`, `<coordinates>`, `<ExtendedData>/<Data name="Category">/<value>`. Parses lon-first coordinates per KML 2.2 spec (Pitfall 8), caps names at 200 chars (T-04-03-NAME), validates coordinate ranges (T-04-03-COORD).
- `KMZCategoryMapper`: maps styleUrl/category keyword substrings to `PlaceType`; defaults to `.activity` (D-10).
- `KMLPlacemark: Sendable` value type with `nonisolated var mappedPlaceType`.
- `KMZError: Error` with `noKMLEntry`, `invalidEntry`, `malformedArchive` cases.

DEFLATE decompression uses `compression_decode_buffer(COMPRESSION_ZLIB)` from Apple's Compression framework — this handles raw ZIP DEFLATE (method 8) without requiring a zlib header/trailer.

### ImportBatchActor.swift

`@ModelActor actor ImportBatchActor` with `func importPlacemarks(_ placemarks: [KMLPlacemark]) throws`. Inserts `SavedPlace` records with `sourceKind: .kmzImport`, skips placemarks with nil coordinates, calls `try modelContext.save()` exactly once after the loop (T-04-03-SAVE / Pitfall 7).

### KMZImportReviewView.swift

`struct KMZImportReviewView: View` with:
- Custom `init` that defaults `selectedIndices` to all placemark indices (D-08).
- Select-all `Toggle` in the list header (D-08).
- `ForEach` rows with per-row checkbox toggles, mapped PlaceType caption, and inline "Possible duplicate" badge when `isDuplicate(_:)` returns true (D-09, IMPORT-07).
- `isDuplicate(_:)` calls `AddPlaceViewModel().checkForDuplicate(coordinate:in: allPlaces)` — the existing `nonisolated` pure function (reuse, not reimplementation).
- "Import N Places" button: constructs `ImportBatchActor(modelContainer: modelContext.container)`, calls `try await actor.importPlacemarks(selected)` (Void), then `onDismiss()`. Parse error surfaced as non-blocking text notice.

### Info.plist

Added `CFBundleDocumentTypes` (KML + KMZ as Viewer, `.kml`/`.kmz` extensions) and `UTImportedTypeDeclarations` for `com.google.earth.kml` and `com.google.earth.kmz`. Registers TripTracker as a Viewer so Files and the share sheet offer "Open in TripTracker" for both file types.

### RootView.swift

Extended `.onOpenURL` to branch on `url.isFileURL` + `url.pathExtension` (`kmz`/`kml`):
- **File URL path:** reads data inside security-scoped resource access, calls `KMZParser`, sets `pendingDocumentPlacemarks`.
- **Web URL path:** existing `importQueueManager.dequeueFirst()` drain (Plan 02 behaviour unchanged).
Added `.sheet(isPresented:)` driven by `pendingDocumentPlacemarks != nil` presenting `KMZImportReviewView`.

## Deviations from Plan

### Auto-fixed Issues

**1. [Rule 1 - Bug] Fixed DEFLATE decompression approach**
- **Found during:** Task 1 (parsesFixtureKMZFile test failing with .malformedArchive)
- **Issue:** Plan specified `(compressedData as NSData).decompressed(using: .zlib)` for DEFLATE. ZIP uses raw DEFLATE (method 8) with no zlib header or trailer. NSData `.decompressed(using: .zlib)` requires a zlib-wrapped stream: 2-byte header + data + 4-byte Adler-32 of the **decompressed** bytes. Since we don't have the decompressed bytes before decompressing, the Adler-32 would be wrong (chicken-and-egg).
- **Fix:** Used Apple Compression framework `compression_decode_buffer(COMPRESSION_ZLIB)` which operates on raw DEFLATE directly. Added `import Compression`.
- **Files modified:** `TripTracker/Services/KMZParser.swift`
- **Commit:** 086b6e9

**2. [Rule 1 - Bug] KMLPlacemark.mappedPlaceType marked nonisolated**
- **Found during:** Task 2 (build error when accessing mappedPlaceType from ImportBatchActor)
- **Issue:** Project uses `-default-isolation=MainActor` (Swift 6 strict concurrency). `mappedPlaceType` was inferred as `@MainActor`-isolated, but `ImportBatchActor` is a non-MainActor context. Accessing a `@MainActor` property from a nonisolated actor context is a compile error.
- **Fix:** Added `nonisolated` to `var mappedPlaceType: PlaceType`.
- **Files modified:** `TripTracker/Services/KMZParser.swift`
- **Commit:** bdda749

**3. [Rule 3 - Blocking] Missing Secrets.xcconfig in worktree**
- **Found during:** Task 1 test run setup
- **Issue:** `Secrets.xcconfig` is gitignored and not in the worktree. xcodebuild failed with "Unable to open base configuration reference file".
- **Fix:** Created a symlink in the worktree pointing to the main repo's Secrets.xcconfig.
- **Not committed** (symlink is to a gitignored file; worktree-only local fix).

## Assumptions Validated / Invalidated

**Assumption A2 (DEFLATE decompression):** PARTIALLY VALIDATED in the unit test environment with the `sample.kmz` fixture (DEFLATE method 8, confirmed via `xxd`). The `compression_decode_buffer(COMPRESSION_ZLIB)` approach works for this fixture. However, the plan's definitive human-verify checkpoint (Task 4) against a **real Google Maps export** is still required — the sample.kmz is a synthetically crafted fixture, not an actual Google Maps export.

## Known Stubs

None — all implemented paths are functional. The `parsesFixtureKMZFile` test validates the DEFLATE path against the bundled fixture. The human-verify checkpoint (Task 4) is the definitive validation against a real export.

## Threat Flags

No new security-relevant surface introduced beyond what was planned in the threat model. All T-04-03-* mitigations are implemented: path-traversal guard, coordinate range guard, name length cap, explicit ModelContext save.

## Task 4 — Human Verification: APPROVED (2026-05-31)

User confirmed the KMZ/KML import flow against a real Google Maps export — Assumption A2 (real-export DEFLATE via `COMPRESSION_ZLIB`) validated on device; KMZ yielded placemarks (non-zero), so ZIPFoundation escalation is NOT needed. Original checkpoint procedure (for the record):

1. A real Google Maps "My Maps" KMZ export (and separately a KML export).
2. Building and running TripTracker on iOS 26 simulator or device.
3. Opening the KMZ from Files → confirming `KMZImportReviewView` shows placemarks (not zero).
4. **Critical (A2):** Verifying the KMZ yields placemarks (not zero) — if it yields zero but KML yields the expected count, `COMPRESSION_ZLIB` does not handle this KMZ format. If so, escalate to add ZIPFoundation as an approved exception.
5. Confirming duplicate badge appears for places within ~500m of existing pins.
6. Importing a selection and verifying exactly those places appear in Places list with correct coordinates.

## Self-Check: PASSED

All created files verified present on disk. All 3 task commits verified in git log.

| Item | Status |
|------|--------|
| TripTracker/Services/KMZParser.swift | FOUND |
| TripTracker/Services/ImportBatchActor.swift | FOUND |
| TripTracker/Features/Capture/KMZImportReviewView.swift | FOUND |
| TripTracker/App/RootView.swift (modified) | FOUND |
| TripTracker/Info.plist (modified) | FOUND |
| Commit 086b6e9 (Task 1) | FOUND |
| Commit bdda749 (Task 2) | FOUND |
| Commit 48398fd (Task 3) | FOUND |
