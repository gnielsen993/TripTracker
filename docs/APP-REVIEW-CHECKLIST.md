# TripTracker App Review Pre-Flight Checklist

Complete every item below before submitting a build to App Store Connect. Each item
includes a one-line how-to-verify so the check can be performed without ambiguity.

Items are grouped by domain. Tick each `- [ ]` box as you confirm it.

---

## 1. Privacy Manifest (PrivacyInfo.xcprivacy)

- [ ] **`PrivacyInfo.xcprivacy` is present in the main app target (`TripTracker`).**
  Verify: Xcode → select `TripTracker` target → Build Phases → Copy Bundle Resources →
  `PrivacyInfo.xcprivacy` appears in the list.

- [ ] **`PrivacyInfo.xcprivacy` is present in the Share Extension target (`TripTrackerShareExtension`).**
  Verify: same check as above but select `TripTrackerShareExtension` target. The
  extension uses App Group UserDefaults (a required-reason API), so it must have its own
  manifest.

- [ ] **`NSPrivacyAccessedAPICategoryUserDefaults` is declared with reason code `CA92.1`.**
  Verify: open `PrivacyInfo.xcprivacy` → confirm `NSPrivacyAccessedAPIType` =
  `NSPrivacyAccessedAPICategoryUserDefaults` and `NSPrivacyAccessedAPITypeReasons`
  contains `CA92.1`. Used by `@AppStorage` in `ThemeManager`, `SyncStatusManager`, and
  `ImportQueueManager`.

- [ ] **`NSPrivacyAccessedAPICategoryFileTimestamp` is declared with reason code `3B52.1`.**
  Verify: open `PrivacyInfo.xcprivacy` → confirm `NSPrivacyAccessedAPIType` =
  `NSPrivacyAccessedAPICategoryFileTimestamp` and `NSPrivacyAccessedAPITypeReasons`
  contains `3B52.1`. Used by `FileManager` calls in `BackupRestoreActor` (temp file
  write) and `Data(contentsOf:)` reads.

- [ ] **`NSPrivacyTracking` is `false`.**
  Verify: `PrivacyInfo.xcprivacy` → `NSPrivacyTracking` key has a `<false/>` value.
  TripTracker does not track users or share data with third parties.

- [ ] **`NSPrivacyTrackingDomains` and `NSPrivacyCollectedDataTypes` are empty arrays.**
  Verify: both keys exist in `PrivacyInfo.xcprivacy` with `<array/>` (empty). All
  user-owned data stays in CloudKit private database.

---

## 2. Location Permission Strings

- [ ] **`NSLocationWhenInUseUsageDescription` is set in `Info.plist` with the mandated copy.**
  Verify: open `TripTracker/Info.plist` → `NSLocationWhenInUseUsageDescription` value
  must match: **"used for nearby places and local trip planning"** (exact string).
  App Review rejects vague permission strings.

- [ ] **`NSLocationAlwaysAndWhenInUseUsageDescription` is NOT present.**
  Verify: search `Info.plist` for `NSLocationAlwaysAndWhenInUseUsageDescription` →
  must not exist. TripTracker uses location only when the app is in the foreground
  (SETT-05). Always-on location permission is not required and must not be requested.

- [ ] **No other location keys are present that are not actively used.**
  Verify: search `Info.plist` for `NSLocation` → only `NSLocationWhenInUseUsageDescription`
  should appear.

---

## 3. No Private API Usage

- [ ] **No private API calls in the app target or extensions.**
  Verify: run a build with the `OTHER_SWIFT_FLAGS = -warn-concurrency` flag and
  address any warnings. Then run:
  ```
  grep -rn "_XCT\|_UIApplication\|performSelector\|valueForKey:" TripTracker/
  ```
  This grep must return no results. App Store review uses automated tools to detect
  private API usage; any hit is an automatic rejection.

- [ ] **No Obj-C runtime API (`NSClassFromString`, `NSSelectorFromString`) in the codebase.**
  Verify: `grep -rn "NSClassFromString\|NSSelectorFromString" TripTracker/` returns nothing.

---

## 4. Share Extension is a Thin Trigger

- [ ] **The Share Extension (`TripTrackerShareExtension`) writes only to App Group `UserDefaults` and calls `completeRequest`.**
  Verify: open `TripTrackerShareExtension/ShareViewController.swift` → the extension
  must not import `SwiftData`, must not instantiate `ModelContainer`, and must not
  perform network requests. It writes the shared URL to App Group UserDefaults
  (key: `pendingImportURL` or equivalent) and exits. See Phase 4 constraint.

