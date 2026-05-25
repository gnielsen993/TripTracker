// TDD RED — FilterState does not exist yet. Wave 1 ships TripTracker/Core/FilterState.swift to make these pass.
import Testing
@testable import TripTracker

@MainActor
struct FilterStateTests {
    @Test func initialStateHasNoActiveFilters() {
        let state = FilterState()
        #expect(!state.hasActiveFilters)
        #expect(state.showVisited)
        #expect(state.showUnvisited)
    }
    @Test func hasActiveFiltersWhenTypeSelected() {
        let state = FilterState()
        state.selectedTypes.insert(.hike)
        #expect(state.hasActiveFilters)
    }
    @Test func hasActiveFiltersWhenPrioritySelected() {
        let state = FilterState()
        state.selectedPriorities.insert(.high)
        #expect(state.hasActiveFilters)
    }
    @Test func hasActiveFiltersWhenVisitedHidden() {
        let state = FilterState()
        state.showVisited = false
        #expect(state.hasActiveFilters)
    }
    @Test func clearAllResetsToDefaults() {
        let state = FilterState()
        state.selectedTypes.insert(.hike)
        state.showVisited = false
        state.clearAll()
        #expect(!state.hasActiveFilters)
        #expect(state.showVisited)
        #expect(state.showUnvisited)
    }
}
