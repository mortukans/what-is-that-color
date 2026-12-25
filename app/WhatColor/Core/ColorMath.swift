import SwiftUI

/// sRGB 0–255. Every measured value is stored as this exact triple + its HEX; nothing downstream re-derives it.
struct RGB: Hashable, Codable, Sendable {
    var r: Int, g: Int, b: Int
    init(_ r: Int, _ g: Int, _ b: Int) { self.r = r; self.g = g; self.b = b }
    init(_ r: Double, _ g: Double, _ b: Double) {
        self.r = Int(min(255, max(0, r.rounded()))); self.g = Int(min(255, max(0, g.rounded()))); self.b = Int(min(255, max(0, b.rounded())))
    }
}

struct Lab: Sendable { var L: Double, a: Double, b: Double }

enum ColorMath {
    // MARK: HEX
    static func rgb(hex: String) -> RGB? {
        guard let h = normalize(hex) else { return nil }
        let s = Array(h.dropFirst())
        func byte(_ i: Int) -> Int { Int(String(s[i...i+1]), radix: 16) ?? 0 }
        return RGB(byte(0), byte(2), byte(4))
    }
    static func hex(_ c: RGB) -> String { String(format: "#%02X%02X%02X", c.r, c.g, c.b) }
    /// Accepts 3 or 6 hex digits with or without “#”. Returns uppercase “#RRGGBB” or nil. Opacity is never accepted.
    static func normalize(_ input: String) -> String? {
        var s = input.trimmingCharacters(in: .whitespacesAndNewlines)
        if s.hasPrefix("#") { s.removeFirst() }
        guard s.allSatisfy(\.isHexDigit) else { return nil }
        if s.count == 3 { s = s.map { "\($0)\($0)" }.joined() }
        return s.count == 6 ? "#" + s.uppercased() : nil
    }

    // MARK: HSL
    static func hsl(_ c: RGB) -> (h: Int, s: Int, l: Int) {
        let r = Double(c.r) / 255, g = Double(c.g) / 255, b = Double(c.b) / 255
        let mx = max(r, g, b), mn = min(r, g, b), l = (mx + mn) / 2
        var h = 0.0, s = 0.0
        if mx != mn {
            let d = mx - mn
            s = l > 0.5 ? d / (2 - mx - mn) : d / (mx + mn)
            if mx == r { h = (g - b) / d + (g < b ? 6 : 0) } else if mx == g { h = (b - r) / d + 2 } else { h = (r - g) / d + 4 }
            h *= 60
        }
        return (Int(h.rounded()) % 360, Int((s * 100).rounded()), Int((l * 100).rounded()))   // 359.6° is 0°, not 360°
    }
    static func hex(h: Double, s: Double, l: Double) -> String {
        let s = s / 100, l = l / 100
        func k(_ n: Double) -> Double { (n + h / 30).truncatingRemainder(dividingBy: 12) }
        let a = s * min(l, 1 - l)
        func f(_ n: Double) -> Double { l - a * max(-1, min(k(n) - 3, min(9 - k(n), 1))) }
        return hex(RGB(255 * f(0), 255 * f(8), 255 * f(4)))
    }

    // MARK: Lab (D65)
    private static func lin(_ v: Int) -> Double { let c = Double(v) / 255; return c <= 0.04045 ? c / 12.92 : pow((c + 0.055) / 1.055, 2.4) }
    private static func gam(_ c: Double) -> Double { 255 * (c <= 0.0031308 ? 12.92 * c : 1.055 * pow(c, 1 / 2.4) - 0.055) }
    static func lab(_ c: RGB) -> Lab {
        let R = lin(c.r), G = lin(c.g), B = lin(c.b)
        func f(_ t: Double) -> Double { t > 0.008856 ? cbrt(t) : 7.787 * t + 16.0 / 116 }
        let x = f((R * 0.4124 + G * 0.3576 + B * 0.1805) / 0.95047)
        let y = f(R * 0.2126 + G * 0.7152 + B * 0.0722)
        let z = f((R * 0.0193 + G * 0.1192 + B * 0.9505) / 1.08883)
        return Lab(L: 116 * y - 16, a: 500 * (x - y), b: 200 * (y - z))
    }
    static func rgb(_ p: Lab) -> RGB {
        var y = (p.L + 16) / 116; var x = p.a / 500 + y; var z = y - p.b / 200
        func f(_ t: Double) -> Double { let t3 = t * t * t; return t3 > 0.008856 ? t3 : (t - 16.0 / 116) / 7.787 }
        x = f(x) * 0.95047; y = f(y); z = f(z) * 1.08883
        return RGB(gam(x * 3.2406 - y * 1.5372 - z * 0.4986), gam(-x * 0.9689 + y * 1.8758 + z * 0.0415), gam(x * 0.0557 - y * 0.2040 + z * 1.0570))
    }
    static func deltaE(_ a: Lab, _ b: Lab) -> Double { sqrt(pow(a.L - b.L, 2) + pow(a.a - b.a, 2) + pow(a.b - b.b, 2)) }

