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
/// the scanner shows the bundled café photo instead of the live feed.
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

    func test03_PointAtIt() {
        let app = launch()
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
        app.buttons["Spot"].tap(); settle(0.6)
        app.buttons["Zoom in"].tap(); settle(0.8)
        Shot.save(app, "06b_spot_zoomed")
        app.buttons["Scene"].tap(); app.buttons["Reset"].tap(); settle(0.8)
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
        let mid = app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.6))
        mid.press(forDuration: 0.1, thenDragTo: app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.47)), withVelocity: .slow, thenHoldForDuration: 0.6)
        settle()
        Shot.save(app, "07s_tone_detail_store")
        app.swipeUp(); app.swipeUp(); settle()
        Shot.save(app, "07z_tone_detail_bottom")
        app.tabBars.buttons["Scan"].tap(); settle()
        app.buttons["Settings"].tap(); settle()
        Shot.save(app, "18_settings")
        app.swipeUp(); app.swipeUp(); app.swipeUp(); settle()
        Shot.save(app, "18z_settings_bottom")
    }

    func test06b_SundayInRiga() {
        let app = launch(["-tab", "palettes"])
        XCTAssertTrue(app.navigationBars["Palettes"].waitForExistence(timeout: 15))
        app.staticTexts["Sunday in Riga"].firstMatch.tap(); settle(1.5)
        Shot.save(app, "11b_palette_detail_sunday_in_riga")
        app.swipeUp(); app.swipeUp(); settle()
        Shot.save(app, "11bz_palette_detail_bottom")
    }

    func test06_Export() {
        let app = launch(["-tab", "palettes"])
        XCTAssertTrue(app.navigationBars["Palettes"].waitForExistence(timeout: 15))
        app.staticTexts["Café Window"].firstMatch.tap(); settle()
        app.buttons["Share"].firstMatch.tap(); settle(1.5)
        Shot.save(app, "16_export_card")
    }

    // MARK: Round 3 asks

    func test07_FillScreen() {
        let app = launch(["-tab", "favorites"])
        XCTAssertTrue(app.navigationBars["Favorites"].waitForExistence(timeout: 15))
        app.staticTexts["Tomato Red"].firstMatch.tap(); settle()
        app.buttons["Fill screen"].firstMatch.tap(); settle(0.45)
        Shot.save(app, "19a_fill_screen_pour")
        settle(1.2)
        Shot.save(app, "19b_fill_screen_tone")
        app.buttons["Done"].tap(); settle()
        app.tabBars.buttons["Palettes"].tap(); settle()
        app.staticTexts["Sunday in Riga"].firstMatch.tap(); settle()
        let chip = app.buttons["Fill screen"].firstMatch
        XCTAssertTrue(chip.waitForExistence(timeout: 5))
        chip.tap(); settle(1.6)
        Shot.save(app, "19c_fill_screen_palette")
        app.swipeLeft(); settle(1)
        Shot.save(app, "19d_fill_screen_palette_next")
    }

    func test08_CameraStates() {
        var app = launch(["-cameraState", "notDetermined"])
        settle(2)
        Shot.save(app, "02c_camera_not_asked")
        app.terminate()
        app = launch(["-cameraState", "denied"])
        settle(2)
        Shot.save(app, "02d_camera_denied")
    }

    func test09_DarkMode() {
        let app = launch(["-appearance", "dark", "-tab", "favorites"])
        XCTAssertTrue(app.navigationBars["Favorites"].waitForExistence(timeout: 15))
        settle(); Shot.save(app, "dark_08_favorites")
        app.staticTexts["Tomato Red"].firstMatch.tap(); settle()
        Shot.save(app, "dark_07_tone_detail")
        app.swipeUp(); app.swipeUp(); settle()
        Shot.save(app, "dark_07z_tone_detail_bottom")
        app.tabBars.buttons["Palettes"].tap(); settle()
        Shot.save(app, "dark_10_palettes")
        app.tabBars.buttons["Scan"].tap(); settle(1.5)
        app.buttons["Freeze frame"].tap(); settle(1.5)
        Shot.save(app, "dark_05_scene_results")
    }

    /// The capture reveal: the read colour pours down, shows its code, then lifts away to the results.
    func test11_CaptureReveal() {
        let app = launch(["-captureEffect"])
        XCTAssertTrue(app.buttons["Freeze frame"].waitForExistence(timeout: 15))
        settle(1.5)
        app.buttons["Freeze frame"].tap()
        Thread.sleep(forTimeInterval: 0.35); Shot.save(app, "11a_capture_pour")
        Thread.sleep(forTimeInterval: 0.75); Shot.save(app, "11b_capture_code")
        settle(2)
        XCTAssertTrue(app.buttons["Save palette"].waitForExistence(timeout: 5))
        Shot.save(app, "11c_capture_results")
        // Spot mode, and a tap skips the reveal.
        app.buttons["Retake"].tap(); settle(1.5)
        app.coordinate(withNormalizedOffset: CGVector(dx: 0.45, dy: 0.62)).tap(); settle(1)
        app.buttons["Freeze frame"].tap()
        Thread.sleep(forTimeInterval: 1.1); Shot.save(app, "11d_capture_spot_code")
        app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.4)).tap(); settle(1)
        Shot.save(app, "11e_capture_skipped")
        app.coordinate(withNormalizedOffset: CGVector(dx: 0.4, dy: 0.18)).tap(); settle(1)
        Shot.save(app, "11f_spot_near_top")
        // One tap on Retake while the colour is up goes straight back to the live camera.
        app.buttons["Retake"].tap(); settle(1.5)
        app.buttons["Freeze frame"].tap()
        app.coordinate(withNormalizedOffset: CGVector(dx: 0.11, dy: 0.105)).tap()
        XCTAssertTrue(app.buttons["Freeze frame"].waitForExistence(timeout: 5))
    }

    func test10_LargestText() {
        let app = launch(["-UIPreferredContentSizeCategoryName", "UICTContentSizeCategoryAccessibilityXXXL", "-tab", "favorites"])
        XCTAssertTrue(app.navigationBars["Favorites"].waitForExistence(timeout: 15))
        settle(); Shot.save(app, "ax_08_favorites")
        app.tabBars.buttons["Scan"].tap(); settle(1.5)
        Shot.save(app, "ax_02_scan_live")
        app.buttons["Freeze frame"].tap(); settle(1.5)
        Shot.save(app, "ax_05_scene_results")
        // Scroll the results panel until "Pick a detail" is fully on screen (not a single fixed drag).
        let pick = app.buttons["Pick a detail"].firstMatch
        for _ in 0..<8 {
            if pick.exists && pick.isHittable && pick.frame.maxY <= app.frame.maxY - 34 { break }
            app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.88)).press(forDuration: 0.05, thenDragTo: app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.72)))
            settle(0.5)
        }
        XCTAssertTrue(pick.isHittable, "Pick a detail reachable at AX5")
        settle()
        Shot.save(app, "ax_05z_scene_results_bottom")
    }
}
