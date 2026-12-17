import XCTest

/// Saves a real simulator screenshot (attachment + file in SCREENSHOT_DIR on CI).
enum Shot {
    static func save(_ app: XCUIApplication, _ name: String) {
        let png = app.screenshot().pngRepresentation
        let attachment = XCTAttachment(data: png, uniformTypeIdentifier: "public.png")
        attachment.name = name
        attachment.lifetime = .keepAlways
        XCTContext.runActivity(named: "shot \(name)") { $0.add(attachment) }
        guard let dir = ProcessInfo.processInfo.environment["SCREENSHOT_DIR"], !dir.isEmpty else { return }
        try? FileManager.default.createDirectory(atPath: dir, withIntermediateDirectories: true)
        try? png.write(to: URL(fileURLWithPath: dir).appendingPathComponent("\(name).png"))
    }
}

/// Walks every screen and saves a screenshot named after the design frames. In the simulator there is no camera:
/// Hold it up returns fixture colours and Point at it shows the bundled café photo.
final class ScreensUITests: XCTestCase {
    override func setUp() { continueAfterFailure = true }

    private func launch(_ extra: [String] = []) -> XCUIApplication {
        let app = XCUIApplication()
        app.launchArguments = ["-uitest", "-seed"] + extra
        app.launch()
        return app
    }
    private func settle(_ s: Double = 1) { Thread.sleep(forTimeInterval: s) }

    func test01_Welcome() {
        let app = launch(["-welcome"])
        XCTAssertTrue(app.buttons["welcome.camera"].waitForExistence(timeout: 15))
        settle()
        Shot.save(app, "01_welcome")
    }

    func test02_HoldItUp() {
        let app = launch(["-scanStyle", "hold"])
        XCTAssertTrue(app.staticTexts["Hold something over the camera"].waitForExistence(timeout: 15))
        settle()
        Shot.save(app, "V2-01_idle")
        app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5)).tap()
        settle(0.5)
        Shot.save(app, "V2-02_hold_still")
        settle(1.0)
        Shot.save(app, "V2-03_lighting_it")
        XCTAssertTrue(app.staticTexts["Hold up the next thing"].waitForExistence(timeout: 10))
        settle(1.6)
        Shot.save(app, "V2-09_result_plum_gray")
        app.buttons["Next"].tap()
        settle(5)
        Shot.save(app, "V2-10_result_signal_red")
        app.buttons["Next"].tap(); settle(5)
        Shot.save(app, "V2-11_result_warm_ivory")
        app.buttons["Next"].tap(); settle(5)
        Shot.save(app, "V2-12_result_long_name")
        app.buttons["Save"].tap(); settle(0.6)
        Shot.save(app, "V2-12b_saved_toast")
        app.buttons["Today’s colors"].tap(); settle(1.2)
        Shot.save(app, "V2-13_today")
    }

    func test03_PointAtIt() {
        let app = launch(["-scanStyle", "point"])
        XCTAssertTrue(app.buttons["Freeze frame"].waitForExistence(timeout: 15))
        settle(1.5)
        Shot.save(app, "02_scan_scene_live")
        app.coordinate(withNormalizedOffset: CGVector(dx: 0.45, dy: 0.62)).tap()
        settle(1)
        Shot.save(app, "02b_scan_spot_live")
        app.buttons["Freeze frame"].tap(); settle(1.5)
        Shot.save(app, "06_spot_inspector_frozen")
        app.buttons["Scene"].tap(); settle(1)
        Shot.save(app, "05_scene_results")
        app.buttons["Crop"].tap(); settle(0.8)
        Shot.save(app, "04_crop")
        app.buttons["Apply"].tap(); settle(1)
        Shot.save(app, "05b_scene_results_cropped")
    }

    func test04_Collections() {
        let app = launch(["-tab", "favorites"])
        XCTAssertTrue(app.navigationBars["Favorites"].waitForExistence(timeout: 15))
        settle()
        Shot.save(app, "08_favorites")
        app.buttons["Select"].tap(); settle(0.5)
        Shot.save(app, "08b_favorites_select")
        app.buttons["Select"].exists ? () : app.buttons["Cancel"].tap()
        app.tabBars.buttons["Palettes"].tap(); settle()
        Shot.save(app, "10_palettes")
        app.staticTexts["Café Window"].firstMatch.tap(); settle()
        Shot.save(app, "11_palette_detail")
        app.buttons["Edit"].tap(); settle()
        Shot.save(app, "12_palette_editor")
        app.swipeUp(); settle(0.5)
        if app.buttons["Enter HEX"].waitForExistence(timeout: 3) { app.buttons["Enter HEX"].tap() } else { app.staticTexts["Enter HEX"].tap() }
        settle()
        Shot.save(app, "13_enter_hex")
    }

    func test05_ToneDetailAndSettings() {
        let app = launch(["-tab", "favorites"])
        XCTAssertTrue(app.navigationBars["Favorites"].waitForExistence(timeout: 15))
        app.staticTexts["Tomato Red"].firstMatch.tap(); settle()
        Shot.save(app, "07_tone_detail")
        app.tabBars.buttons["Scan"].tap(); settle()
        app.buttons["More"].tap(); settle(0.5)
        Shot.save(app, "V2-menu")
        app.buttons["Settings"].tap(); settle()
        Shot.save(app, "18_settings")
        app.buttons["Calibrate with white paper"].tap(); settle()
        Shot.save(app, "V2-calibrate")
    }

    func test06_Export() {
        let app = launch(["-tab", "palettes"])
        XCTAssertTrue(app.navigationBars["Palettes"].waitForExistence(timeout: 15))
        app.staticTexts["Café Window"].firstMatch.tap(); settle()
        app.buttons["Share"].firstMatch.tap(); settle(1.5)
        Shot.save(app, "16_export_card")
    }
}
