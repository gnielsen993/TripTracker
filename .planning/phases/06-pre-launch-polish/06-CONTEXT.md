# Phase 6: Pre-Launch Polish - Context

**Gathered:** 2026-06-19
**Status:** Ready for planning

<domain>
## Phase Boundary

This phase delivers two things:

1. **JSON backup/restore feature** (SETT-02, SETT-03) — the only substantial code
   work. A full-data backup exported to a JSON file (with `schemaVersion`) and a
   merge-based restore, surfaced in the existing Settings → "Backup" section stub
   (`SettingsView.swift:86-89`, currently a placeholder).

2. **Production-readiness gates** — CloudKit Dev→Prod promotion, 2-device sync
   verification, 500+ pin performance check, and App Review pre-flight (privacy
   manifest + audit). Most of these are human-performed/manual; this phase
   produces the artifacts (runbook, seed generator, privacy manifest, checklist)
   that make them executable and verifiable.

**In scope:** JSON export/import of user-owned data; LAUNCH-RUNBOOK.md; a
DEBUG-only test-pin seed generator; `PrivacyInfo.xcprivacy`; an App Review
pre-flight checklist.

**Out of scope (new capabilities → future phases):** iCloud/automatic backup,
proximity-based dedup during restore, cross-schema-version backup migration,
public sharing of backups, CSV/other export formats.
</domain>

<decisions>
## Implementation Decisions

### Backup data scope
- **D-01:** Full backup. The JSON file carries SavedPlaces (incl. visited/status
  fields), CompletionRecords, and TripPlans + ItineraryItems. A true
  "restore my whole app" safety net before launch — not just bare places.
- **D-02:** NationalPark and Trail records are backed up as **visited/completed
  flags only** — store user progress keyed by stable identifier (NationalPark by
  `parkCode`, Trail by `name`/`region`) plus the visited/completed date. Do NOT
  serialize the cached NPS descriptions/coordinates or bundled trail metadata.
  On restore, re-match flags onto the app's re-fetched/bundled reference data.
  Rationale: keeps backup small and avoids baking in stale cached reference data.
- **D-03:** The file includes a `schemaVersion` field (current schema is
  **SchemaV4** — version identifier `4.0.0`).
- **D-04:** Version handling for v1.0 is **exact-match only**: the importer
  accepts a file only when its `schemaVersion` matches the app's current schema;
  any other version is rejected with a clear error. Forward/backward migration of
  backups is explicitly deferred until a SchemaV5 actually exists.

### Restore conflict behavior
- **D-05:** Merge, **skip duplicates by UUID**. Insert records whose `id` is not
  already present; skip ones that already exist. Non-destructive, safe to run on
  top of partial data. No "replace all" / wipe behavior in v1.0.
- **D-06:** **id-match only** for v1.0 — do NOT run the ~500m proximity duplicate
  detection during restore. A backup→same-app round-trip always matches by id;
  proximity merge on import is a deferred enhancement.
- **D-07:** **Tolerate dangling references.** Import TripPlans/ItineraryItems and
  CompletionRecords even if a referenced SavedPlace (`savedPlaceID` / `entityID`)
  isn't present in the final dataset. The app already handles nil-lookup
  gracefully (ItineraryItem design A5 — UUID reference, not a @Relationship).

### Export / import UX
- **D-08:** **Export = share sheet + explicit Save-to-Files.** Generate the JSON
  to a temp file, offer a SwiftUI `ShareLink`/share sheet AND an explicit
  fileExporter "Save to Files" path. Surfaced in the Settings "Backup" section.
- **D-09:** **Import = `fileImporter` in Settings.** A "Restore from Backup"
  button opens a document picker filtered to the backup UTType (`.json` or a
  dedicated backup type). Self-contained in Settings — do NOT route restore
  through the Phase 4 KMZ open-in-place import pipeline.
- **D-10:** **Confirm + summary result feedback.** Before applying, show what
  will be imported (counts). After applying, show a result summary
  (e.g. "Imported 42 places, skipped 8 duplicates, 3 trips"). This is a data
  operation — be transparent.

### Launch gates & verification
- **D-11:** Produce a **`LAUNCH-RUNBOOK.md`** with exact step-by-step
  instructions for the manual gates: CloudKit Dev→Prod container promotion (hard
  gate — records do NOT transfer; must precede any TestFlight/App Store
  submission) and the 2-device iCloud sync test procedure (Device A save appears
  on Device B within 30s on stable Wi-Fi; edits + deletions propagate both ways).
  Treat each as a human-verification checkpoint logged in the phase, consistent
  with prior phases' device checkpoints.
- **D-12:** **DEBUG-only test-pin seed generator** for the 500+ pin / 60fps
  performance criterion. A debug action that loads 500+ synthetic places, gated
  out of release builds (`#if DEBUG`). Profiling itself (Instruments / on-device
  scroll-and-zoom observation) is a manual step documented in the runbook.
  Rendering is already `Marker`-only (no custom `Annotation`), the established
  performance guard from Phase 2.
