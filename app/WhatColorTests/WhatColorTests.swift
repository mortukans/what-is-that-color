import XCTest
import SwiftUI
@testable import WhatColor

final class ColorMathTests: XCTestCase {
    func testHexNormalize() {
        XCTAssertEqual(ColorMath.normalize("c54b36"), "#C54B36")
        XCTAssertEqual(ColorMath.normalize("#abc"), "#AABBCC")
        XCTAssertNil(ColorMath.normalize("#12345"))
        XCTAssertNil(ColorMath.normalize("#C54B36FF"))
        XCTAssertNil(ColorMath.normalize("zzz"))
    }
    func testHexRoundTrip() {
        let c = RGB(197, 75, 54)
        XCTAssertEqual(ColorMath.hex(c), "#C54B36")
        XCTAssertEqual(ColorMath.rgb(hex: "#C54B36"), c)
    }
    func testContrast() {
        XCTAssertEqual(ColorMath.contrast(RGB(0, 0, 0), RGB(255, 255, 255)), 21, accuracy: 0.01)
        XCTAssertEqual(ColorMath.onColor(RGB(240, 28, 46)), .black)
        XCTAssertEqual(ColorMath.onColor(RGB(64, 60, 69)), .white)
    }
    func testMeasuredHexIsKept() {
        // a measured value close to a sample fixture keeps its own HEX
        let t = Naming.tone(measured: RGB(196, 76, 55))
        XCTAssertEqual(t.hex, "#C44C37")
        XCTAssertFalse(t.name.isEmpty)
    }
}

final class AnalyzerTests: XCTestCase {
    private func image(_ draw: (CGContext, CGSize) -> Void, size: CGSize = CGSize(width: 120, height: 80)) -> UIImage {
        let f = UIGraphicsImageRendererFormat(); f.scale = 1; f.preferredRange = .standard; f.opaque = false
        return UIGraphicsImageRenderer(size: size, format: f).image { draw($0.cgContext, size) }
    }
    func testCIEDE2000MatchesReference() {
        // Sharma, Wu & Dalal (2005) test pair 1.
        let d = ColorMath.deltaE2000(Lab(L: 50, a: 2.6772, b: -79.7751), Lab(L: 50, a: 0, b: -82.7485))
        XCTAssertEqual(d, 2.0425, accuracy: 0.0005)
    }

    func testNamesAndDescriptions() {
        let taupe = Naming.tone(measured: ColorMath.rgb(hex: "#AA9683")!)
        XCTAssertEqual(taupe.name, "Warm Taupe")
        XCTAssertEqual(taupe.hex, "#AA9683")
        XCTAssertEqual(taupe.descriptor, "Muted warm brown")
        XCTAssertEqual(ColorMath.describe(ColorMath.rgb(hex: "#FFFFFF")!), "White")
        XCTAssertEqual(ColorMath.describe(ColorMath.rgb(hex: "#3A3F47")!), "Dark cool gray")
        XCTAssertEqual(ColorMath.describe(ColorMath.rgb(hex: "#9C3B2A")!), "Dark red")
        XCTAssertEqual(ColorMath.describe(ColorMath.rgb(hex: "#7C7A33")!), "Olive")
        XCTAssertEqual(Set(ColorNames.all.map(\.0)).count, ColorNames.all.count, "duplicate names")
        XCTAssertTrue(ColorNames.all.allSatisfy { ColorMath.rgb(hex: $0.1) != nil })
    }

    func testFlatImageIsOneColor() throws {
        let img = image { c, s in c.setFillColor(UIColor(red: 197 / 255, green: 75 / 255, blue: 54 / 255, alpha: 1).cgColor); c.fill(CGRect(origin: .zero, size: s)) }
        let r = Analyzer.analyse(try XCTUnwrap(PixelBuffer(img)))
        XCTAssertEqual(r.kind, .single)
        XCTAssertEqual(r.tones.first?.tone.hex, "#C54B36")
        XCTAssertEqual(r.tones.first?.share, 100)
    }
    func testDenimAndWarmBeigeStayApart() throws {
        // Real-device bug: blue jeans under a warm lamp merged with the beige wall and read as neutral "Concrete Gray".
        let img = image { c, s in
            c.setFillColor(UIColor(red: 0x7E / 255, green: 0x8B / 255, blue: 0x96 / 255, alpha: 1).cgColor); c.fill(CGRect(x: 0, y: 0, width: s.width * 0.6, height: s.height))
            c.setFillColor(UIColor(red: 0x9A / 255, green: 0x93 / 255, blue: 0x8A / 255, alpha: 1).cgColor); c.fill(CGRect(x: s.width * 0.6, y: 0, width: s.width * 0.4, height: s.height))
        }
        let r = Analyzer.analyse(try XCTUnwrap(PixelBuffer(img)))
        XCTAssertEqual(r.tones.first?.tone.hex, "#7E8B96")
        XCTAssertGreaterThanOrEqual(r.tones.count, 2)
    }
    func testPourTapsReachRetake() {
        XCTAssertTrue(CaptureOverlayController.isRetake(CGPoint(x: 45, y: 92), safeTop: 62))
        XCTAssertFalse(CaptureOverlayController.isRetake(CGPoint(x: 200, y: 92), safeTop: 62))
        XCTAssertFalse(CaptureOverlayController.isRetake(CGPoint(x: 45, y: 400), safeTop: 62))
    }

