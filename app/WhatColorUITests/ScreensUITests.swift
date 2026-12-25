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
        // One tap on Retake while the colour is up goes straight back to the live camera.
        app.buttons["Retake"].tap(); settle(1.5)
        app.buttons["Freeze frame"].tap()
        app.coordinate(withNormalizedOffset: CGVector(dx: 0.11, dy: 0.105)).tap()
        XCTAssertTrue(app.buttons["Freeze frame"].waitForExistence(timeout: 5))
    }

    /// Retake at every stage of the pour, also while it lifts away: one tap is enough, and so is the next one.
    func test21_RetakeAtAnyMomentOfThePour() {
        let app = launch(["-captureEffect"])
        let shutter = app.buttons["Freeze frame"]
        XCTAssertTrue(shutter.waitForExistence(timeout: 15)); settle()
        for delay in [0, 0.4, 0.8, 1.1, 1.4, 1.7, 2.0] {
            shutter.tap()
            Thread.sleep(forTimeInterval: delay)
            app.coordinate(withNormalizedOffset: CGVector(dx: 0.11, dy: 0.105)).tap()
            XCTAssertTrue(shutter.waitForExistence(timeout: 3), "Retake after \(delay) s")
        }
        app.tabBars.buttons["Favorites"].tap()                 // the very first tap after Retake
        XCTAssertTrue(app.navigationBars["Favorites"].waitForExistence(timeout: 3))
    }

    /// A photo that arrives after the person moved on must not cover the other tab with the pour.
    func test22_LatePhotoDoesNotPourOverAnotherTab() {
        let app = launch(["-openPhoto", "red", "-photoDelay", "8", "-captureEffect"])
        XCTAssertTrue(app.buttons["Freeze frame"].waitForExistence(timeout: 15))
        app.tabBars.buttons["Favorites"].tap()
        XCTAssertTrue(app.navigationBars["Favorites"].waitForExistence(timeout: 5))
        let pour = app.descendants(matching: .any).matching(NSPredicate(format: "label BEGINSWITH 'Main color in photo'")).firstMatch
        XCTAssertFalse(pour.waitForExistence(timeout: 11))
        Shot.save(app, "27_late_photo_other_tab")
        app.tabBars.buttons["Scan"].tap()
        Shot.save(app, "27b_late_photo_on_return")
        XCTAssertTrue(app.buttons["Back to camera"].waitForExistence(timeout: 5), "the photo is there on return")
    }

    /// Touching the text of an error screen is not a color reading.
    func test23_TouchingTheErrorScreenReadsNothing() {
        let app = launch(["-openPhoto", "broken"])
        let text = app.staticTexts["Couldn’t open this photo"]
        XCTAssertTrue(text.waitForExistence(timeout: 15)); settle()
        text.tap(); settle()
        Shot.save(app, "28_error_touched")
        app.buttons["Back to camera"].tap(); settle()
        XCTAssertTrue(app.buttons["Scene"].isSelected)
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

    // MARK: 1.0.2

    /// The scanner's area on this phone (the picture element reports its whole container).
    private func area(_ app: XCUIApplication) -> CGRect { app.images["Frozen frame"].firstMatch.frame }
    /// A point of the frozen café picture (0…1 across and down) before anything is touched: it fills the space between
    /// the top bar and the 330 pt sheet, or fits the space above the crop buttons.
    private func onPhoto(_ app: XCUIApplication, _ x: Double, _ y: Double, cropping: Bool = false) -> XCUICoordinate {
        let a = area(app), iw = 1179.0, ih = 2556.0, free = a.height - (cropping ? 96 : 330) + 28 - 96
        let s = cropping ? min(a.width / iw, free / ih) : max(a.width / iw, free / ih)
        let f = CGRect(x: a.midX - iw * s / 2, y: a.minY + 96 + free / 2 - ih * s / 2, width: iw * s, height: ih * s)
        return app.coordinate(withNormalizedOffset: .zero).withOffset(CGVector(dx: f.minX + f.width * x, dy: f.minY + f.height * y))
    }
    /// The colour code shown in the results sheet.
    private func readHex(_ app: XCUIApplication) -> (r: Int, g: Int, b: Int)? {
        let e = app.buttons.matching(NSPredicate(format: "label CONTAINS '#' AND label CONTAINS 'px sample'")).firstMatch
        guard e.waitForExistence(timeout: 5), let i = e.label.firstIndex(of: "#") else { return nil }
        guard let v = Int(e.label[e.label.index(after: i)...].prefix(6), radix: 16) else { return nil }
        return (v >> 16, v >> 8 & 255, v & 255)
    }

    func test12_SpotAtTheTopEdge() throws {
        let app = launch()
        XCTAssertTrue(app.buttons["Freeze frame"].waitForExistence(timeout: 15)); settle()
        app.buttons["Freeze frame"].tap(); settle(1.5)
        let a = area(app)
        for _ in 0..<8 {                                       // each tap brings the tapped point to the middle
            app.coordinate(withNormalizedOffset: .zero).withOffset(CGVector(dx: a.minX + a.width * 0.65, dy: a.minY + 135)).tap(); settle(0.7)
        }
        Shot.save(app, "20_spot_top_edge")
        let c = try XCTUnwrap(readHex(app))                    // 39 pt below the picture's top edge: the blue window
        XCTAssertGreaterThan(c.b - c.r, 30, "read \(c)")
    }

    /// A finger never lands perfectly still: the colour read must be the one that was touched.
    func test13_WobblyTouchReadsTheTouchedSpot() throws {
        let app = launch()
        XCTAssertTrue(app.buttons["Freeze frame"].waitForExistence(timeout: 15)); settle()
        app.buttons["Freeze frame"].tap(); settle(1.5)
        let handle = onPhoto(app, 0.865, 0.6)                  // the cup's thin red handle, pale table all around
        handle.press(forDuration: 0.2, thenDragTo: handle.withOffset(CGVector(dx: 0, dy: 4)), withVelocity: .slow, thenHoldForDuration: 0.3)
        settle()
        Shot.save(app, "21_wobbly_touch")
        let c = try XCTUnwrap(readHex(app))
        XCTAssertGreaterThan(c.r - c.g, 60, "read \(c), expected the red handle")
    }

    func test14_PinchKeepsModeAndZoom() {
        let app = launch()
        XCTAssertTrue(app.buttons["Freeze frame"].waitForExistence(timeout: 15)); settle()
        app.buttons["Freeze frame"].tap(); settle(1.5)
        let zoomIn = app.buttons["Zoom in"]                    // off at the 4× limit
        app.pinch(withScale: 1.6, velocity: 1); settle()
        Shot.save(app, "22a_pinched_once")
        XCTAssertTrue(zoomIn.isEnabled); XCTAssertTrue(app.buttons["Zoom out"].isEnabled)
        for _ in 0..<4 { app.pinch(withScale: 1.6, velocity: 1); settle(0.5) }
        XCTAssertFalse(zoomIn.isEnabled, "each pinch goes on from the last, so five reach the limit")
        XCTAssertTrue(app.buttons["Save palette"].exists, "a pinch must not switch Scene to Spot")
        Shot.save(app, "22_pinched_twice")
    }

    func test15_CropMovesAndMatchesTheFrontCamera() {
        let app = launch()
        XCTAssertTrue(app.buttons["Freeze frame"].waitForExistence(timeout: 15)); settle()
        app.buttons["Switch camera"].tap(); settle()
        app.buttons["Freeze frame"].tap(); settle(1.5)
        app.buttons["Crop"].tap(); settle()
        onPhoto(app, 0.5, 0.45, cropping: true).press(forDuration: 0.1, thenDragTo: onPhoto(app, 0.5, 0.65, cropping: true), withVelocity: .slow, thenHoldForDuration: 0.2); settle(0.5)
        Shot.save(app, "23a_crop_moved_down")                  // was 30–70 %, now 50–90 %
        // Tighten around the cup's handle, which the front camera shows on the left.
        onPhoto(app, 0.9, 0.5, cropping: true).press(forDuration: 0.1, thenDragTo: onPhoto(app, 0.19, 0.56, cropping: true), withVelocity: .slow, thenHoldForDuration: 0.2)
        onPhoto(app, 0.1, 0.9, cropping: true).press(forDuration: 0.1, thenDragTo: onPhoto(app, 0.095, 0.64, cropping: true), withVelocity: .slow, thenHoldForDuration: 0.2)
        settle(0.5); Shot.save(app, "23b_crop_front_handle")
        app.buttons["Apply"].tap(); settle()
        Shot.save(app, "23c_crop_front_result")
        XCTAssertTrue(app.descendants(matching: .any).matching(NSPredicate(format: "label MATCHES[c] %@", ".*\\bred\\b.*")).firstMatch.exists, "the red handle inside the box is found")
    }

    func test16_PhotoHasAWayBack() {
        var app = launch(["-openPhoto", "cafe"])
        XCTAssertTrue(app.buttons["Back to camera"].waitForExistence(timeout: 15)); settle()
        Shot.save(app, "24a_photo")
        app.buttons["Back to camera"].tap()
        XCTAssertTrue(app.buttons["Freeze frame"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.tabBars.buttons["Favorites"].isHittable)
        app.terminate()
        app = launch(["-openPhoto", "broken", "-cameraState", "denied"])
        XCTAssertTrue(app.staticTexts["Couldn’t open this photo"].waitForExistence(timeout: 15)); settle()
        Shot.save(app, "24b_photo_broken")
        XCTAssertFalse(app.buttons["Crop"].exists)
        app.buttons["Back to camera"].tap()
        XCTAssertTrue(app.staticTexts["Camera access is off"].waitForExistence(timeout: 5))
    }

    /// The dark-photo note and Spot with scene colours make the sheet taller; its last buttons must stay on screen.
    func test17_TallSheetsFit() {
        let app = launch(["-openPhoto", "dark"])
        let save = app.buttons["Save palette"]
        XCTAssertTrue(save.waitForExistence(timeout: 15)); settle()
        Shot.save(app, "25a_dark_photo")
        XCTAssertLessThanOrEqual(save.frame.maxY, app.frame.maxY - 8)
        app.buttons["Spot"].tap(); settle(0.5)
        app.buttons["Show scene colors"].tap(); settle()
        Shot.save(app, "25b_spot_with_scene")
        XCTAssertLessThanOrEqual(app.buttons["Hide scene colors"].frame.maxY, app.frame.maxY - 36)
    }

    func test18_OneColorPalette() {
        let app = launch(["-openPhoto", "red"])
        XCTAssertTrue(app.buttons["Add to Palette"].waitForExistence(timeout: 15)); settle()
        app.buttons["Add to Palette"].tap()
        let name = app.textFields["Palette name"]
        XCTAssertTrue(name.waitForExistence(timeout: 5))
        name.tap(); name.typeText("Just red")
        app.buttons["Save"].tap(); settle(1.5)
        app.buttons["Copy All HEX"].tap(); settle(0.5)
        Shot.save(app, "26a_one_color_detail")
        XCTAssertTrue(app.staticTexts["Copied 1 code"].exists)
        app.tabBars.buttons["Palettes"].tap(); settle()
        Shot.save(app, "26b_one_color_list")
        XCTAssertFalse(app.descendants(matching: .any).matching(NSPredicate(format: "label CONTAINS '1 colors'")).firstMatch.exists)
    }

    func test19_NewMessageStays() {
        let app = launch(["-tab", "favorites"])
        XCTAssertTrue(app.navigationBars["Favorites"].waitForExistence(timeout: 15))
        app.staticTexts["Tomato Red"].firstMatch.tap(); settle()
        app.buttons["Remove from Favorites"].tap()
        app.buttons["Save to Favorites"].tap()
        settle(1.2)
        XCTAssertTrue(app.staticTexts["Saved to Favorites"].exists, "the second message replaces the first and stays")
    }

    func test20_LargestTextMoreScreens() {
        let big = ["-UIPreferredContentSizeCategoryName", "UICTContentSizeCategoryAccessibilityXXXL"]
        var app = launch(big + ["-cameraState", "denied"]); settle(2)
        Shot.save(app, "ax_02d_camera_denied")
        let open = app.buttons["Open iPhone Settings"]
        for _ in 0..<6 where !(open.isHittable && open.frame.maxY < app.tabBars.firstMatch.frame.minY) { app.swipeUp(velocity: .slow) }
        XCTAssertTrue(open.isHittable)
        Shot.save(app, "ax_02d_camera_denied_bottom")
        app.terminate()
        app = launch(big + ["-openPhoto", "cafe"]); settle(2)
        Shot.save(app, "ax_24_photo")
        app.buttons["Spot"].tap(); settle()
        Shot.save(app, "ax_06_spot")
        app.terminate()
        app = launch(big + ["-tab", "favorites"]); settle(2)
        app.staticTexts["Tomato Red"].firstMatch.tap(); settle()
        Shot.save(app, "ax_07_tone_detail")
        app.swipeUp(); settle(); Shot.save(app, "ax_07z_tone_detail")
        app.tabBars.buttons["Palettes"].tap(); settle(); Shot.save(app, "ax_10_palettes")
        app.terminate()
        app = launch(big + ["-welcome"]); settle(2); Shot.save(app, "ax_01_welcome")
    }
}
