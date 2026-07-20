//
//  TripTrackerUITests.swift
//  TripTrackerUITests
//
//  Created by Gabriel Nielsen on 5/12/26.
//

import XCTest

final class TripTrackerUITests: XCTestCase {

    override func setUpWithError() throws {
        // Put setup code here. This method is called before the invocation of each test method in the class.

        // In UI tests it is usually best to stop immediately when a failure occurs.
        continueAfterFailure = false

        // In UI tests it’s important to set the initial state - such as interface orientation - required for your tests before they run. The setUp method is a good place to do this.
    }

    override func tearDownWithError() throws {
        // Put teardown code here. This method is called after the invocation of each test method in the class.
    }

    @MainActor
    func testFirstRunWelcomeLeadsIntoAddPlace() throws {
        let app = XCUIApplication()
        app.launchArguments.append("-ui-testing-present-onboarding")
        app.launch()

        XCTAssertTrue(app.staticTexts["Save what calls you"].waitForExistence(timeout: 5))

        app.buttons["Continue"].tap()
        XCTAssertTrue(app.staticTexts["Turn pins into a real plan"].waitForExistence(timeout: 2))

        app.buttons["Continue"].tap()
        XCTAssertTrue(app.staticTexts["Remember where you've been"].waitForExistence(timeout: 2))

        app.buttons["Save my first place"].tap()
        XCTAssertTrue(app.navigationBars["Add Place"].waitForExistence(timeout: 3))
    }

    @MainActor
    func testDelayedStartupShowsSubtleProgressThenReturningMap() throws {
        let app = XCUIApplication()
        app.launchArguments += [
            "-ui-testing-complete-onboarding",
            // XCTest attaches after launch, so keep the deterministic test-only
            // startup task active long enough to observe both entry states.
            "-ui-testing-startup-delay=5"
        ]
        app.launch()

        XCTAssertTrue(app.otherElements["triptracker-brand-entry"].waitForExistence(timeout: 3))
        XCTAssertTrue(app.progressIndicators["Preparing your atlas"].waitForExistence(timeout: 2))
        XCTAssertTrue(app.tabBars.buttons["Map"].waitForExistence(timeout: 7))
    }

    @MainActor
    func testStartupFailureRetriesIntoMainInterface() throws {
        let app = XCUIApplication()
        app.launchArguments += [
            "-ui-testing-complete-onboarding",
            "-ui-testing-startup-failure"
        ]
        app.launch()

        XCTAssertTrue(app.staticTexts["TripTracker couldn't finish starting"].waitForExistence(timeout: 3))
        app.buttons["Try Again"].tap()
        XCTAssertTrue(app.tabBars.buttons["Map"].waitForExistence(timeout: 4))
    }

    @MainActor
    func testLaunchPerformance() throws {
        // This measures how long it takes to launch your application.
        measure(metrics: [XCTApplicationLaunchMetric()]) {
            XCUIApplication().launch()
        }
    }
}
