//
//  ThemePreset.swift
//  TripTracker
//
//  Adventure-vibe palette set. Six presets, light + dark anchors each.
//  Borrows palette ideas from DesignKit; values are local.
//

import SwiftUI

enum ThemePreset: String, CaseIterable, Codable, Sendable, Identifiable {
    case forest
    case navy
    case sand
    case sage
    case stone
    case dusk

    var id: String { rawValue }

    var displayName: String {
        switch self {
        case .forest: "Forest"
        case .navy: "Navy"
        case .sand: "Sand"
        case .sage: "Sage"
        case .stone: "Stone"
        case .dusk: "Dusk"
        }
    }

    var subtitle: String {
        switch self {
        case .forest: "Pine, moss, deep woods"
        case .navy: "Coastal, harbour, dusk sky"
        case .sand: "Canyon, dune, desert sun"
        case .sage: "Coastal trails, calm hike"
        case .stone: "Alpine grey, neutral basecamp"
        case .dusk: "Ember sky, sunset rim"
        }
    }

    func anchors(for scheme: ColorScheme) -> PresetAnchors {
        switch (self, scheme) {
        case (.forest, .dark):
            return PresetAnchors(
                background: Color(hex: "#0F1A12"),
                surface: Color(hex: "#16241A"),
                surfaceElevated: Color(hex: "#1E3023"),
                border: Color(hex: "#2A4030"),
                textPrimary: Color(hex: "#DDE7DE"),
                textSecondary: Color(hex: "#9DB3A1"),
                textTertiary: Color(hex: "#6E8A75"),
                accent: Color(hex: "#6FA773"),
                accentMuted: Color(hex: "#3F6647")
            )
        case (.forest, _):
            return PresetAnchors(
                background: Color(hex: "#F2F4EE"),
                surface: Color(hex: "#FBFBF7"),
                surfaceElevated: Color(hex: "#FFFFFF"),
                border: Color(hex: "#D8DED1"),
                textPrimary: Color(hex: "#1B2A20"),
                textSecondary: Color(hex: "#4F6357"),
                textTertiary: Color(hex: "#7E8E83"),
                accent: Color(hex: "#2F5D3A"),
                accentMuted: Color(hex: "#7AA383")
            )

        case (.navy, .dark):
            return PresetAnchors(
                background: Color(hex: "#0B1320"),
                surface: Color(hex: "#131F33"),
                surfaceElevated: Color(hex: "#1B2A45"),
                border: Color(hex: "#27395A"),
                textPrimary: Color(hex: "#DCE5F0"),
                textSecondary: Color(hex: "#94A6BF"),
                textTertiary: Color(hex: "#647693"),
                accent: Color(hex: "#6E96CC"),
                accentMuted: Color(hex: "#3D5C8A")
            )
        case (.navy, _):
            return PresetAnchors(
                background: Color(hex: "#EEF2F7"),
                surface: Color(hex: "#FAFCFF"),
                surfaceElevated: Color(hex: "#FFFFFF"),
                border: Color(hex: "#D2DBE6"),
                textPrimary: Color(hex: "#0E1A2A"),
                textSecondary: Color(hex: "#445770"),
                textTertiary: Color(hex: "#7B8AA0"),
                accent: Color(hex: "#2A4A7A"),
                accentMuted: Color(hex: "#7493BD")
            )

        case (.sand, .dark):
            return PresetAnchors(
                background: Color(hex: "#1F1810"),
                surface: Color(hex: "#2C2317"),
                surfaceElevated: Color(hex: "#372C1F"),
                border: Color(hex: "#4A3D2C"),
                textPrimary: Color(hex: "#EFE3CB"),
                textSecondary: Color(hex: "#B4A284"),
                textTertiary: Color(hex: "#7F715A"),
                accent: Color(hex: "#DCA85F"),
                accentMuted: Color(hex: "#8C6634")
            )
        case (.sand, _):
            return PresetAnchors(
                background: Color(hex: "#F6EEDB"),
                surface: Color(hex: "#FBF6E9"),
                surfaceElevated: Color(hex: "#FFFCF1"),
                border: Color(hex: "#E2D5B3"),
                textPrimary: Color(hex: "#3A2A12"),
                textSecondary: Color(hex: "#6E5A36"),
                textTertiary: Color(hex: "#9A8862"),
                accent: Color(hex: "#B07A2E"),
                accentMuted: Color(hex: "#D8B57A")
            )

        case (.sage, .dark):
            return PresetAnchors(
                background: Color(hex: "#121A14"),
                surface: Color(hex: "#1B2620"),
                surfaceElevated: Color(hex: "#23332B"),
                border: Color(hex: "#33473A"),
                textPrimary: Color(hex: "#DCE6DD"),
                textSecondary: Color(hex: "#9DB39F"),
                textTertiary: Color(hex: "#6E8472"),
                accent: Color(hex: "#93B391"),
                accentMuted: Color(hex: "#5A7458")
            )
        case (.sage, _):
            return PresetAnchors(
                background: Color(hex: "#E8EFE8"),
                surface: Color(hex: "#F4F8F2"),
                surfaceElevated: Color(hex: "#FFFFFF"),
                border: Color(hex: "#D0DBCD"),
                textPrimary: Color(hex: "#20302A"),
                textSecondary: Color(hex: "#506458"),
                textTertiary: Color(hex: "#7E907F"),
                accent: Color(hex: "#607C5C"),
                accentMuted: Color(hex: "#9DB89A")
            )

        case (.stone, .dark):
            return PresetAnchors(
                background: Color(hex: "#161614"),
                surface: Color(hex: "#21211F"),
                surfaceElevated: Color(hex: "#2C2C29"),
                border: Color(hex: "#3D3D38"),
                textPrimary: Color(hex: "#E1E1DC"),
                textSecondary: Color(hex: "#A6A69F"),
                textTertiary: Color(hex: "#74746E"),
                accent: Color(hex: "#ADADA8"),
                accentMuted: Color(hex: "#6F6F6A")
            )
        case (.stone, _):
            return PresetAnchors(
                background: Color(hex: "#F0EFEB"),
                surface: Color(hex: "#FAFAF7"),
                surfaceElevated: Color(hex: "#FFFFFF"),
                border: Color(hex: "#D8D7D1"),
                textPrimary: Color(hex: "#1F1F1D"),
                textSecondary: Color(hex: "#5A5A56"),
                textTertiary: Color(hex: "#8B8B86"),
                accent: Color(hex: "#4A4A48"),
                accentMuted: Color(hex: "#9C9C97")
            )

        case (.dusk, .dark):
            return PresetAnchors(
                background: Color(hex: "#1A0E0A"),
                surface: Color(hex: "#261612"),
                surfaceElevated: Color(hex: "#33201A"),
                border: Color(hex: "#4A2E26"),
                textPrimary: Color(hex: "#F2DDD4"),
                textSecondary: Color(hex: "#B89A8E"),
                textTertiary: Color(hex: "#8A6E63"),
                accent: Color(hex: "#E08763"),
                accentMuted: Color(hex: "#9A5238")
            )
        case (.dusk, _):
            return PresetAnchors(
                background: Color(hex: "#FBEFE8"),
                surface: Color(hex: "#FFF7F1"),
                surfaceElevated: Color(hex: "#FFFFFF"),
                border: Color(hex: "#EDD3C5"),
                textPrimary: Color(hex: "#3D1A12"),
                textSecondary: Color(hex: "#6F4337"),
                textTertiary: Color(hex: "#A0746A"),
                accent: Color(hex: "#B5503A"),
                accentMuted: Color(hex: "#DD8770")
            )
        }
    }
}

struct PresetAnchors: Sendable {
    let background: Color
    let surface: Color
    let surfaceElevated: Color
    let border: Color
    let textPrimary: Color
    let textSecondary: Color
    let textTertiary: Color
    let accent: Color
    let accentMuted: Color
}
