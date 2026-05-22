//
//  SavedPlacesMapView.swift
//  TripTracker
//
//  TODO: temporary placeholder. Replace with MapKit map of saved pins
//  once SavedPlace coordinates exist.
//

import SwiftUI

struct SavedPlacesMapView: View {
    var body: some View {
        NavigationStack {
            ContentUnavailableView(
                "Map",
                systemImage: "map",
                description: Text("Saved places will pin here.")
            )
            .navigationTitle("Map")
        }
    }
}

#Preview {
    SavedPlacesMapView()
}
