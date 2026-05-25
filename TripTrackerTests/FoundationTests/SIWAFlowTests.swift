//
//  SIWAFlowTests.swift
//  TripTrackerTests
//
//  TDD RED phase — tests reference SyncStatusManager which does not exist yet.
//  These tests will fail to compile until Plan 02 ships SyncStatusManager.swift.
//
//  Sign-out data contract per D-02:
//  - Setting appleUserID = nil clears the stored Apple User ID
//  - Sign-out does not alter SyncStatusManager.status
//

import Foundation
import Testing
@testable import TripTracker

@MainActor
struct SIWAFlowTests {

    @Test func signOutClearsUserID() {
        let suite = UserDefaults(suiteName: UUID().uuidString)!
        let manager = SyncStatusManager(defaults: suite)
        manager.appleUserID = "test.user.id.123"
        #expect(manager.appleUserID == "test.user.id.123")
        manager.appleUserID = nil
        #expect(manager.appleUserID == nil)
    }

    @Test func signOutPreservesNoOtherState() {
        // D-02: sign-out only clears Apple User ID; no SwiftData records touched.
        // This test verifies the manager's own contract only.
        let suite = UserDefaults(suiteName: UUID().uuidString)!
        let manager = SyncStatusManager(defaults: suite)
        manager.appleUserID = "abc"
        manager.appleUserID = nil
        #expect(manager.status == nil)  // sign-out does not change sync status
    }

    @Test func signedInStateReflectsStoredUserID() {
        let suite = UserDefaults(suiteName: UUID().uuidString)!
        let manager = SyncStatusManager(defaults: suite)
        // Default state: no stored user ID
        #expect(manager.appleUserID == nil)
        // Simulate sign-in
        manager.appleUserID = "x"
        #expect(manager.appleUserID != nil)
        // Simulate sign-out
        manager.appleUserID = nil
        #expect(manager.appleUserID == nil)
    }
}
