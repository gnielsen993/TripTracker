//
//  Theme.swift
//  TripTracker
//
//  Local app-owned theme. App screens read everything from `theme.X`.
//  Never reference `Color.red`, hex literals, or system spacing values
//  in feature views — add a token here instead.
//

import SwiftUI

struct Theme: Sendable {
    let preset: ThemePreset
    let scheme: ColorScheme
    let colors: ThemeColors
    let typography: ThemeTypography
    let spacing: ThemeSpacing
    let radii: ThemeRadii
    let motion: ThemeMotion

    static func resolve(preset: ThemePreset, scheme: ColorScheme) -> Theme {
        let anchors = preset.anchors(for: scheme)
        return Theme(
            preset: preset,
            scheme: scheme,
            colors: ThemeColors(anchors: anchors, scheme: scheme),
            typography: .standard,
            spacing: .standard,
            radii: .standard,
            motion: .standard
        )
    }
}

struct ThemeColors: Sendable {
    let background: Color
    let surface: Color
    let surfaceElevated: Color
    let border: Color
    let textPrimary: Color
    let textSecondary: Color
    let textTertiary: Color
    let accent: Color
    let accentMuted: Color
    let success: Color
    let warning: Color
    let danger: Color

    init(anchors: PresetAnchors, scheme: ColorScheme) {
        self.background = anchors.background
        self.surface = anchors.surface
        self.surfaceElevated = anchors.surfaceElevated
        self.border = anchors.border
        self.textPrimary = anchors.textPrimary
        self.textSecondary = anchors.textSecondary
        self.textTertiary = anchors.textTertiary
        self.accent = anchors.accent
        self.accentMuted = anchors.accentMuted
        switch scheme {
        case .dark:
            self.success = Color(hex: "#6FB585")
            self.warning = Color(hex: "#E0B05C")
            self.danger = Color(hex: "#D9695C")
        default:
            self.success = Color(hex: "#3F8F5C")
            self.warning = Color(hex: "#B5832C")
            self.danger = Color(hex: "#B5392C")
        }
    }
}

struct ThemeTypography: Sendable {
    let largeTitle: Font
    let title: Font
    let headline: Font
    let body: Font
    let callout: Font
    let caption: Font

    static let standard = ThemeTypography(
        largeTitle: .system(.largeTitle, design: .rounded, weight: .bold),
        title: .system(.title2, design: .rounded, weight: .semibold),
        headline: .system(.headline, design: .rounded, weight: .semibold),
        body: .system(.body, design: .rounded),
        callout: .system(.callout, design: .rounded),
        caption: .system(.caption, design: .rounded)
    )
}

struct ThemeSpacing: Sendable {
    let xs: CGFloat
    let s: CGFloat
    let m: CGFloat
    let l: CGFloat
    let xl: CGFloat
    let xxl: CGFloat
    /// Icon size token for small icons (e.g., chip badges, compact rows). Value: 20 pt.
    let iconSmall: CGFloat
    /// Icon size token for large icons (e.g., cluster bubbles, section headers). Value: 48 pt.
    let iconLarge: CGFloat
    /// Branded launch/entry mark size. Mirrored by the native launch storyboard.
    let brandMark: CGFloat
    /// Maximum width for the delayed-start progress treatment.
    let brandProgress: CGFloat

    static let standard = ThemeSpacing(
        xs: 4,
        s: 8,
        m: 12,
        l: 16,
        xl: 24,
        xxl: 32,
        iconSmall: 20,
        iconLarge: 48,
        brandMark: 152,
        brandProgress: 220
    )
}

struct ThemeMotion: Sendable {
    let quick: Double
    let standard: Double
    let entranceSettle: Double
    let entranceReveal: Double
    let entranceInitialScale: CGFloat

    static let standard = ThemeMotion(
        quick: 0.18,
        standard: 0.28,
        entranceSettle: 0.42,
        entranceReveal: 0.32,
        entranceInitialScale: 0.96
    )
}

struct ThemeRadii: Sendable {
    let sm: CGFloat
    let md: CGFloat
    let lg: CGFloat
    let pill: CGFloat

    static let standard = ThemeRadii(sm: 6, md: 12, lg: 18, pill: 999)
}

private struct ThemeKey: EnvironmentKey {
    static let defaultValue: Theme = .resolve(preset: .forest, scheme: .light)
}

extension EnvironmentValues {
    var theme: Theme {
        get { self[ThemeKey.self] }
        set { self[ThemeKey.self] = newValue }
    }
}