    // MARK: Contrast (WCAG 2.x, unrounded)
    static func luminance(_ c: RGB) -> Double { 0.2126 * lin(c.r) + 0.7152 * lin(c.g) + 0.0722 * lin(c.b) }
    static func contrast(_ a: RGB, _ b: RGB) -> Double {
        let x = luminance(a), y = luminance(b); return (max(x, y) + 0.05) / (min(x, y) + 0.05)
    }
    static func onColor(_ c: RGB) -> Color { contrast(c, RGB(255, 255, 255)) >= contrast(c, RGB(0, 0, 0)) ? .white : .black }
    /// Swatches near white/black get a hairline so their edge stays visible.
    static func needsHairline(_ c: RGB) -> Bool { let l = luminance(c); return l > 0.82 || l < 0.02 }

    // MARK: Family
    /// The plain colour family, e.g. "brown", "off-white", "gray": the last word of `describe`.
    static func family(_ c: RGB) -> String { describe(c).lowercased().split(separator: " ").last.map(String.init) ?? "color" }

    /// A general description from lightness, chroma and hue, e.g. "Muted warm brown", "Dark cool gray", "Light beige".
    /// Shown under the specific name so a result reads "Warm Taupe · Muted warm brown · #AA9683".
    static func describe(_ c: RGB) -> String {
        let p = lab(c), L = p.L, C = hypot(p.a, p.b)
        var H = atan2(p.b, p.a) * 180 / .pi; if H < 0 { H += 360 }
        var light = L < 25 ? "very dark" : L < 42 ? "dark" : L > 87 ? "pale" : L > 68 ? "light" : ""
        if C < 6 || (L > 90 && C < 12) {
            if L > 93 && C < 3 { return "White" }
            if L > 90 { return (40..<110).contains(H) && C >= 3 ? "Warm off-white" : (150..<320).contains(H) && C >= 3 ? "Cool off-white" : "Off-white" }
            if L < 13 { return "Black" }
            let tint = C >= 2.5 && (20..<120).contains(H) ? "warm" : C >= 2.5 && (150..<320).contains(H) ? "cool" : ""
            return phrase([light, tint, "gray"])
        }
        let fam: String
        if (44..<90).contains(H) && (L < 45 || (C < 42 && L < 65)) { fam = "brown" }
        else if (20..<44).contains(H) && L < 45 && C < 45 { fam = "brown" }
        else if (30..<105).contains(H) && C < 35 { fam = "beige" }
        else if H >= 335 || H < 20 { fam = L >= 55 ? "pink" : C > 45 ? "magenta" : "berry" }
        else if H < 44 { fam = L >= 72 ? "pink" : "red" }
        else if H < 75 { fam = "orange" }
        else if H < 105 { fam = L >= 62 ? "yellow" : "olive" }
        else if H < 115 && L < 65 { fam = "olive" }
        else if H < 165 { fam = "green" }
        else if H < 215 { fam = "teal" }
        else if H < 300 { fam = "blue" }
        else { fam = "purple" }
        var chroma = C < 12 ? "grayish" : C < 24 ? "muted" : C > 62 ? "vivid" : ""
        if fam == "beige" { chroma = ""; light = L > 82 ? "light" : (light == "dark" || light == "very dark") ? light : "" }
        let temp = fam == "brown" && C < 24 && (40..<90).contains(H) ? "warm" : ""
        return phrase([light, chroma, temp, fam])
    }
    private static func phrase(_ words: [String]) -> String {
        let s = words.filter { !$0.isEmpty }.joined(separator: " ")
        return s.prefix(1).uppercased() + s.dropFirst()
    }

