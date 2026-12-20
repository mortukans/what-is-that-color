import SwiftUI
import UIKit

/// RGBA8 pixel buffer in sRGB. Created once per frozen frame or imported photo; released when the frame is left.
struct PixelBuffer: @unchecked Sendable {
    let width: Int, height: Int
    let data: [UInt8]

    init?(_ image: UIImage) {
        guard let cg = image.cgImage else { return nil }
        width = cg.width; height = cg.height
        var buf = [UInt8](repeating: 0, count: cg.width * cg.height * 4)
        let w = cg.width, h = cg.height
        // the context must only use the buffer while it is pinned
        let ok: Bool = buf.withUnsafeMutableBytes { raw in
            guard let space = CGColorSpace(name: CGColorSpace.sRGB),
                  let ctx = CGContext(data: raw.baseAddress, width: w, height: h, bitsPerComponent: 8, bytesPerRow: w * 4,
                                      space: space, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue) else { return false }
            ctx.draw(cg, in: CGRect(x: 0, y: 0, width: w, height: h))
            return true
        }
        guard ok else { return nil }
        data = buf
    }
    @inline(__always) func px(_ x: Int, _ y: Int) -> (Double, Double, Double, Double) {
        let k = (y * width + x) * 4; let a = Double(data[k + 3]) / 255
        guard a > 0 else { return (0, 0, 0, 0) }   // un-premultiply
        return (Double(data[k]) / a, Double(data[k + 1]) / a, Double(data[k + 2]) / a, a)
    }
}

enum SampleSize: String, CaseIterable, Identifiable, Codable {
    case fine = "Fine", standard = "Standard", wide = "Wide"
    var id: String { rawValue }
    var pixels: Int { switch self { case .fine: 3; case .standard: 9; case .wide: 21 } }
}

enum Analyzer {
    /// Alpha-weighted square average around a point in image pixels. Returns nil on fully transparent areas.
    static func sample(_ p: PixelBuffer, at pt: CGPoint, size: SampleSize) -> RGB? {
        let r = size.pixels / 2; var R = 0.0, G = 0.0, B = 0.0, A = 0.0
        for j in -r...r { for i in -r...r {
            let x = min(p.width - 1, max(0, Int(pt.x.rounded()) + i)), y = min(p.height - 1, max(0, Int(pt.y.rounded()) + j))
            let (pr, pg, pb, pa) = p.px(x, y); R += pr * pa; G += pg * pa; B += pb * pa; A += pa
        } }
        guard A > 0.01 else { return nil }
        return RGB(R / A, G / A, B / A)
    }

    /// Scene analysis: deterministic k-means (k ≤ 5) in Lab, merge clusters closer than ΔE 10, shares < 3 % → “Other”,
    /// largest-remainder rounding so displayed shares always total 100. `maxPoints` bounds the work (live frames use fewer).
    static func analyse(_ p: PixelBuffer, region: CGRect? = nil, maxPoints: Double = 9000) -> SceneResult {
        let full = CGRect(x: 0, y: 0, width: p.width, height: p.height)
        let rg = (region ?? full).intersection(full).integral
        guard rg.width >= 1, rg.height >= 1 else { return SceneResult(kind: .empty, tones: [], other: 0, isDark: false) }
        let step = max(1, Int(sqrt(Double(rg.width * rg.height) / maxPoints)))
        var pts: [Lab] = []; var sumL = 0.0
        for y in stride(from: Int(rg.minY), to: Int(rg.maxY), by: step) {
            for x in stride(from: Int(rg.minX), to: Int(rg.maxX), by: step) {
                let (r, g, b, a) = p.px(x, y); guard a >= 0.5 else { continue }
                let l = ColorMath.lab(RGB(r, g, b)); sumL += l.L; pts.append(l)
            }
        }
        guard !pts.isEmpty else { return SceneResult(kind: .empty, tones: [], other: 0, isDark: false) }
        let dark = sumL / Double(pts.count) < 22

        // k-means++ with a fixed seed so the same image always gives the same answer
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
        var groups = C.indices.map { i in (lab: C[i], n: Double(assign.filter { $0 == i }.count)) }.filter { $0.n > 0 }.sorted { $0.n > $1.n }
        var i = 0
        while i < groups.count {
            var j = groups.count - 1
            while j > i {
                let lowChroma = hypot(groups[i].lab.a, groups[i].lab.b) < 12 && hypot(groups[j].lab.a, groups[j].lab.b) < 12
                let sameLean = hypot(groups[i].lab.a - groups[j].lab.a, groups[i].lab.b - groups[j].lab.b) < 7
                if ColorMath.deltaE(groups[i].lab, groups[j].lab) < (lowChroma && sameLean ? 14 : 10) {
                    let a = groups[i], b = groups[j], n = a.n + b.n
                    groups[i] = (Lab(L: (a.lab.L * a.n + b.lab.L * b.n) / n, a: (a.lab.a * a.n + b.lab.a * b.n) / n, b: (a.lab.b * a.n + b.lab.b * b.n) / n), n)
                    groups.remove(at: j)
                }
                j -= 1
            }
            i += 1
        }
        // resolve to tones, merge identical names/hex
        var byHex: [String: (Tone, Double)] = [:]
        for g in groups {
            let t = Naming.tone(measured: ColorMath.rgb(g.lab)); let share = g.n / Double(pts.count) * 100
            byHex[t.hex] = (t, (byHex[t.hex]?.1 ?? 0) + share)
        }
        let tones = byHex.values.sorted { $0.1 > $1.1 }
        let keep = Array(tones.filter { $0.1 >= 3 }.prefix(5))
        let otherRaw = tones.filter { t in !keep.contains { $0.0.hex == t.0.hex } }.reduce(0) { $0 + $1.1 }
        var parts = keep.map(\.1); if otherRaw > 0.5 { parts.append(otherRaw) }
        var fl = parts.map { Int($0.rounded(.down)) }; var rest = 100 - fl.reduce(0, +)
        for (k, _) in parts.enumerated().sorted(by: { ($0.element - $0.element.rounded(.down)) > ($1.element - $1.element.rounded(.down)) }) where rest > 0 { fl[k] += 1; rest -= 1 }
        let shared = keep.enumerated().map { SharedTone(tone: $0.element.0, share: fl[$0.offset]) }
        let other = otherRaw > 0.5 ? fl.last! : 0
        if shared.count == 1 && other == 0 { return SceneResult(kind: .single, tones: [SharedTone(tone: shared[0].tone, share: 100)], other: 0, isDark: dark) }
        let tie = shared.count >= 2 && shared[0].share - shared[1].share <= 5
        return SceneResult(kind: tie ? .tie : .multi, tones: shared, other: other, isDark: dark)
    }
}
