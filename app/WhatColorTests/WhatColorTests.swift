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
}