- **D-13:** Produce **`PrivacyInfo.xcprivacy`** (declaring location use and any
  required-reason APIs — e.g. UserDefaults/file-timestamp access) AND a
  documented App Review pre-flight checklist (permission strings match the
  mandated copy, no private API usage, share extension confirmed as a thin
  trigger per Phase 4 constraints).

### Claude's Discretion
- Exact JSON encoding strategy (Codable DTOs vs. dictionary) and the concrete
  DTO shape — planner/researcher to decide, but it MUST be a stable
  representation decoupled from `@Model` types (do not encode SwiftData models
  directly).
- The concrete UTType / file extension for backups (e.g. `.json` vs a branded
  `.triptracker` type) — pick whatever makes fileImporter/ShareLink cleanest.
- Where the seed generator lives and how the DEBUG entry point is surfaced.
</decisions>

<canonical_refs>
## Canonical References

**Downstream agents MUST read these before planning or implementing.**

### Phase scope & requirements
- `.planning/ROADMAP.md` §"Phase 6: Pre-Launch Polish" — goal + 5 success criteria
- `.planning/REQUIREMENTS.md` SETT-02, SETT-03 — JSON export/import requirements
- `.planning/PROJECT.md` — core value, constraints (CloudKit-first, no backend)

### Schema & data model (backup must serialize these)
- `TripTracker/Models/SchemaV4.swift` — current schema (version `4.0.0`); all six
  `@Model` types: SavedPlace, NationalPark, Trail, CompletionRecord, TripPlan,
  ItineraryItem. Field names + defaults are the backup's source of truth.

### Integration surface
- `TripTracker/Features/Settings/SettingsView.swift` §"Backup" section
  (lines 86-89) — existing placeholder where export/import UI must be wired.

### Reusable patterns to follow
- `.planning/phases/04-import-capture/04-CONTEXT.md` and Phase 4 KMZ import code —
  document-type wiring, fileImporter usage, batch-review/confirm UX, and
  `@ModelActor` bulk insert (`try context.save()` required). Restore is a
  *separate* flow but should mirror these patterns.

### Project memory (MUST honor)
- Memory `reference_fitnesstracker_schema_playbook.md` — plan-less ModelContainer,
  never `migrationPlan:`; all new `@Model` fields optional/defaulted. Backup must
  not introduce schema changes that violate this.
- Memory `reference_swiftdata_cross_version_test_cast.md` — round-trip tests must
  use the same SchemaVN as the type they fetch (avoid full-bundle cast crash).
</canonical_refs>

<code_context>
## Existing Code Insights

### Reusable Assets
- `SettingsView.swift` "Backup" section — placeholder already present; this is the
  exact wiring point. No new tab/navigation needed.
- Phase 4 import pipeline (fileImporter, document types, `@ModelActor` batch
  insert, confirm/review UX) — patterns to reuse for the restore flow.
- `Marker`-only map rendering (Phase 2/MAP-08) — already satisfies the 500+ pin
  performance approach; perf work is verification + a seed generator, not a
  rewrite.

### Established Patterns
- Plan-less migration; all `@Model` fields optional with property-level defaults
  (CloudKit + FitnessTracker playbook). Backup/restore must not alter the schema.
- TDD: write round-trip + merge-dedup + version-mismatch tests as the feature is
  built (project constraint).

### Integration Points
- Settings "Backup" section → export (ShareLink + fileExporter) and import
  (fileImporter) entry points.
- Restore writes through SwiftData ModelContext / a dedicated `@ModelActor` for
  bulk insert; CloudKit sync then propagates restored records automatically.
- `PrivacyInfo.xcprivacy` added to the app target (and share extension target if
  required-reason APIs apply there).
</code_context>

<specifics>
## Specific Ideas

- Backup is a "restore my whole app" safety net, not a minimal places dump — the
  user explicitly chose the full-backup scope.
- Import summary should read like "Imported 42 places, skipped 8 duplicates,
  3 trips" — concrete counts, reassuring.
- CloudKit Dev→Prod promotion is a HARD gate: no TestFlight/App Store build is
  submitted until it's verified and documented (records do not transfer).
</specifics>

<deferred>
## Deferred Ideas

- **Proximity (~500m) dedup during restore** — id-match only for v1.0; revisit as
  an import-merge enhancement later.
- **Cross-schema-version backup migration** — exact-match only for v1.0; build
  forward-mapping when SchemaV5 exists.
- **Automatic/iCloud-document backup** — manual export/import only for v1.0.
- **Replace-all (destructive) restore mode** — not in v1.0; merge-only.
- **CSV / non-JSON export formats** — out of scope.

None of these block Phase 6 — discussion otherwise stayed within scope.
</deferred>

---

*Phase: 6-Pre-Launch Polish*
*Context gathered: 2026-06-19*
