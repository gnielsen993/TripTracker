# TripTracker Launch Runbook

This runbook covers the three manual production gates that must be completed before any
TestFlight or App Store submission:

1. CloudKit Dev→Prod schema promotion (HARD GATE)
2. 2-device iCloud sync test
3. 500+ pin performance profiling

Complete each section in order. Do not archive and upload until Section 1 is confirmed.

---

## Section 1: CloudKit Dev→Prod Schema Promotion (HARD GATE)

### Critical Warnings

> **HARD GATE: Records do NOT transfer from Development to Production.**
> Any data saved during Xcode development runs lives in the Development CloudKit environment
> and is permanently separate from Production. Do not expect dev test data to appear after
> promotion — users start fresh in Production.

> **TestFlight and App Store builds default to the Production CloudKit environment.**
> If you upload a build before promoting the schema, CloudKit sync will silently fail for
> all TestFlight testers and App Store users. There will be no crash — records will just
> disappear on sync. This is the most common CloudKit launch error.

### Promotion Steps

1. **Finish all schema changes in Development first.**
   Run the app in Xcode (device or simulator) at least once after any SwiftData model
   change so CloudKit JIT (just-in-time) schema creation has written all record types to
   the Development environment. You must see a successful app launch with CloudKit sync
   active before proceeding.

2. **Open CloudKit Console.**
   Navigate to `https://icloud.developer.apple.com` → sign in with your Apple Developer
   account → CloudKit Console.

3. **Select the TripTracker container.**
   In the container selector, choose:
   ```
   iCloud.com.lauterstar.TripTracker
   ```

4. **Select the Development environment.**
   Use the environment switcher in the top-left area of the console. Confirm the label
   reads "Development" before proceeding.

5. **Verify all six record types are present.**
   Navigate to Schema → Record Types. Confirm every one of the following appears
   (SwiftData prefixes all managed record types with `CD_`):

   - [ ] `CD_SavedPlace`
   - [ ] `CD_NationalPark`
   - [ ] `CD_Trail`
   - [ ] `CD_CompletionRecord`
   - [ ] `CD_TripPlan`
   - [ ] `CD_ItineraryItem`

   If any record type is missing, run the app in Xcode again, wait for the sync
   handshake to complete, and refresh the console before continuing.

6. **Click "Deploy Schema Changes to Production."**
   This button appears in the upper-right area of the Schema section. It only appears
   when there are Development schema changes not yet deployed to Production.

7. **Confirm the deployment.**
   A dialog lists the record types that will be added to Production. Verify the list
   matches the six `CD_` record types above, then confirm.

8. **Switch to Production environment and verify.**
   Use the environment switcher to select "Production". Navigate to Schema → Record Types
   again and confirm all six `CD_` record types are present.

   - [ ] All six `CD_` record types present in Production environment

   Only after this checkbox is satisfied may you proceed to archive and upload the build.

### Optional: Route a TestFlight Build to Development

If you need a TestFlight build to connect to the Development CloudKit environment (for
internal testing before the schema is promoted), add the following entitlement:

```xml
<!-- TripTracker.entitlements — DEVELOPMENT ONLY -->
<key>com.apple.developer.icloud-container-environment</key>
<array>
    <string>Development</string>
</array>
```

**REMOVE this entitlement before creating the App Store submission build.**
If this entitlement is present in a production build, App Store users will be routed to
the Development environment instead of Production and will not see each other's data.

### Gate Status

- [ ] Section 1 complete — CloudKit schema deployed to Production and verified

---

## Section 2: 2-Device iCloud Sync Test

Perform this test with two physical devices signed into the same Apple ID on stable Wi-Fi.
A simulator cannot be used as one of the devices (simulators share a sandbox, not the
real iCloud private database).

### Prerequisites

- Both devices running the same build (TestFlight recommended; a development build with
  the Production entitlement also works after Section 1 is complete)
- Both devices signed into the same Apple ID
- Both devices on stable Wi-Fi (not cellular — LTE sync latency is longer and variable)
- The TripTracker app is foregrounded on both devices during the test

### Sync Test Procedure

**Direction A→B (Device A saves, Device B receives):**

1. On **Device A**: open the app and save one new place with a recognizable name
   (e.g., "Sync Test Place 001"). Note the exact name for verification.
2. Wait **≤ 30 seconds** on stable Wi-Fi.
3. On **Device B**: verify the new place appears without any manual refresh.
   - [ ] Place appears on Device B within 30 seconds

4. On **Device A**: edit the place name (e.g., change to "Sync Test Place 001 — edited").
5. Wait **≤ 30 seconds** on stable Wi-Fi.
6. On **Device B**: verify the edited name appears.
   - [ ] Edit propagates to Device B within 30 seconds

