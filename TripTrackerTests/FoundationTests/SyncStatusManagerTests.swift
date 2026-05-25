//
//  SyncStatusManagerTests.swift
//  TripTrackerTests
//
//  TDD RED phase — tests reference SyncStatusManager which does not exist yet.
//  These tests will fail to compile until Plan 02 ships SyncStatusManager.swift.
//

import Foundation
import Testing
@testable import TripTracker

@MainActor
struct SyncStatusManagerTests {

    @Test func initialStatusIsNil() {
        let suite = UserDefaults(suiteName: UUID().uuidString)!
        let manager = SyncStatusManager(defaults: suite)
        #expect(manager.status == nil)
    }

    @Test func appleUserIDStorageAndClear() {
        let suite = UserDefaults(suiteName: UUID().uuidString)!
        let manager = SyncStatusManager(defaults: suite)
        manager.appleUserID = "test.id.abc"
        #expect(manager.appleUserID == "test.id.abc")
        manager.appleUserID = nil
        #expect(manager.appleUserID == nil)
    }

    @Test func startDoesNotCrash() async {
        // Note: CKContainer.accountStatus is not mockable without a wrapper.
        // This test verifies that calling start() does not crash the process.
        // Live account status tests require a real device with a signed-in iCloud account.
        let suite = UserDefaults(suiteName: UUID().uuidString)!
        let manager = SyncStatusManager(defaults: suite)
        await manager.start()
        manager.stop()
        // Reaching here means start() did not crash — the expected behaviour in a
        // test environment where CKContainer returns an error is that status stays nil.
    }
}
