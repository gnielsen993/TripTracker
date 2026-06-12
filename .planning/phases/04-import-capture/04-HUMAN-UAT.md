---
status: partial
phase: 04-import-capture
source: [04-VERIFICATION.md]
started: 2026-06-11T21:20:00Z
updated: 2026-06-11T21:20:00Z
---

## Current Test

[awaiting human testing]

## Tests

### 1. Share Extension appears in the iOS share sheet for a web URL
expected: In Safari, tap Share on any URL → "TripTracker" is listed; tapping it dismisses the sheet immediately with no UI shown by the extension.
result: [pending]

### 2. Foregrounding after a share opens ImportConfirmView immediately with a loading indicator (D-01/D-03)
expected: After tapping TripTracker in the share sheet and switching to the app, the confirm sheet appears at once showing a ProgressView, then fills in the extracted candidate.
result: [pending]

### 3. Assumption A1 — real TikTok travel URLs yield a plausible name and a medium/high confidence badge
expected: For 3 real TikTok travel URLs, at least one reaches medium/high; the confidence pill renders high=green / medium=amber / low=orange.
result: [pending]

### 4. URL-path duplicate warning fires for an import within ~500m of an existing pin (IMPORT-07, URL flow)
expected: Sharing a URL whose extracted coordinate is near an existing saved place shows the inline duplicate warning before save.
result: [pending]

## Summary

total: 4
passed: 0
issues: 0
pending: 4
skipped: 0
blocked: 0

## Gaps