- [ ] **The Share Extension does NOT import or link SwiftData.**
  Verify: `TripTrackerShareExtension` target → Build Phases → Link Binary with Libraries
  → SwiftData should not appear. Using SwiftData in an extension before the main app
  initializes the container can corrupt the store.

---

## 5. No API Keys or Secrets Committed

- [ ] **`Secrets.xcconfig` (or equivalent) is listed in `.gitignore`.**
  Verify: `cat .gitignore | grep Secrets` returns a hit. `Secrets.xcconfig` must never
  be committed to the repository.

- [ ] **No literal API keys or tokens appear in tracked files.**
  Verify: `git log --all --diff-filter=A -- "*.xcconfig" "*.plist" "*.json" "*.swift"` →
  inspect any `xcconfig`/`plist` files in history for key-like strings. Also run:
  ```
  grep -rn "sk_live\|api[_-]key\s*=\s*[\"']" TripTracker/ .planning/ docs/
  ```
  This must return nothing.

- [ ] **`GoogleService-Info.plist` (Firebase) is gitignored if present.**
  Verify: if Firebase Crashlytics or Analytics was added, `GoogleService-Info.plist`
  must not be tracked by git. Check with `git ls-files | grep GoogleService`.

---

## 6. CloudKit Schema Deployed to Production (HARD GATE)

- [ ] **CloudKit schema has been deployed from Development to Production.**
  This is a hard gate: TestFlight and App Store builds connect to the Production
  CloudKit environment. If the schema is not promoted, all sync silently fails for users.

  **Follow `docs/LAUNCH-RUNBOOK.md` Section 1 completely before checking this item.**
  Do not check this box until LAUNCH-RUNBOOK.md Section 1 gate status is confirmed.

  How to verify: CloudKit Console → `iCloud.com.lauterstar.TripTracker` → switch to
  Production environment → Schema → Record Types → all six `CD_` types present:
  `CD_SavedPlace`, `CD_NationalPark`, `CD_Trail`, `CD_CompletionRecord`, `CD_TripPlan`,
  `CD_ItineraryItem`.

  Reference: [docs/LAUNCH-RUNBOOK.md](LAUNCH-RUNBOOK.md)

---

## 7. Backup Export/Import Round-Trip (SETT-02, SETT-03)

- [ ] **Export produces a valid `.json` backup file on a fresh install.**
  Verify: install the app, add at least 3 saved places and 1 trip plan, navigate to
  Settings → Backup → Export Backup. Confirm the share sheet / Files picker offers a
  `.json` file. Open the file in a text editor and confirm `schemaVersion` is present
  and all three places appear in the payload.

- [ ] **Import restores correctly on a fresh install.**
  Verify: delete and reinstall the app (fresh state). Navigate to Settings → Backup →
  Restore from Backup. Select the `.json` file exported above. Confirm the import
  summary shows the correct counts (e.g., "3 places, 1 trip"). Confirm the places and
  trip appear in the app.

- [ ] **Duplicate records are skipped on a second import (merge, not overwrite).**
  Verify: import the same backup file a second time. Confirm the summary shows
  "0 new places, 3 skipped duplicates" (or similar). Confirm no duplicate records
  appear in the places list.

---

## 8. Build Settings

- [ ] **Archive scheme is set to "Release."**
  Verify: Xcode → Product → Scheme → Edit Scheme → Archive → Build Configuration =
  Release. DEBUG-only code (SeedGenerator, Developer Settings section) must be absent
  from the uploaded binary.

- [ ] **Development entitlement (`com.apple.developer.icloud-container-environment`) is removed.**
  Verify: open `TripTracker/TripTracker.entitlements` → confirm
  `com.apple.developer.icloud-container-environment` does NOT appear. If it was
  temporarily added for pre-promotion TestFlight testing (see LAUNCH-RUNBOOK.md
  Section 1), it must be removed before the App Store submission build.

---

## Sign-Off

| Item | Verified By | Date |
|------|-------------|------|
| 1. PrivacyInfo.xcprivacy | | |
| 2. Location permission strings | | |
| 3. No private API | | |
| 4. Thin share extension | | |
| 5. No committed secrets | | |
| 6. CloudKit Production schema | | |
| 7. Backup round-trip | | |
| 8. Build settings | | |

---

*Checklist owner: D-13 (App Review pre-flight)*
*References: [docs/LAUNCH-RUNBOOK.md](LAUNCH-RUNBOOK.md), SETT-02, SETT-03, SETT-05*
*Last updated: Phase 6 — Pre-Launch Polish*