    func testCaptureRevealTimeline() {
        let r = CaptureReveal(tone: Naming.tone(measured: ColorMath.rgb(hex: "#7E8B96")!), label: "Main color")
        XCTAssertEqual(r.frame(at: 0).t, 0, accuracy: 0.001)
        XCTAssertGreaterThan(r.frame(at: 0.4).t, 0.4)                 // colour is visibly pouring
        XCTAssertEqual(r.frame(at: 1.2).t, 1, accuracy: 0.001)        // screen full
        XCTAssertEqual(r.frame(at: 1.2).text, 1, accuracy: 0.001)     // code shown
        XCTAssertEqual(r.frame(at: 1.2).opacity, 1, accuracy: 0.001)
        XCTAssertEqual(r.frame(at: r.duration).opacity, 0, accuracy: 0.001)
        let rm = CaptureReveal(tone: r.tone, label: "Spot", reduceMotion: true)
        XCTAssertEqual(rm.frame(at: 0.7).opacity, 1, accuracy: 0.001)
        XCTAssertEqual(rm.frame(at: rm.duration).opacity, 0, accuracy: 0.001)
    }
    func testLiveReadoutIgnoresTinyChanges() {
        let a = Naming.tone(measured: ColorMath.rgb(hex: "#6F7678")!), b = Naming.tone(measured: ColorMath.rgb(hex: "#717878")!)
        let far = Naming.tone(measured: ColorMath.rgb(hex: "#7E8B96")!)
        XCTAssertTrue(ScanSession.sameLook(a, b))
        XCTAssertFalse(ScanSession.sameLook(a, far))
        XCTAssertFalse(ScanSession.sameLook(nil, a))
    }
    func testHalfAndHalfIsATie() throws {
        let img = image { c, s in
            c.setFillColor(UIColor.white.cgColor); c.fill(CGRect(origin: .zero, size: s))
            c.setFillColor(UIColor(red: 0.1, green: 0.2, blue: 0.8, alpha: 1).cgColor); c.fill(CGRect(x: 0, y: 0, width: s.width / 2, height: s.height))
        }
        let r = Analyzer.analyse(try XCTUnwrap(PixelBuffer(img)))
        XCTAssertEqual(r.kind, .tie)
        XCTAssertEqual(r.tones.map(\.share).reduce(0, +) + r.other, 100)
    }
    func testTransparentIsEmpty() throws {
        let img = image { _, _ in }
        XCTAssertEqual(Analyzer.analyse(try XCTUnwrap(PixelBuffer(img))).kind, .empty)
    }
    func testSpotSample() throws {
        let img = image { c, s in c.setFillColor(UIColor.black.cgColor); c.fill(CGRect(origin: .zero, size: s)) }
        let px = try XCTUnwrap(PixelBuffer(img))
        XCTAssertEqual(Analyzer.sample(px, at: CGPoint(x: 10, y: 10), size: .standard), RGB(0, 0, 0))
    }
}

@MainActor
final class StoreTests: XCTestCase {
    func testFavoriteToggleIsIdempotentPerHex() {
        let s = AppStore(preview: true); s.favorites = []
        let t = Tone(hex: "#C54B36", name: "Tomato Red")
        s.toggleFavorite(t, source: .camera); s.toggleFavorite(t, source: .camera); s.toggleFavorite(t, source: .camera)
        XCTAssertEqual(s.favorites.count, 1)
    }
    func testPaletteKeepsTonesWhenFavoriteRemoved() throws {
        let s = AppStore(preview: true)
        let p = try s.save(Palette(name: "Sunday in Riga", tones: s.favorites.map(\.tone)))
        s.removeFavorites(Set(s.favorites.map(\.tone.hex)))
        XCTAssertEqual(s.palettes.first { $0.id == p.id }?.tones.count, p.tones.count)
    }

    // MARK: Saving

    private func tempURL() -> URL { FileManager.default.temporaryDirectory.appending(path: "store-\(UUID().uuidString).json") }
    private func reopened(_ url: URL) -> AppStore { AppStore.finishSaving(); return AppStore(url: url) }

