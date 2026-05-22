//
//  PlacesView.swift
//  TripTracker
//
//  TODO: temporary placeholder. Replace with saved-places list +
//  filters once SavedPlace persistence lands.
//

import SwiftUI

struct PlacesView: View {
    var body: some View {
        NavigationStack {
            ContentUnavailableView(
                "No saved places yet",
                systemImage: "mappin.slash",
                description: Text("Save your first place to start your adventure database.")
            )
            .navigationTitle("Places")
        }
    }
}

#Preview {
    PlacesView()
}
