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

    /// Shutter in Scene, then in Spot, then a photo-free retake: the capture reveal at full speed.
    func testCaptureReveal() {
        let app = XCUIApplication()
        app.launchArguments = ["-uitest", "-seed", "-captureEffect"]
        app.launch()
        XCTAssertTrue(app.buttons["Freeze frame"].waitForExistence(timeout: 15))
        Thread.sleep(forTimeInterval: 2)
        app.buttons["Freeze frame"].tap(); Thread.sleep(forTimeInterval: 3.5)
        app.buttons["Retake"].tap(); Thread.sleep(forTimeInterval: 2)
        app.coordinate(withNormalizedOffset: CGVector(dx: 0.45, dy: 0.62)).tap(); Thread.sleep(forTimeInterval: 1.5)
        app.buttons["Freeze frame"].tap(); Thread.sleep(forTimeInterval: 3.5)
    }
    func testFillReduceMotion() { fill(["-reduceMotion"]) }
}
