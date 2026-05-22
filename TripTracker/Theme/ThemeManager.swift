//
//  ThemeManager.swift
//  TripTracker
//
//  Owns user theme choice (preset + light/dark/system mode). Backed by
//  UserDefaults so settings persist across launches. Inject as
//  @State at app root and pass to children via @Bindable / .environment.
//

import SwiftUI
import Observation

@Observable
@MainActor
final class ThemeManager {
    private static let presetKey = "tt.theme.preset"
    private static let modeKey = "tt.theme.mode"

    var preset: ThemePreset {
        didSet { UserDefaults.standard.set(preset.rawValue, forKey: Self.presetKey) }
    }

    var mode: ThemeMode {
        didSet { UserDefaults.standard.set(mode.rawValue, forKey: Self.modeKey) }
    }

    init() {
        let storedPreset = UserDefaults.standard.string(forKey: Self.presetKey)
            .flatMap(ThemePreset.init(rawValue:))
        let storedMode = UserDefaults.standard.string(forKey: Self.modeKey)
            .flatMap(ThemeMode.init(rawValue:))
        self.preset = storedPreset ?? .forest
        self.mode = storedMode ?? .system
    }

    func theme(for systemScheme: ColorScheme) -> Theme {
        Theme.resolve(preset: preset, scheme: resolvedScheme(for: systemScheme))
    }

    func resolvedScheme(for systemScheme: ColorScheme) -> ColorScheme {
        switch mode {
        case .system: systemScheme
        case .light: .light
        case .dark: .dark
        }
    }
}
