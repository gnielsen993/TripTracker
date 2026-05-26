//
//  TrackingView.swift
//  TripTracker
//
//  Root screen for the Tracking tab. Wave 1 placeholder — ZStack shell is
//  intentionally minimal so Plan 03-06 can drop in TrackingMapView + BottomSheetView
//  without restructuring the layout.
//
//  Layer structure (matches UI-SPEC §1):
//    Layer 0 (bottom): Full-bleed background / globe (TrackingMapView added in 03-06)
//    Layer 1 (top):    Bottom sheet / placeholder (BottomSheetView added in 03-06)
//
//  Navigation bar: hidden — matches SavedPlacesMapView (MAP tab pattern).
//

import SwiftUI

struct TrackingView: View {
    @Environment(\.theme) private var theme

    var body: some View {
        ZStack(alignment: .bottom) {
            // Layer 0: Full-bleed background — replaced by TrackingMapView in 03-06
            theme.colors.background
                .ignoresSafeArea()

            // Layer 1: Placeholder — replaced by BottomSheetView in 03-06
            ContentUnavailableView(
                "Adventure Tracking",
                systemImage: "globe.americas.fill",
                description: Text("Your visited map is coming together.")
            )
        }
        .toolbarVisibility(.hidden, for: .navigationBar)
    }
}

#Preview {
    TrackingView()
        .environment(\.theme, Theme.resolve(preset: .forest, scheme: .light))
}
