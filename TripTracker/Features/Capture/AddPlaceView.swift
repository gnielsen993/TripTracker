//
//  AddPlaceView.swift
//  TripTracker
//
//  Sheet container for the two-step Add Place flow: search → confirm.
//  Presented as .sheet() from SavedPlacesMapView (D-13).
//  No .presentationDetents — custom-themed sheet per D-14.
//

import SwiftUI
import SwiftData

struct AddPlaceView: View {
    @Environment(\.modelContext) private var modelContext
    @Environment(\.dismiss) private var dismiss
    @Environment(\.theme) private var theme
    @State private var viewModel = AddPlaceViewModel()
    @State private var selectedResult: PlaceLookupResult? = nil
    @State private var viewExistingPlace: SavedPlace? = nil

    var body: some View {
        NavigationStack {
            Group {
                if let result = selectedResult {
                    AddPlaceConfirmView(
                        result: result,
                        viewModel: viewModel,
                        onSave: { dismiss() },
                        onBack: { selectedResult = nil },
                        onViewExisting: { place in viewExistingPlace = place }
                    )
                } else {
                    PlaceSearchView(
                        viewModel: viewModel,
                        onSelect: { result in selectedResult = result }
                    )
                }
            }
            .navigationTitle("Add Place")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                        .tint(theme.colors.accent)
                }
            }
        }
        .background(theme.colors.surface)
        .task {
            viewModel = AddPlaceViewModel(context: modelContext)
        }
        .navigationDestination(item: $viewExistingPlace) { place in
            PlaceDetailView(place: place)
        }
    }
}
