//
//  ClusterAnnotationView.swift
//  TripTracker
//
//  Themed circular count bubble rendered as a MapKit Annotation at low zoom.
//  Used exclusively for cluster Annotations in SavedPlacesMapView (D-05 scoped exception).
//  Individual place pins remain Marker-only at all zoom levels.
//
//  Visual contract (UI-SPEC §ClusterAnnotationView):
//    - Fill:     theme.colors.surface
//    - Ring:     theme.colors.accentMuted, 2pt stroke
//    - Label:    theme.typography.caption, theme.colors.textSecondary
//    - Min size: 36pt diameter
//    - A11y:     accessibilityLabel describes count and action
//

import SwiftUI

struct ClusterAnnotationView: View {

    let count: Int
    let onTap: () -> Void

    @Environment(\.theme) private var theme

    private let minDiameter: CGFloat = 36

    var body: some View {
        Button(action: onTap) {
            ZStack {
                Circle()
                    .fill(theme.colors.surface)
                    .overlay(
                        Circle()
                            .strokeBorder(theme.colors.accentMuted, lineWidth: 2)
                    )
                    .frame(width: diameter, height: diameter)

                Text("\(count)")
                    .font(theme.typography.caption)
                    .foregroundStyle(theme.colors.textSecondary)
            }
        }
        .buttonStyle(.plain)
        .contentShape(Circle())
        .accessibilityLabel("\(count) places in this area. Double tap to zoom in.")
    }

    /// Bubble diameter: min 36pt, grows by 4pt per additional 10 places above 9.
    ///
    /// WR-04: original used integer division — max(0, count-9) / 10 — which truncates
    /// to 0 for counts 10–18, so the bubble stayed at 36pt until count reached 19.
    /// Dividing by 10.0 uses floating-point division and preserves sub-step growth.
    private var diameter: CGFloat {
        let extra = CGFloat(max(0, count - 9)) / 10.0 * 4.0
        return minDiameter + extra
    }
}

#Preview {
    HStack(spacing: 16) {
        ClusterAnnotationView(count: 2, onTap: {})
        ClusterAnnotationView(count: 14, onTap: {})
        ClusterAnnotationView(count: 100, onTap: {})
    }
    .padding()
    .environment(\.theme, Theme.resolve(preset: .forest, scheme: .light))
}
