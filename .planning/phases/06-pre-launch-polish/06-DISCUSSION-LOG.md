# Phase 6: Pre-Launch Polish - Discussion Log

> **Audit trail only.** Do not use as input to planning, research, or execution agents.
> Decisions are captured in CONTEXT.md — this log preserves the alternatives considered.

**Date:** 2026-06-19
**Phase:** 6-Pre-Launch Polish
**Areas discussed:** Backup data scope, Restore conflict behavior, Export/import UX, Launch gates & verification

---

## Backup data scope

### What should the backup file contain?

| Option | Description | Selected |
|--------|-------------|----------|
| Everything (full backup) | SavedPlaces + visited + CompletionRecords + park/trail progress + TripPlans/ItineraryItems | ✓ |
| Places + visited only | SavedPlaces with status fields, no trips/parks/trails | |
| SavedPlaces only | Raw places, no visited/completion data | |

**User's choice:** Everything (full backup)

### Park/Trail reference-data handling

| Option | Description | Selected |
|--------|-------------|----------|
| Visited flags only | Back up user progress (parkCode/name + date), re-match to reference data on restore | ✓ |
| Full park/trail records | Serialize entire objects incl. cached descriptions/coords | |
| Exclude entirely | Don't back up park/trail progress | |

**User's choice:** Visited flags only

### Schema version handling on import

| Option | Description | Selected |
|--------|-------------|----------|
| Accept current + older, reject newer | Map known-older versions forward; refuse newer-than-app | |
| Exact-match only (for now) | Accept only matching schemaVersion; reject otherwise | ✓ |
| Best-effort, ignore version | Decode whatever's present | |

**User's choice:** Exact-match only (for now) — pragmatic for v1.0; revisit at SchemaV5.

---

## Restore conflict behavior

### Import into an app that already has data

| Option | Description | Selected |
|--------|-------------|----------|
| Merge, skip duplicates by id | Insert new UUIDs, skip existing; non-destructive | ✓ |
| Replace all | Wipe + replace; destructive, needs confirmation | |
| Always insert (allow dupes) | Regenerate ids, import everything | |

**User's choice:** Merge, skip duplicates by id

### Proximity dedup during restore

| Option | Description | Selected |
|--------|-------------|----------|
| id-match only for v1.0 | Skip exact UUID collisions only; no proximity check | ✓ |
| id + proximity dedup | Also run ~500m duplicate review | |

**User's choice:** id-match only for v1.0

### Dangling references (trips/completions pointing at missing places)

| Option | Description | Selected |
|--------|-------------|----------|
| Import anyway, tolerate dangling | App already nil-safe (ItineraryItem A5) | ✓ |
| Skip records with missing refs | Drop items/records with absent referents | |

**User's choice:** Import anyway, tolerate dangling

---

## Export/import UX

### Export mechanism

| Option | Description | Selected |
|--------|-------------|----------|
| ShareLink with file | Temp file + SwiftUI share sheet | |
| Save-to-Files only | fileExporter / document picker | |
| Both | Share sheet + explicit Save-to-Files | ✓ |

**User's choice:** Both

### Import mechanism

| Option | Description | Selected |
|--------|-------------|----------|
| fileImporter in Settings | "Restore from Backup" button → document picker | ✓ |
| Reuse Phase 4 open-in-place wiring | Route backup type through KMZ-style import | |
| Both | Document-type registration + in-Settings importer | |

**User's choice:** fileImporter in Settings

### Import feedback

| Option | Description | Selected |
|--------|-------------|----------|
| Confirm + summary result | Pre-apply counts + post-apply summary | ✓ |
| Result summary only | Apply immediately, show counts after | |
| Silent success/fail | Toast only | |

**User's choice:** Confirm + summary result

---

## Launch gates & verification

### Manual gates (CloudKit promotion + 2-device sync)

| Option | Description | Selected |
|--------|-------------|----------|
| Runbook doc + checkpoints | LAUNCH-RUNBOOK.md step-by-step + human checkpoints | ✓ |
| Checklist only | Lightweight checklist in verification doc | |
| Just document, verify later | Defer execution outside GSD | |

**User's choice:** Runbook doc + checkpoints

### 500+ pin performance verification

| Option | Description | Selected |
|--------|-------------|----------|
| DEBUG seed generator + manual profile | DEBUG-only 500+ pin seeder + Instruments/on-device profiling | ✓ |
| Automated performance test | XCTest measure on filter/render path | |
| Manual only, no seeder | Visual inspection of existing data | |

**User's choice:** DEBUG seed generator + manual profile

### App Review pre-flight

| Option | Description | Selected |
|--------|-------------|----------|
| PrivacyInfo.xcprivacy + audit checklist | Privacy manifest + documented pre-flight checklist | ✓ |
| Checklist only | Audit checklist, no manifest | |
| Manifest only | Manifest, rely on runbook for rest | |

**User's choice:** PrivacyInfo.xcprivacy + audit checklist

---

## Claude's Discretion

- JSON encoding strategy (Codable DTOs decoupled from `@Model` types) and concrete DTO shape.
- Backup UTType / file extension (`.json` vs branded `.triptracker`).
- Location/surfacing of the DEBUG seed generator.

## Deferred Ideas

- Proximity (~500m) dedup during restore.
- Cross-schema-version backup migration (build at SchemaV5).
- Automatic / iCloud-document backup.
- Replace-all (destructive) restore mode.
- CSV / non-JSON export formats.