7. On **Device A**: delete the place.
8. Wait **≤ 30 seconds** on stable Wi-Fi.
9. On **Device B**: verify the place no longer appears.
   - [ ] Deletion propagates to Device B within 30 seconds

**Direction B→A (Device B saves, Device A receives):**

10. On **Device B**: save one new place (e.g., "Sync Test Place 002").
11. Wait **≤ 30 seconds** on stable Wi-Fi.
12. On **Device A**: verify the new place appears.
    - [ ] Place appears on Device A within 30 seconds

### Troubleshooting

- If sync does not appear within 30 seconds on Wi-Fi, wait up to 2 minutes — CloudKit
  sync can be delayed if the iCloud account is initializing or if network conditions
  are poor. Longer delays indicate a sync issue to investigate.
- Confirm the app has CloudKit sync active: Settings app → [your name] → iCloud →
  TripTracker should be toggled on.
- Ensure the archive was built against the Production entitlement (no Development
  override — see Section 1 optional note).

### Gate Status

- [ ] Section 2 complete — 2-device sync verified in both directions

---

## Section 3: 500+ Pin Performance Profiling

This section verifies that the places map renders smoothly at 60fps under a realistic
large-data load. The test uses a DEBUG-only seed generator (added in Phase 6 plan 06-04)
that creates 500+ synthetic `SavedPlace` records without requiring real user data.

> **Note:** Rendering is `Marker`-only (no custom SwiftUI `Annotation` views) — this is
> the established Phase 2 performance guard (MAP-08). The seed test verifies the guard
> holds under load; it is not expected to require a code change.

### Prerequisites

- Xcode DEBUG build (the seed generator is gated with `#if DEBUG` and is absent from
  release builds)
- A physical device running iOS 26 or later (simulator profiling does not reflect real
  GPU/CPU load)
- Instruments installed (ships with Xcode)

### Seeding 500+ Places

1. Build and run the app in the **Debug** scheme on a physical device.
2. In the app, navigate to Settings → Developer (this section is hidden in release builds).
3. Tap **"Seed 500 Places"** (the DEBUG entry point provided by `SeedGenerator`).
4. Wait for the seed operation to complete. The button should confirm success.
   - [ ] 500+ synthetic places loaded successfully

### Performance Observation (on-device)

5. Navigate to the Places map tab. All 500+ pinned places should appear as system
   `Marker` pins on the map.
6. Scroll and zoom the map continuously for at least 30 seconds, covering both
   high-density regions (where many synthetic places are clustered) and low-density
   regions.
7. Observe rendering quality:
   - [ ] Map renders without visible frame drops or stuttering
   - [ ] Scrolling and zooming feel responsive (no more than brief hitches)
   - [ ] No lag when re-entering the map view after backgrounding the app

### Performance Profiling with Instruments (optional but recommended)

8. In Xcode, choose Product → Profile (or Cmd+I) to launch Instruments.
9. Select the **Core Animation** template.
10. Run the same scroll-and-zoom scenario as above.
11. Observe the FPS counter in the Core Animation track.
    - [ ] FPS stays at or above 55fps for the majority of the scroll-and-zoom sequence
    - [ ] No frame takes longer than 33ms (2x frame budget)

### Cleanup

After profiling, the synthetic seed data can be cleared by:
- Deleting the app from the device and reinstalling, or
- Using the Settings → Developer → "Clear Seed Data" action (if provided by `SeedGenerator`)

Do not ship seed data to TestFlight users. The `#if DEBUG` gate ensures the seed
generator code is excluded from release builds entirely, but confirm the archive
build scheme is set to "Release" before uploading.

### Gate Status

- [ ] Section 3 complete — 500+ pins render at 60fps confirmed on physical device

---

## Final Pre-Submission Checklist

Before uploading the archive to App Store Connect:

- [ ] Section 1: CloudKit schema deployed to Production and verified
- [ ] Section 2: 2-device sync verified in both directions (≤30s on Wi-Fi)
- [ ] Section 3: 500+ pin map renders smoothly on physical device
- [ ] Development entitlement (`com.apple.developer.icloud-container-environment`) removed
- [ ] Archive built with Release scheme (DEBUG seed generator excluded)
- [ ] APP-REVIEW-CHECKLIST.md all items checked (see `docs/APP-REVIEW-CHECKLIST.md`)

---

*Runbook owner: D-11 (CloudKit promotion), D-12 (seed generator / profiling)*
*Last updated: Phase 6 — Pre-Launch Polish*
