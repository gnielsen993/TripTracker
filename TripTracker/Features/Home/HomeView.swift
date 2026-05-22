//
//  HomeView.swift
//  TripTracker
//
//  TODO: temporary placeholder. Replace with quick-actions surface
//  (Save place, Plan adventure) once Capture + Planner exist.
//

import SwiftUI

struct HomeView: View {
    var body: some View {
        NavigationStack {
            ContentUnavailableView(
                "Home",
                systemImage: "house",
                description: Text("Quick actions will live here.")
            )
            .navigationTitle("TripTracker")
        }
    }
}

#Preview {
    HomeView()
}
