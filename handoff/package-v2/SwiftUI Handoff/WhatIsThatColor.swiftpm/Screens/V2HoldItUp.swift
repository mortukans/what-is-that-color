import SwiftUI
import AVFoundation
import simd

// MARK: - V2 · Hold it up
// The screen is both the light source and the result. The person holds an object close to the front camera.
// 1 · Hold it still   (motion/blur gate)
// 2 · Lighting it     (screen full white, max brightness) → frame L
// 3 · Reading the room(screen black) → frame A (ambient only)
// 4 · Reading its color(screen white again) → frame L2, must agree with L (the object didn't move)
// Object colour = (L − A), normalised by the screen's own white measured at setup → reflectance in sRGB.
// 5 · Got it → the colour pours out of the Dynamic Island until it fills the display.

/// Pure maths for the flash/no-flash difference. Inputs are mean linear-light RGB of the centre crop (0…1).
enum ScreenFlashMath {
    /// `white` is the screen-white reference (camera response to the bare display), recorded once in Settings › Calibrate.
    static func reflectance(lit: SIMD3<Double>, ambient: SIMD3<Double>, white: SIMD3<Double> = .init(repeating: 1)) -> SIMD3<Double> {
        let diff = simd_max(lit - ambient, .zero)
        let r = diff / simd_max(white, .init(repeating: 1e-3))
        let peak = max(r.x, max(r.y, r.z))
        return peak > 1 ? r / peak : r            // keep chromaticity if the object is brighter than the reference
    }
    /// Too much ambient light: the screen's own contribution is a small part of the signal.
    static func ambientTooHigh(lit: SIMD3<Double>, ambient: SIMD3<Double>) -> Bool {
        let l = lit.x + lit.y + lit.z, a = ambient.x + ambient.y + ambient.z
        return l <= 0 || a / l > 0.6
    }
    /// The object moved or isn't covering the camera: the two lit frames disagree.
    static func unstable(_ a: SIMD3<Double>, _ b: SIMD3<Double>) -> Bool { simd_length(a - b) > 0.06 }
    static func srgb(_ lin: SIMD3<Double>) -> RGB {
        func g(_ c: Double) -> Double { 255 * (c <= 0.0031308 ? 12.92 * c : 1.055 * pow(c, 1 / 2.4) - 0.055) }
        return RGB(g(lin.x), g(lin.y), g(lin.z))
    }
}

/// Front-camera reader. Production: AVCaptureSession, locked exposure/white balance after "Hold it still",
/// mean of the centre 40 % of each frame. The design pass returns fixture colours through `simulate`.
@Observable @MainActor
final class ScreenFlashReader {
    enum Phase: Equatable { case idle, still, lighting, room, color, got, result, tooFar, tooBright }
    var phase: Phase = .idle
    var progress: Double = 0
    var screen: Color = Color(hex: "#ECEAF2")    // what the display shows right now
    var result: Tone?
    var today: [Tone] = []
    var simulate: [Tone] = [Tone(hex: "#403C45", name: "Plum Gray"), Tone(hex: "#F01C2E", name: "Signal Red"),
                            Naming.fixtures["tomato"]!, Naming.fixtures["ivory"]!, Naming.fixtures["bay"]!]
    private var next = 0
    var reduceMotion = false

    var prompt: (String, String?) {
        switch phase {
        case .idle: ("Hold something over the camera", "Bring it close — about a hand’s width. The screen will light it.")
        case .still: ("Hold it still", nil)
        case .lighting: ("Lighting it", nil)
        case .room: ("Reading the room", nil)
        case .color: ("Reading its color", nil)
        case .got: ("Got it", nil)
        case .result: ("Hold up the next thing", nil)
        case .tooFar: ("Bring it closer", "It needs to cover the camera. About a hand’s width away.")
        case .tooBright: ("Too much light around it", "Move away from the window or lamp, or cup your hand around it.")
        }
    }

