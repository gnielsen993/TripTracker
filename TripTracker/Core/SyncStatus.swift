//
//  SyncStatus.swift
//  TripTracker
//
//  SyncStatus — driven by CKAccountStatus. nil on SyncStatusManager means no banner shown.
//

import Foundation

/// Represents the CloudKit / iCloud account sync state surfaced to the UI.
/// Not persisted — SyncStatusManager holds a transient SyncStatus? property.
/// nil on SyncStatusManager means no banner is currently shown.
enum SyncStatus: Equatable {
    /// iCloud account absent; show "Sign In" banner (persistent, per D-04).
    case notSignedIn
    /// Account restricted or temporarily unavailable; info banner only (per D-04).
    case iCloudUnavailable
    /// Account just came back online; auto-dismisses after ~2 s (per D-05).
    case synced

    var displayName: String {
        switch self {
        case .notSignedIn:       "Not signed in to iCloud"
        case .iCloudUnavailable: "iCloud unavailable"
        case .synced:            "Synced"
        }
    }
}