    func testUndoNicknamesAndRolesSurviveARelaunch() throws {
        let url = tempURL(); defer { try? FileManager.default.removeItem(at: url) }
        let s = AppStore(url: url)
        let t = Tone(hex: "#C54B36", name: "Tomato Red")
        s.toggleFavorite(t, source: .camera)
        s.favorites[0].nickname = "Kitchen wall"
        XCTAssertEqual(reopened(url).favorites.first?.nickname, "Kitchen wall")
        s.toggleFavorite(t, source: .camera)
        XCTAssertTrue(reopened(url).favorites.isEmpty)
        s.toast?.undo?()
        XCTAssertEqual(reopened(url).favorites.first?.nickname, "Kitchen wall")
        let p = try s.save(Palette(name: "P", tones: [t, Tone(hex: "#111113", name: "Near Black")], roles: [0, 1, 1]))
        s.palettes[0].roles = [1, 0, 0]
        XCTAssertEqual(reopened(url).palettes.first { $0.id == p.id }?.roles, [1, 0, 0])
    }
    func testPreviewDataIsNeverSaved() {
        let url = tempURL()
        let s = AppStore(preview: true, url: url)
        s.settings.haptics = false; s.favorites = []
        AppStore.finishSaving()
        XCTAssertFalse(FileManager.default.fileExists(atPath: url.path))
    }
    func testRolesFollowEditedColors() {
        let f = Naming.fixtures
        var p = Palette(name: "One", tones: [f["ivory"]!], roles: [0, 0, 0])
        XCTAssertEqual(p.usableRoles, [0, 0, 0])
        XCTAssertEqual(p.countText, "1 color")
        p.tones.append(f["espresso"]!)                       // title must not be ivory on ivory
        XCTAssertNotEqual(p.usableRoles[0], p.usableRoles[1])
        p.roles = [3, 0, 1]                                  // the fourth colour was removed
        XCTAssertTrue(p.usableRoles.allSatisfy(p.tones.indices.contains))
    }
    func testRenamingCountsAsAChange() {
        let d = PaletteDraft(editing: Palette(name: "A", tones: [Naming.fixtures["bay"]!]))
        XCTAssertFalse(d.isDirty); d.name = "B"; XCTAssertTrue(d.isDirty)
    }
}