    /// CIEDE2000 colour difference (Sharma et al. 2005): how different two colours look. Used for naming.
    static func deltaE2000(_ x: Lab, _ y: Lab) -> Double {
        let rad = Double.pi / 180
        let C1 = hypot(x.a, x.b), C2 = hypot(y.a, y.b), Cb = (C1 + C2) / 2
        let G = 0.5 * (1 - sqrt(pow(Cb, 7) / (pow(Cb, 7) + pow(25, 7))))
        let a1 = (1 + G) * x.a, a2 = (1 + G) * y.a
        let C1p = hypot(a1, x.b), C2p = hypot(a2, y.b)
        func hue(_ a: Double, _ b: Double) -> Double { if a == 0 && b == 0 { return 0 }; let h = atan2(b, a) / rad; return h < 0 ? h + 360 : h }
        let h1 = hue(a1, x.b), h2 = hue(a2, y.b)
        let dL = y.L - x.L, dC = C2p - C1p
        var dh = 0.0
        if C1p * C2p != 0 { dh = h2 - h1; if dh > 180 { dh -= 360 } else if dh < -180 { dh += 360 } }
        let dH = 2 * sqrt(C1p * C2p) * sin(dh / 2 * rad)
        let Lb = (x.L + y.L) / 2, Cbp = (C1p + C2p) / 2
        var hb = h1 + h2
        if C1p * C2p != 0 { hb = abs(h1 - h2) <= 180 ? (h1 + h2) / 2 : (h1 + h2 < 360 ? (h1 + h2 + 360) / 2 : (h1 + h2 - 360) / 2) }
        let T = 1 - 0.17 * cos((hb - 30) * rad) + 0.24 * cos(2 * hb * rad) + 0.32 * cos((3 * hb + 6) * rad) - 0.20 * cos((4 * hb - 63) * rad)
        let dTheta = 30 * exp(-pow((hb - 275) / 25, 2))
        let Rc = 2 * sqrt(pow(Cbp, 7) / (pow(Cbp, 7) + pow(25, 7)))
        let Sl = 1 + 0.015 * pow(Lb - 50, 2) / sqrt(20 + pow(Lb - 50, 2)), Sc = 1 + 0.045 * Cbp, Sh = 1 + 0.015 * Cbp * T
        let Rt = -sin(2 * dTheta * rad) * Rc
        return sqrt(pow(dL / Sl, 2) + pow(dC / Sc, 2) + pow(dH / Sh, 2) + Rt * (dC / Sc) * (dH / Sh))
    }

    // MARK: Generated values (never shown as measured)
    static func variations(_ hex: String) -> [String] {
        guard let c = rgb(hex: hex) else { return [] }; let p = lab(c)
        var seen: Set<String> = [Self.hex(c)]
        return [-24.0, -12, 12, 24, 36].compactMap { d in
            let k = d > 0 ? 1 - d / 120 : 1
            let L = min(98, max(2, p.L + d))
            guard d > 0 ? L > p.L : L < p.L else { return nil }       // near white there is nothing lighter, near black nothing darker
            let v = Self.hex(rgb(Lab(L: L, a: p.a * k, b: p.b * k)))
            return seen.insert(v).inserted ? v : nil                  // and never the same swatch twice
        }
    }
    static func rotate(_ hex: String, _ deg: Double, ds: Double = 0, dl: Double = 0) -> String {
        guard let c = rgb(hex: hex) else { return hex }; let (h, s, l) = hsl(c)
        return Self.hex(h: (Double(h) + deg + 360).truncatingRemainder(dividingBy: 360), s: min(100, max(0, Double(s) + ds)), l: min(100, max(0, Double(l) + dl)))
    }
    enum Harmony: String, CaseIterable, Identifiable { case complementary, analogous, monochrome, triadic; var id: String { rawValue } }
    static func harmony(_ hex: String, _ kind: Harmony) -> [String] {
        let s = rgb(hex: hex).map { hsl($0).s } ?? 0
        if s < 12 && kind != .monochrome { return [hex] + [-30.0, -15, 15, 30].map { rotate(hex, 0, dl: $0) } }
        switch kind {
        case .complementary: return [hex, rotate(hex, 180), rotate(hex, 180, ds: -15, dl: 18), rotate(hex, 0, ds: -10, dl: 28)]
        case .analogous: return [hex, rotate(hex, -30), rotate(hex, 30), rotate(hex, 15, ds: -10, dl: 22)]
        case .triadic: return [hex, rotate(hex, 120), rotate(hex, 240), rotate(hex, 0, ds: -25, dl: 32)]
        case .monochrome: return [hex, rotate(hex, 0, dl: -22), rotate(hex, 0, ds: -10, dl: 16), rotate(hex, 0, ds: -20, dl: 32)]
        }
    }
    static func describeDifference(_ a: Tone, _ b: Tone) -> String {
        let la = lab(a.rgb), lb = lab(b.rgb), ca = hypot(la.a, la.b), cb = hypot(lb.a, lb.b)
        if deltaE(la, lb) < 3 { return "\(a.name) and \(b.name) look almost the same." }
        var p: [String] = []
        if abs(la.L - lb.L) > 4 { p.append(la.L < lb.L ? "darker" : "lighter") }
        if abs(ca - cb) > 5 { p.append(ca < cb ? "less vivid" : "more vivid") }
        if p.isEmpty { p.append("a slightly different hue") }
        return "\(a.name) is \(p.joined(separator: " and ")) than \(b.name)."
    }
}

extension Color {
    /// Exact sRGB — measured colours are always created through this initialiser (no wide-gamut conversion, no opacity).
    init(_ c: RGB) { self.init(.sRGB, red: Double(c.r) / 255, green: Double(c.g) / 255, blue: Double(c.b) / 255, opacity: 1) }
    init(hex: String) { self.init(ColorMath.rgb(hex: hex) ?? RGB(0, 0, 0)) }
}