    /// Runs the ritual. Flashes are fast fades (≤ 0.26 s), never strobes; Reduce Motion lengthens them.
    func read() async {
        guard ![.still, .lighting, .room, .color, .got].contains(phase) else { return }
        let prev = screen
        let f: Double = reduceMotion ? 1.4 : 1
        phase = .still; progress = 0
        withAnimation(.linear(duration: 0.9)) { progress = 0.33 }
        try? await Task.sleep(for: .seconds(0.95))
        phase = .lighting
        withAnimation(.linear(duration: 0.26 * f)) { screen = .white; progress = 0.5 }
        try? await Task.sleep(for: .seconds(0.64))         // capture L here
        phase = .room
        withAnimation(.linear(duration: 0.2 * f)) { screen = Color(hex: "#0B0B0C"); progress = 0.75 }
        try? await Task.sleep(for: .seconds(0.62))         // capture A here
        phase = .color
        withAnimation(.linear(duration: 0.18 * f)) { screen = .white; progress = 0.92 }
        try? await Task.sleep(for: .seconds(0.56))         // capture L2 here; compare with L
        let tone = simulate[next % simulate.count]; next += 1
        phase = .got; progress = 1
        try? await Task.sleep(for: .seconds(0.16))
        _ = prev
        result = tone; today.insert(tone, at: 0)
        phase = .result                                     // ColorFlood reveals; then the screen keeps the colour
        screen = tone.color
    }
}

/// The colour pours out of the camera. Only the shape animates; the fill is the exact measured colour from frame 0.
struct FloodShape: Shape {
    var t: Double                                           // 0…1
    var animatableData: Double { get { t } set { t = newValue } }
    func path(in r: CGRect) -> Path {
        let W = r.width, H = r.height, cx = W / 2
        let e = t < 0.5 ? 2 * t * t : 1 - pow(-2 * t + 2, 2) / 2
        let base = -40 + e * (H + 180)
        let amp = sin(min(1, t * 1.6) * .pi) * 170 + 40 * (1 - t)
        let sig = 40 + e * W * 0.9
        var p = Path()
        p.move(to: .zero); p.addLine(to: CGPoint(x: W, y: 0))
        var x = W
        while x >= 0 {
            let g = exp(-pow((x - cx) / sig, 2))
            let wob = sin(x / 37 + t * 9) * 12 * (1 - t) + sin(x / 19 - t * 14) * 6 * (1 - t) + sin(x / 71 - t * 5) * 18 * sin(t * .pi)
            let lift = t < 0.18 ? -60 * (1 - g) : 0
            p.addLine(to: CGPoint(x: x, y: max(0, base + amp * g + wob * g * 1.4 + lift)))
            x -= 6
        }
        p.closeSubpath()
        return p
    }
}