@MainActor
final class ScanSessionTests: XCTestCase {
    private func live() -> ScanSession {
        let s = ScanSession(); s.authorization = { .ok }; s.isOnScreen = true; s.resumeCamera(); return s
    }
    func testCameraTakenByAnotherAppAndGivenBack() {
        let s = live()
        XCTAssertTrue(s.wantsCamera)
        s.cameraInterrupted(true); XCTAssertEqual(s.cameraState, .interrupted)
        s.cameraInterrupted(false); XCTAssertEqual(s.cameraState, .ok); XCTAssertTrue(s.wantsCamera)
    }
    func testReturnFromBackgroundClearsAnInterruption() {
        let s = live()
        s.cameraInterrupted(true)
        s.stopCamera()                                       // the app left the front; iOS never reports the end
        s.resumeCamera()
        XCTAssertEqual(s.cameraState, .ok); XCTAssertTrue(s.wantsCamera)
    }
    func testCameraStaysOffWhenTheScannerIsNotVisible() {
        let s = live()
        s.isOnScreen = false; s.stopCamera()                 // Favorites tab
        s.resumeCamera()                                     // the app comes back to the front there
        XCTAssertFalse(s.wantsCamera)
        s.cameraInterrupted(true)
        XCTAssertEqual(s.cameraState, .ok, "an interruption nobody is waiting on must not show Camera paused")
    }
    func testPermissionChangedInSettingsIsNoticed() {
        let s = live()
        s.authorization = { .denied }; s.resumeCamera(); XCTAssertEqual(s.cameraState, .denied)
        s.authorization = { .ok }; s.resumeCamera(); XCTAssertEqual(s.cameraState, .ok)
    }
    func testAPhotoAlwaysHasAWayBack() throws {
        for state in [ScanSession.CameraState.ok, .denied, .notDetermined] {
            for photo in [try XCTUnwrap(WelcomeArt.cafe.flatMap(PreparedPhoto.init(image:))), nil] {
                let s = live()
                s.authorization = { state }
                s.show(photo)
                XCTAssertFalse(s.wantsCamera); XCTAssertEqual(s.loadError, photo == nil)
                s.retake()
                XCTAssertEqual(s.source, .camera); XCTAssertFalse(s.isFrozen); XCTAssertFalse(s.loadError)
                XCTAssertEqual(s.cameraState, state)
            }
        }
    }
    func testShutterResultUnchangedAndQuick() throws {
        let px = try XCTUnwrap(WelcomeArt.cafe.flatMap(PixelBuffer.init))
        var pts: [Lab] = []
        for y in stride(from: 0, to: px.height, by: 18) { for x in stride(from: 0, to: px.width, by: 18) {
            let (r, g, b, _) = px.px(x, y); pts.append(ColorMath.lab(RGB(r, g, b)))
        } }
        let t0 = Date(); let old = Self.referenceKMeans(pts)
        let t1 = Date(); let new = Analyzer.kMeans(pts)
        let t2 = Date(); _ = Backdrop.make(px)
        print(String(format: "TIMING points=%d old=%.0f ms new=%.0f ms backdrop=%.0f ms (debug build)", pts.count, t1.timeIntervalSince(t0) * 1000, t2.timeIntervalSince(t1) * 1000, Date().timeIntervalSince(t2) * 1000))
        XCTAssertEqual(old.count, new.centres.count)
        for (i, o) in old.enumerated() {
            XCTAssertEqual(o.0.L, new.centres[i].L, accuracy: 1e-6); XCTAssertEqual(o.0.a, new.centres[i].a, accuracy: 1e-6)
            XCTAssertEqual(o.0.b, new.centres[i].b, accuracy: 1e-6); XCTAssertEqual(o.1, new.counts[i])
        }
        XCTAssertLessThan(t2.timeIntervalSince(t1), t1.timeIntervalSince(t0))
    }
    /// The clustering as shipped in 1.0.1, to prove the faster one gives the same colours.
    private static func referenceKMeans(_ pts: [Lab]) -> [(Lab, Double)] {
        var seed: UInt64 = 7
        func rnd() -> Double { seed = (seed &* 16807) % 2147483647; return Double(seed) / 2147483647 }
        var C = [pts[Int(rnd() * Double(pts.count)) % pts.count]]
        while C.count < 5 {
            let d = pts.map { q in pow(C.map { ColorMath.deltaE(q, $0) }.min()!, 2) }; let s = d.reduce(0, +); if s < 1e-6 { break }
            var t = rnd() * s, i = 0; while i < d.count - 1 { t -= d[i]; if t <= 0 { break }; i += 1 }
            C.append(pts[i])
        }
        var assign = [Int](repeating: 0, count: pts.count)
        for _ in 0..<12 {
            for (j, q) in pts.enumerated() { assign[j] = C.indices.min(by: { ColorMath.deltaE(q, C[$0]) < ColorMath.deltaE(q, C[$1]) })! }
            for i in C.indices {
                var n = 0.0, s = (0.0, 0.0, 0.0)
                for (j, q) in pts.enumerated() where assign[j] == i { n += 1; s.0 += q.L; s.1 += q.a; s.2 += q.b }
                if n > 0 { C[i] = Lab(L: s.0 / n, a: s.1 / n, b: s.2 / n) }
            }
        }
        return C.indices.map { i in (C[i], Double(assign.filter { $0 == i }.count)) }
    }
}

final class EdgeColorTests: XCTestCase {
    func testHueNeverReads360() {
        XCTAssertEqual(ColorMath.hsl(RGB(255, 0, 1)).h, 0)
        for r in stride(from: 0, through: 255, by: 15) { for g in stride(from: 0, through: 255, by: 15) { for b in 0...255 {
            let c = ColorMath.hsl(RGB(r, g, b))
            if !(0..<360).contains(c.h) || !(0...100).contains(c.s) || !(0...100).contains(c.l) { return XCTFail("\(r) \(g) \(b) → \(c)") }
        } } }
    }
    func testDarkerAndLighterNeverRepeat() {
        for hex in ["#FFFFFF", "#000000", "#FDFDFD", "#050505", "#C54B36", "#FFFF00", "#0000FF"] {
            let v = ColorMath.variations(hex)
            XCTAssertEqual(Set(v).count, v.count, hex); XCTAssertFalse(v.contains(hex), hex); XCTAssertFalse(v.isEmpty, hex)
        }
        XCTAssertEqual(ColorMath.variations("#C54B36").count, 5)
    }
    func testCornersOfAPictureCanBeRead() throws {
        let f = UIGraphicsImageRendererFormat(); f.scale = 1; f.preferredRange = .standard
        let img = UIGraphicsImageRenderer(size: CGSize(width: 40, height: 30), format: f).image { UIColor.white.setFill(); $0.fill(CGRect(x: 0, y: 0, width: 40, height: 30)) }
        let px = try XCTUnwrap(PixelBuffer(img))
        for p in [CGPoint(x: 0, y: 0), CGPoint(x: 39, y: 29), CGPoint(x: -9, y: 99)] {
            for s in SampleSize.allCases { XCTAssertEqual(Analyzer.sample(px, at: p, size: s), RGB(255, 255, 255)) }
        }
        XCTAssertNotNil(Backdrop.make(px))
    }
}
