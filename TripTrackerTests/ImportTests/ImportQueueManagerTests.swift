// TDD GREEN — ImportQueueManager is shipped by Plan 01 (this plan).
// These tests exercise the FIFO queue and injectable UserDefaults test isolation pattern.
import Foundation
import Testing
@testable import TripTracker

@MainActor
struct ImportQueueManagerTests {

    private func makeManager() -> ImportQueueManager {
        // Isolated suite per test — never touches "group.lauterstar.TripTracker"
        ImportQueueManager(defaults: UserDefaults(suiteName: UUID().uuidString))
    }

    @Test func emptyQueueReturnsNilOnDequeue() {
        let manager = makeManager()
        #expect(manager.dequeueFirst() == nil)
    }

    @Test func fifoOrderPreserved() {
        let manager = makeManager()
        manager.enqueue(URL(string: "https://first.com")!)
        manager.enqueue(URL(string: "https://second.com")!)
        #expect(manager.dequeueFirst()?.absoluteString == "https://first.com")
        #expect(manager.dequeueFirst()?.absoluteString == "https://second.com")
        #expect(manager.dequeueFirst() == nil)
    }
}
