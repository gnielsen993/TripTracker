//
//  PlannerView.swift
//  TripTracker
//
//  TODO: temporary placeholder. Replace with TripPlan builder once
//  TripPlan + ItineraryItem models exist.
//

import SwiftUI

struct PlannerView: View {
    var body: some View {
        NavigationStack {
            ContentUnavailableView(
                "No plans yet",
                systemImage: "calendar.badge.plus",
                description: Text("Build a day plan or weekend adventure from your saved places.")
            )
            .navigationTitle("Planner")
        }
    }
}

#Preview {
    PlannerView()
}
