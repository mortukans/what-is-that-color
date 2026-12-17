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
    func testFlatImageIsOneColor() throws {
        let img = image { c, s in c.setFillColor(UIColor(red: 197 / 255, green: 75 / 255, blue: 54 / 255, alpha: 1).cgColor); c.fill(CGRect(origin: .zero, size: s)) }
        let r = Analyzer.analyse(try XCTUnwrap(PixelBuffer(img)))
        XCTAssertEqual(r.kind, .single)
        XCTAssertEqual(r.tones.first?.tone.hex, "#C54B36")
        XCTAssertEqual(r.tones.first?.share, 100)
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
