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
    /// `cluster` is only replaced in tests, to compare with the clustering of version 1.0.1.
    static func analyse(_ p: PixelBuffer, region: CGRect? = nil, maxPoints: Double = 9000,
                        cluster: ([Lab]) -> (centres: [Lab], counts: [Double]) = Analyzer.kMeans) -> SceneResult {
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

        let (C, assign) = cluster(pts)
        var groups = C.indices.map { i in (lab: C[i], n: assign[i]) }.filter { $0.n > 0 }.sorted { $0.n > $1.n }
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
        let tones = byHex.values.sorted { $0.1 != $1.1 ? $0.1 > $1.1 : $0.0.hex < $1.0.hex }      // equal shares: always the same lead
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

    /// k-means++ (k ≤ 5) with a fixed seed so the same image always gives the same answer. Returns the centres and how
    /// many points belong to each. Runs at the shutter, right before the pour, so it only compares squared distances
    /// and stops as soon as nothing moves.
    static func kMeans(_ pts: [Lab]) -> (centres: [Lab], counts: [Double]) {
        @inline(__always) func dist2(_ p: Lab, _ q: Lab) -> Double {
            let l = p.L - q.L, a = p.a - q.a, b = p.b - q.b
            return l * l + a * a + b * b
        }
        var seed: UInt64 = 7
        func rnd() -> Double { seed = (seed &* 16807) % 2147483647; return Double(seed) / 2147483647 }
        var C = [pts[Int(rnd() * Double(pts.count)) % pts.count]]
        var d = [Double](repeating: .infinity, count: pts.count)      // squared distance to the nearest centre so far
        while C.count < 5 {
            let newest = C[C.count - 1]
            var s = 0.0
            for j in pts.indices { d[j] = min(d[j], dist2(pts[j], newest)); s += d[j] }
            if s < 1e-6 { break }
            var t = rnd() * s, i = 0
            while i < d.count - 1 { t -= d[i]; if t <= 0 { break }; i += 1 }
            C.append(pts[i])
        }
        var assign = [Int](repeating: -1, count: pts.count)
        var counts = [Double](repeating: 0, count: C.count)
        for _ in 0..<12 {
            var moved = false
            var sums = [Lab](repeating: Lab(L: 0, a: 0, b: 0), count: C.count)
            for i in counts.indices { counts[i] = 0 }
            for j in pts.indices {
                let q = pts[j]
                var best = 0, bestD = dist2(q, C[0])
                for i in 1..<max(1, C.count) { let e = dist2(q, C[i]); if e < bestD { bestD = e; best = i } }
                if assign[j] != best { assign[j] = best; moved = true }
                counts[best] += 1
                sums[best].L += q.L; sums[best].a += q.a; sums[best].b += q.b
            }
            if !moved { break }
            for i in C.indices where counts[i] > 0 { C[i] = Lab(L: sums[i].L / counts[i], a: sums[i].a / counts[i], b: sums[i].b / counts[i]) }
        }
        return (C, counts)
    }
}

/// The soft picture behind a frozen frame. It is blurred once, at 96 pixels, and then only stretched: a live
/// full-screen blur had to be redrawn by the phone for every frame of the pour on top of it.
enum Backdrop {
    static func make(_ p: PixelBuffer) -> UIImage? {
        let k = min(1, 96 / Double(max(p.width, p.height)))
        let w = max(1, Int(Double(p.width) * k)), h = max(1, Int(Double(p.height) * k))
        var px = [Float](repeating: 0, count: w * h * 3)
        let n = 4                                                     // n × n samples per small pixel
        for y in 0..<h { for x in 0..<w {
            var r: Float = 0, g: Float = 0, b: Float = 0
            for j in 0..<n { for i in 0..<n {
                let sx = min(p.width - 1, (x * n + i) * p.width / (w * n)), sy = min(p.height - 1, (y * n + j) * p.height / (h * n))
                let o = (sy * p.width + sx) * 4
                r += Float(p.data[o]); g += Float(p.data[o + 1]); b += Float(p.data[o + 2])
            } }
            let o = (y * w + x) * 3, c = Float(n * n)
            px[o] = r / c; px[o + 1] = g / c; px[o + 2] = b / c
        } }
        // Three box blurs each way look like a Gaussian.
        func blur(_ src: [Float], dx: Int, dy: Int) -> [Float] {
            var out = src
            for y in 0..<h { for x in 0..<w { for c in 0..<3 {
                var s: Float = 0
                for d in -3...3 { s += src[(min(h - 1, max(0, y + d * dy)) * w + min(w - 1, max(0, x + d * dx))) * 3 + c] }
                out[(y * w + x) * 3 + c] = s / 7
            } } }
            return out
        }
        for _ in 0..<3 { px = blur(blur(px, dx: 1, dy: 0), dx: 0, dy: 1) }
        var bytes = [UInt8](repeating: 255, count: w * h * 4)
        for i in 0..<(w * h) { for c in 0..<3 { bytes[i * 4 + c] = UInt8(min(255, max(0, px[i * 3 + c].rounded()))) } }
        guard let space = CGColorSpace(name: CGColorSpace.sRGB), let provider = CGDataProvider(data: Data(bytes) as CFData),
              let cg = CGImage(width: w, height: h, bitsPerComponent: 8, bitsPerPixel: 32, bytesPerRow: w * 4, space: space,
                               bitmapInfo: CGBitmapInfo(rawValue: CGImageAlphaInfo.noneSkipLast.rawValue), provider: provider,
                               decode: nil, shouldInterpolate: true, intent: .defaultIntent) else { return nil }
        return UIImage(cgImage: cg)
    }
}