struct HoldItUpView: View {
    @Environment(AppStore.self) private var store
    @State private var reader = ScreenFlashReader()
    @State private var floodT: Double = 1
    @State private var floodColor: Color?
    @State private var showToday = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        ZStack {
            reader.screen.ignoresSafeArea()
            if let c = floodColor {
                FloodShape(t: floodT).fill(c).ignoresSafeArea()
                    .transaction { $0.animation = reduceMotion ? .linear(duration: 0.2) : $0.animation }
            }
            // the lens light under the Dynamic Island
            RadialGradient(colors: [.white.opacity(0.95), .white.opacity(0)], center: .top, startRadius: 0, endRadius: 190)
                .frame(height: 220).frame(maxHeight: .infinity, alignment: .top).ignoresSafeArea().allowsHitTesting(false)
                .opacity(reader.phase == .result ? 0.45 : 0.9).accessibilityHidden(true)
            content
        }
        .foregroundStyle(ink)
        .sensoryFeedback(.success, trigger: reader.result)
        .onAppear { reader.reduceMotion = reduceMotion }
        .onChange(of: reader.result) { _, t in
            guard let t else { return }
            floodColor = t.color; floodT = 0
            withAnimation(reduceMotion ? .linear(duration: 0.2) : .easeInOut(duration: 1.15)) { floodT = 1 } completion: { floodColor = nil }
        }
        .sheet(isPresented: $showToday) { TodayView(tones: reader.today) }
        .contentShape(Rectangle())
        .onTapGesture { if reader.phase == .idle { Task { await reader.read() } } }
        .accessibilityAction(named: "Read the color") { Task { await reader.read() } }
    }

    private var ink: Color {
        guard let t = reader.result, reader.phase == .result else { return reader.phase == .room ? .white : Color(hex: "#111113") }
        return ColorMath.onColor(t.rgb)
    }

    @ViewBuilder private var content: some View {
        VStack(spacing: 0) {
            if reader.phase == .result {
                HStack {
                    Button { showToday = true } label: { Image(systemName: "square.stack").frame(width: 44, height: 44) }.accessibilityLabel("Today’s colors")
                    Spacer()
                    Text("Held up · front camera").font(.caption.weight(.semibold)).padding(.horizontal, 12).padding(.vertical, 6).background(.black.opacity(0.08), in: Capsule())
                    Spacer()
                    Image(systemName: "camera.rotate").frame(width: 44, height: 44).accessibilityLabel("Measure a wall with the rear camera and torch")
                }
                .padding(.horizontal, 16).padding(.top, 8)
            }
            Spacer()
            VStack(spacing: 12) {
                Text(reader.prompt.0).font(.body.weight(.medium)).contentTransition(.opacity)
                if reader.phase != .result {
                    ZStack(alignment: .leading) {
                        Capsule().fill(.primary.opacity(0.18)).frame(width: 132, height: 1.5)
                        Capsule().fill(.primary).frame(width: 132 * reader.progress, height: 1.5)
                    }
                    .accessibilityHidden(true)
                }
                if let sub = reader.prompt.1 { Text(sub).font(.footnote).opacity(0.62).multilineTextAlignment(.center).frame(maxWidth: 260) }
            }
            .opacity(floodColor == nil ? 1 : 0)
            Spacer()
            if reader.phase == .result, let t = reader.result {
                VStack(alignment: .leading, spacing: 8) {
                    Text(t.hex).font(.system(size: 44, weight: .semibold, design: .monospaced)).accessibilityLabel("\(t.name), code \(t.hex)")
                    Text("\(t.name) · held up").font(.footnote).opacity(0.72).padding(.bottom, 14)
                    HStack(spacing: 8) {
                        chip("Copy", "doc.on.doc") { UIPasteboard.general.string = t.hex }
                        chip(store.isFavorite(t.hex) ? "Saved" : "Save", store.isFavorite(t.hex) ? "heart.fill" : "heart") { store.toggleFavorite(t, source: .camera) }
                        Button("Next") { Task { await reader.read() } }.font(.subheadline.weight(.semibold))
                            .frame(maxWidth: .infinity, minHeight: 48).background(ink, in: Capsule()).foregroundStyle(t.color)
                    }
                }
                .padding(.horizontal, 16).padding(.bottom, 8)
            }
        }
    }
    private func chip(_ title: String, _ symbol: String, _ action: @escaping () -> Void) -> some View {
        Button(action: action) { Label(title, systemImage: symbol).font(.subheadline.weight(.semibold)).frame(maxWidth: .infinity, minHeight: 48) }
            .background(ink.opacity(0.12), in: Capsule())
    }
}

/// Today: every colour held up this session as a full-width band; make a palette from them.
struct TodayView: View {
    let tones: [Tone]
    @Environment(Router.self) private var router
    @Environment(\.dismiss) private var dismiss
    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 0) {
                    ForEach(Array(tones.enumerated()), id: \.offset) { _, t in
                        VStack(alignment: .leading, spacing: 2) {
                            Text(t.hex).font(.system(size: 24, weight: .semibold, design: .monospaced))
                            Text(t.name).font(.caption).opacity(0.75)
                        }
                        .foregroundStyle(ColorMath.onColor(t.rgb))
                        .frame(maxWidth: .infinity, minHeight: 112, alignment: .bottomLeading).padding(.horizontal, 20).padding(.bottom, 16)
                        .background(t.color)
                        .accessibilityElement(children: .combine)
                    }
                }
            }
            .background(Color(hex: "#0E0F11"))
            .navigationTitle("Today")
            .toolbar {
                ToolbarItem(placement: .confirmationAction) { Button("Done") { dismiss() } }
                ToolbarItem(placement: .bottomBar) { Button("Make palette") { dismiss(); router.editor = PaletteDraft(tones: Array(tones.prefix(5))) }.disabled(tones.isEmpty) }
            }
        }
        .preferredColorScheme(.dark)
    }
}

#Preview("V2 / Hold it up / Idle") { HoldItUpView().environment(AppStore.preview).environment(Router()) }
#Preview("V2 / Flood shape") {
    VStack { ForEach([0.18, 0.45, 0.7], id: \.self) { t in FloodShape(t: t).fill(Color(hex: "#403C45")).frame(width: 130, height: 280).background(.white).border(.gray) } }
}
