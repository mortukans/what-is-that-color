import XCTest

/// Driven while CI records the simulator screen (see ios-ci.yml "Record Fill screen"): the pour at normal speed and
/// with Reduce Motion (forced by the -reduceMotion launch argument).
final class RecordingUITests: XCTestCase {
    private func fill(_ extra: [String]) {
        let app = XCUIApplication()
        app.launchArguments = ["-uitest", "-seed", "-tab", "favorites"] + extra
        app.launch()
        XCTAssertTrue(app.navigationBars["Favorites"].waitForExistence(timeout: 15))
        app.staticTexts["Tomato Red"].firstMatch.tap()
        Thread.sleep(forTimeInterval: 1.5)
        app.buttons["Fill screen"].firstMatch.tap()
        Thread.sleep(forTimeInterval: 2.5)
        app.buttons["Done"].tap()
        Thread.sleep(forTimeInterval: 1)
        app.tabBars.buttons["Palettes"].tap()
        app.staticTexts["Sunday in Riga"].firstMatch.tap()
        Thread.sleep(forTimeInterval: 1.5)
        app.buttons["Fill screen"].firstMatch.tap()
        Thread.sleep(forTimeInterval: 2.5)
        app.swipeLeft(); Thread.sleep(forTimeInterval: 1.2)
        app.swipeLeft(); Thread.sleep(forTimeInterval: 1.5)
    }
    func testFillNormal() { fill([]) }
    func testFillReduceMotion() { fill(["-reduceMotion"]) }
}
