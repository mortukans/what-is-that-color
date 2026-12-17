import SwiftUI
import AVFoundation
import simd

// MARK: - V2 · Hold it up
// The screen is both the light source and the result. The person holds an object close to the front camera.
// 1 · Hold it still    (screen keeps the previous colour, auto exposure settles)
// 2 · Lighting it      (screen full white, max brightness) → exposure locked → frame L
// 3 · Reading the room (screen near-black) → frame A (room light only)
// 4 · Reading its color(screen white again) → frame L2, must agree with L (the object didn't move)
// Object colour = (L − A) / exposure, divided by the screen-white reference W → reflectance → sRGB.
// 5 · Got it → the colour pours out of the camera until it fills the display.

/// Pure maths for the flash/no-flash difference. Inputs are mean linear-light RGB of the centre crop.
enum ScreenFlashMath {
    /// `lit` and `ambient` share one exposure. `white` is the screen-white reference in the same units (per unit exposure
    /// when `exposure` is given). Returns linear reflectance 0…1, chromaticity kept when brighter than the reference.
    static func reflectance(lit: SIMD3<Double>, ambient: SIMD3<Double>, exposure: Double = 1,
                            white: SIMD3<Double> = .init(repeating: 1), whiteReflectance: Double = 1) -> SIMD3<Double> {
        let diff = simd_max(lit - ambient, .zero) / max(exposure, 1e-9)
        let r = diff / simd_max(white, .init(repeating: 1e-9)) * whiteReflectance
        let peak = max(r.x, max(r.y, r.z))
        return peak > 1 ? r / peak : r
    }
    /// Without a calibration there is no absolute reference: keep the hue and saturation of the difference and assume a
    /// mid lightness. The result is marked "not calibrated".
    static func uncalibrated(lit: SIMD3<Double>, ambient: SIMD3<Double>) -> SIMD3<Double> {
        let diff = simd_max(lit - ambient, .zero)
        let lum = 0.2126 * diff.x + 0.7152 * diff.y + 0.0722 * diff.z
        guard lum > 1e-6 else { return .zero }
        let r = diff / lum * 0.22
        let peak = max(r.x, max(r.y, r.z))
        return peak > 1 ? r / peak : r
    }
    /// Too much room light: the screen's own contribution is a small part of the signal.
    static func ambientTooHigh(lit: SIMD3<Double>, ambient: SIMD3<Double>) -> Bool {
        let l = lit.x + lit.y + lit.z, a = ambient.x + ambient.y + ambient.z
        return l <= 0 || a / l > 0.6
    }
    /// The object moved: the two lit frames disagree by more than 8 % of the signal.
    static func unstable(_ a: SIMD3<Double>, _ b: SIMD3<Double>) -> Bool {
        simd_length(a - b) / max(simd_length(a), 1e-6) > 0.08
    }
    /// Not covering the camera: the lit frame shows the room's structure instead of a smooth, out-of-focus surface.
    static func notCovering(unevenness: Double) -> Bool { unevenness > 0.3 }
    static func srgb(_ lin: SIMD3<Double>) -> RGB {
        func g(_ c: Double) -> Double { let c = min(1, max(0, c)); return 255 * (c <= 0.0031308 ? 12.92 * c : 1.055 * pow(c, 1 / 2.4) - 0.055) }
        return RGB(g(lin.x), g(lin.y), g(lin.z))
    }
}

/// The ritual. Uses the real front camera when there is one; the simulator and UI tests get fixture colours.
@Observable @MainActor
final class ScreenFlashReader {
    enum Phase: Equatable { case idle, still, lighting, room, color, got, result, tooFar, tooBright }
    enum Calibration: Equatable { case none, running, done, failed(String) }

    var phase: Phase = .idle
    var progress: Double = 0
    var screen: Color = ScreenFlashReader.idleColor                // what the display shows right now
    var result: Tone?
    var resultTime: Date = .now
    var resultCalibrated = true
    var calibration: Calibration = .none
    var isCalibrated: Bool { ScreenWhite.saved != nil }
    var diagnostics = ""
    var reduceMotion = false
    var autoStart = true

    static let idleColor = Color(hex: "#ECEAF2")
    static let roomColor = Color(hex: "#0B0B0C")

    let meter: FrontLightMeter?
    private var savedBrightness: CGFloat?
    private var running = false
    private var watchTask: Task<Void, Never>?

    var simulate: [Tone] = [Tone(hex: "#403C45", name: "Plum Gray"), Tone(hex: "#F01C2E", name: "Signal Red"),
                            Tone(hex: "#F3E9D7", name: "Warm Ivory"), Tone(hex: "#8FB8A5", name: "Pale Weathered Copper Patina Green"),
                            Tone(hex: "#426B83", name: "Bay Blue")]
    private var next = 0

    init(useCamera: Bool = FrontLightMeter.isAvailable && !LaunchConfig.uiTest) {
        meter = useCamera ? FrontLightMeter() : nil
    }

    var isBusy: Bool { [.still, .lighting, .room, .color, .got].contains(phase) }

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

    // MARK: Camera lifecycle

    func appear() {
        meter?.start()
        startWatching()
    }
    func disappear() {
        watchTask?.cancel(); watchTask = nil
        meter?.stop()
        restoreBrightness()
    }

    /// Starts a reading by itself when something is brought close: the room light per unit exposure drops sharply and the
    /// picture turns smooth (an out-of-focus surface). Re-arms only after the object has been taken away again.
    private func startWatching() {
        guard let meter, watchTask == nil else { return }
        watchTask = Task { [weak self] in
            var baseline: Double?
            var coveredSince: CFTimeInterval?
            var armed = true
            while !Task.isCancelled {
                try? await Task.sleep(for: .milliseconds(100))
                guard let self else { return }
                guard self.autoStart, !self.running, self.calibration != .running, [.idle, .result, .tooFar, .tooBright].contains(self.phase),
                      let s = meter.latest.0 else { coveredSince = nil; continue }
                let level = 0.2126 * s.normalized.x + 0.7152 * s.normalized.y + 0.0722 * s.normalized.z
                let b = baseline ?? level
                let covered = level < b * 0.3 && s.unevenness < 0.18
                if !covered {
                    baseline = b * 0.9 + level * 0.1
                    if level > b * 0.6 { armed = true }
                    coveredSince = nil
                    continue
                }
                guard armed else { continue }
                let now = CACurrentMediaTime()
                if let since = coveredSince, now - since > 0.6 {
                    armed = false; coveredSince = nil
                    await self.read()
                } else if coveredSince == nil { coveredSince = now }
            }
        }
    }

    // MARK: Brightness

    private var screenRef: UIScreen? {
        UIApplication.shared.connectedScenes.compactMap { ($0 as? UIWindowScene)?.screen }.first
    }
    private func fullBrightness() {
        guard let s = screenRef else { return }
        if savedBrightness == nil { savedBrightness = s.brightness }
        s.brightness = 1
    }
    func restoreBrightness() {
        if let b = savedBrightness, let s = screenRef { s.brightness = b }
        savedBrightness = nil
    }

    // MARK: Reading

    private func fade(_ d: Double, _ c: Color, _ p: Double) {
        withAnimation(.linear(duration: d * (reduceMotion ? 1.4 : 1))) { screen = c; progress = p }
    }
    private func pause(_ s: Double) async { try? await Task.sleep(for: .seconds(s)) }
    private func announce(_ s: String) { UIAccessibility.post(notification: .announcement, argument: s) }
    private func set(_ p: Phase) { phase = p; announce(prompt.0) }

    struct Frames { var lit: FrameStats; var room: FrameStats; var lit2: FrameStats }

    /// The white → dark → white sequence. Returns nil when frames did not arrive.
    private func flashSequence(meter: FrontLightMeter) async -> Frames? {
        let f = reduceMotion ? 1.4 : 1.0
        meter.prepareForReading()
        set(.still); progress = 0
        withAnimation(.linear(duration: 0.9)) { progress = 0.33 }
        await pause(0.9)

        set(.lighting); fullBrightness()
        fade(0.26, .white, 0.5)
        await pause(0.26 * f + 0.15)
        var waited = 0.0
        while meter.isAdjustingExposure && waited < 0.7 { await pause(0.05); waited += 0.05 }
        await meter.lockExposure()
        guard let lit = await meter.capture(count: 4, settle: 0.1) else { return nil }

        set(.room)
        fade(0.2, Self.roomColor, 0.75)
        guard let room = await meter.capture(count: 4, settle: 0.2 * f + 0.12) else { return nil }

        set(.color)
        fade(0.18, .white, 0.92)
        guard let lit2 = await meter.capture(count: 4, settle: 0.18 * f + 0.12) else { return nil }
        return Frames(lit: lit, room: room, lit2: lit2)
    }

    func read() async {
        guard !running, calibration != .running else { return }
        running = true; defer { running = false }
        let previous = screen
        guard let meter else { await simulatedRead(); return }

        for attempt in 0..<3 {
            guard let fr = await flashSequence(meter: meter) else { fail(.tooFar, back: previous); return }
            diagnostics = Self.describe(fr); DiagnosticsLog.last = diagnostics
            if ScreenFlashMath.unstable(fr.lit.mean, fr.lit2.mean) {
                if attempt < 2 { screen = previous; continue }          // moved: restart at "Hold it still"
                fail(.tooFar, back: previous); return
            }
            if ScreenFlashMath.ambientTooHigh(lit: fr.lit.mean, ambient: fr.room.mean) {
                fail(ScreenFlashMath.notCovering(unevenness: fr.lit.unevenness) ? .tooFar : .tooBright, back: previous); return
            }
            if ScreenFlashMath.notCovering(unevenness: fr.lit.unevenness) { fail(.tooFar, back: previous); return }

            let lit = (fr.lit.mean + fr.lit2.mean) / 2
            let lin: SIMD3<Double>
            if let w = ScreenWhite.saved {
                lin = ScreenFlashMath.reflectance(lit: lit, ambient: fr.room.mean, exposure: fr.lit.exposure,
                                                  white: w.normalized, whiteReflectance: ScreenWhite.paperReflectance)
                resultCalibrated = true
            } else {
                lin = ScreenFlashMath.uncalibrated(lit: lit, ambient: fr.room.mean)
                resultCalibrated = false
            }
            await finish(Naming.tone(measured: ScreenFlashMath.srgb(lin)))
            return
        }
    }

    private func fail(_ p: Phase, back: Color) {
        meter?.releaseExposure()
        restoreBrightness()
        withAnimation(.linear(duration: 0.2)) { screen = back == .white ? Self.idleColor : back; progress = 0 }
        set(p)
        UINotificationFeedbackGenerator().notificationOccurred(.warning)
    }

    private func finish(_ tone: Tone) async {
        set(.got); progress = 1
        await pause(0.16)
        meter?.releaseExposure()
        restoreBrightness()
        resultTime = .now
        result = tone
        phase = .result                                       // FloodShape reveals; then the screen keeps the colour
        screen = tone.color
        announce("\(tone.name), code \(tone.hex.dropFirst().map(String.init).joined(separator: " "))")
    }

    private func simulatedRead() async {
        let f = reduceMotion ? 1.4 : 1.0
        set(.still); progress = 0
        withAnimation(.linear(duration: 0.9)) { progress = 0.33 }
        await pause(0.95)
        set(.lighting); fade(0.26, .white, 0.5); await pause(0.64 * f)
        set(.room); fade(0.2, Self.roomColor, 0.75); await pause(0.62 * f)
        set(.color); fade(0.18, .white, 0.92); await pause(0.56 * f)
        let tone = simulate[next % simulate.count]; next += 1
        resultCalibrated = true
        await finish(tone)
    }

    /// Shows an earlier colour again (the swatches on the right edge).
    func show(_ tone: Tone, at time: Date) {
        guard !isBusy else { return }
        resultTime = time; result = tone; phase = .result; screen = tone.color
    }

    // MARK: Calibration

    /// White paper over the camera, same white → dark → white sequence. Stores W = (L − A) / exposure.
    func calibrate() async {
        guard !running else { return }
        guard let meter else {
            calibration = .running; await pause(1.5)
            ScreenWhite.saved = ScreenWhite(normalized: .init(repeating: 1), date: .now); calibration = .done; return
        }
        running = true; calibration = .running
        defer { running = false; restoreBrightness(); meter.releaseExposure(); withAnimation(.linear(duration: 0.2)) { screen = Self.idleColor }; phase = .idle; progress = 0 }
        guard let fr = await flashSequence(meter: meter) else { calibration = .failed("The camera didn’t respond. Try again."); return }
        diagnostics = Self.describe(fr); DiagnosticsLog.last = diagnostics
        if ScreenFlashMath.notCovering(unevenness: fr.lit.unevenness) { calibration = .failed("Hold the paper closer so it covers the camera."); return }
        if ScreenFlashMath.unstable(fr.lit.mean, fr.lit2.mean) { calibration = .failed("The paper moved. Hold it still and try again."); return }
        if ScreenFlashMath.ambientTooHigh(lit: fr.lit.mean, ambient: fr.room.mean) { calibration = .failed("Too much light around it. Move away from the window or lamp."); return }
        let lit = (fr.lit.mean + fr.lit2.mean) / 2
        let w = simd_max(lit - fr.room.mean, .zero) / max(fr.lit.exposure, 1e-9)
        guard w.min() > 0 else { calibration = .failed("Couldn’t read the paper. Try again."); return }
        ScreenWhite.saved = ScreenWhite(normalized: w, date: .now)
        calibration = .done
        UINotificationFeedbackGenerator().notificationOccurred(.success)
    }

    static func describe(_ f: Frames) -> String {
        func v(_ s: SIMD3<Double>) -> String { String(format: "%.4f %.4f %.4f", s.x, s.y, s.z) }
        return """
        L  \(v(f.lit.mean))  unev \(String(format: "%.3f", f.lit.unevenness))  clip \(String(format: "%.2f", f.lit.clipped))
        A  \(v(f.room.mean))
        L2 \(v(f.lit2.mean))
        exposure \(String(format: "%.6f", f.lit.exposure))  W \(ScreenWhite.saved.map { v($0.normalized) } ?? "none")
        """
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
            let wob1 = sin(x / 37 + t * 9) * 12 * (1 - t)
            let wob2 = sin(x / 19 - t * 14) * 6 * (1 - t)
            let wob3 = sin(x / 71 - t * 5) * 18 * sin(t * .pi)
            let lift = t < 0.18 ? -60 * (1 - g) : 0
            let y = base + amp * g + (wob1 + wob2 + wob3) * g * 1.4 + lift
            p.addLine(to: CGPoint(x: x, y: max(0, y)))
            x -= 6
        }
        p.closeSubpath()
        return p
    }
}

struct HoldItUpView: View {
    @Environment(AppStore.self) private var store
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var reader = ScreenFlashReader()
    @State private var floodT: Double = 1
    @State private var floodColor: Color?
    @State private var showToday = false
    @Environment(Router.self) private var router
    /// No camera (simulator) or UI tests: readings are simulated, so no permission is needed.
    @State private var cameraAllowed: AVAuthorizationStatus = (LaunchConfig.uiTest || !FrontLightMeter.isAvailable) ? .authorized : AVCaptureDevice.authorizationStatus(for: .video)
    var switchToPoint: () -> Void
    var openSettings: () -> Void

    var body: some View {
        ZStack {
            reader.screen.ignoresSafeArea()
            if let c = floodColor {
                FloodShape(t: floodT).fill(c).ignoresSafeArea()
            }
            // the lens light under the Dynamic Island (off while reading the room: the screen must be dark then)
            RadialGradient(colors: [.white.opacity(0.95), .white.opacity(0)], center: .top, startRadius: 0, endRadius: 190)
                .frame(height: 220).frame(maxHeight: .infinity, alignment: .top).ignoresSafeArea().allowsHitTesting(false)
                .opacity(haloOpacity).animation(.linear(duration: 0.2), value: reader.phase).accessibilityHidden(true)
            if cameraAllowed == .denied || cameraAllowed == .restricted {
                accessOff
            } else {
                content
            }
        }
        .foregroundStyle(ink)
        .statusBarHidden(reader.isBusy)
        .persistentSystemOverlays(reader.isBusy ? .hidden : .automatic)
        .toolbar(reader.isBusy || floodColor != nil ? .hidden : .visible, for: .tabBar)
        .sensoryFeedback(.success, trigger: reader.result) { _, new in new != nil && store.settings.haptics }
        .onAppear {
            reader.reduceMotion = reduceMotion
            if cameraAllowed == .notDetermined {
                Task { _ = await AVCaptureDevice.requestAccess(for: .video); cameraAllowed = AVCaptureDevice.authorizationStatus(for: .video); if cameraAllowed == .authorized { start() } }
            } else if cameraAllowed == .authorized { start() }
        }
        .onDisappear { reader.disappear() }
        .onChange(of: scenePhase) { _, p in
            if p == .active, cameraAllowed == .authorized { reader.appear() } else if p != .active { reader.disappear() }
        }
        .onChange(of: reader.result) { _, t in
            guard let t else { return }
            store.addHeld(t, at: reader.resultTime, calibrated: reader.resultCalibrated)
            floodColor = t.color; floodT = 0
            withAnimation(reduceMotion ? .linear(duration: 0.2) : .easeInOut(duration: 1.15)) { floodT = 1 } completion: { floodColor = nil }
        }
        .sheet(isPresented: $showToday) { TodayView(held: store.heldToday) }
        .fullScreenCover(isPresented: Binding(get: { router.showCalibration }, set: { router.showCalibration = $0 })) { CalibrationSheet(reader: reader) }
        .contentShape(Rectangle())
        .onTapGesture { if [.idle, .tooFar, .tooBright].contains(reader.phase) { Task { await reader.read() } } }
        .accessibilityAction(named: "Read the color") { Task { await reader.read() } }
    }

    private func start() {
        reader.appear()
        if !reader.isCalibrated && !store.calibrationOffered && !LaunchConfig.uiTest {
            store.calibrationOffered = true
            router.showCalibration = true
        }
    }

    private var haloOpacity: Double {
        switch reader.phase { case .room: 0; case .result: 0.45; default: 0.9 }
    }

    private var ink: Color {
        guard let t = reader.result, reader.phase == .result else { return reader.phase == .room ? .white : Color(hex: "#111113") }
        return ColorMath.onColor(t.rgb)
    }

    @ViewBuilder private var content: some View {
        VStack(spacing: 0) {
            topBar
            Spacer()
            VStack(spacing: 12) {
                Text(reader.prompt.0).font(.title3.weight(.medium)).multilineTextAlignment(.center).contentTransition(.opacity)
                    .accessibilityAddTraits(.updatesFrequently)
                if reader.phase != .result {
                    ZStack(alignment: .leading) {
                        Capsule().fill(ink.opacity(0.18)).frame(width: 132, height: 1.5)
                        Capsule().fill(ink).frame(width: 132 * reader.progress, height: 1.5)
                    }
                    .accessibilityHidden(true)
                }
                if let sub = reader.prompt.1 { Text(sub).font(.subheadline).opacity(0.62).multilineTextAlignment(.center).frame(maxWidth: 280) }
                if reader.phase == .idle && !reader.isCalibrated {
                    Button("Calibrate for true colors") { router.showCalibration = true }.font(.footnote.weight(.semibold)).underline().padding(.top, 8).opacity(0.8)
                }
            }
            .padding(.horizontal, 24)
            .opacity(floodColor == nil ? 1 : 0)
            Spacer()
            if reader.phase == .result, let t = reader.result { resultPanel(t) }
        }
        .overlay(alignment: .topTrailing) { if reader.phase == .result && floodColor == nil { earlier.padding(.top, 64).padding(.trailing, 14) } }
    }

    @ViewBuilder private var topBar: some View {
        if reader.phase == .result {
            HStack {
                circleButton("square.stack", "Today’s colors") { showToday = true }
                Spacer()
                Text("Held up · front camera").font(.footnote.weight(.semibold)).padding(.horizontal, 12).padding(.vertical, 6)
                    .background(ink.opacity(0.1), in: Capsule())
                Spacer()
                circleButton("camera", "Point at it: use the rear camera for walls and far objects", action: switchToPoint)
            }
            .padding(.horizontal, 16).padding(.top, 8)
            .opacity(floodColor == nil ? 1 : 0)
        } else if !reader.isBusy {
            HStack {
                Spacer()
                Menu {
                    Button("Point at it", systemImage: "camera.viewfinder", action: switchToPoint)
                    Button("Today’s colors", systemImage: "square.stack") { showToday = true }
                    Button("Calibrate", systemImage: "scope") { router.showCalibration = true }
                    Button("Settings", systemImage: "gearshape", action: openSettings)
                } label: {
                    Image(systemName: "ellipsis").font(.body.weight(.semibold)).frame(width: 44, height: 44).background(ink.opacity(0.08), in: Circle())
                }
                .accessibilityLabel("More")
            }
            .padding(.horizontal, 16).padding(.top, 8)
        } else {
            Color.clear.frame(height: 52)
        }
    }

    private func circleButton(_ symbol: String, _ label: String, action: @escaping () -> Void) -> some View {
        Button(action: action) { Image(systemName: symbol).font(.body.weight(.semibold)).frame(width: 44, height: 44).background(ink.opacity(0.1), in: Circle()) }
            .accessibilityLabel(label)
    }

    /// Earlier colours held up today stack on the right edge; tap one to flood back to it.
    private var earlier: some View {
        let list = Array(store.heldToday.filter { $0.tone.hex != reader.result?.hex || $0.at != reader.resultTime }.prefix(6))
        return VStack(spacing: 8) {
            ForEach(list) { h in
                Button { reader.show(h.tone, at: h.at); floodColor = h.tone.color; floodT = 0
                    withAnimation(reduceMotion ? .linear(duration: 0.2) : .easeInOut(duration: 0.8)) { floodT = 1 } completion: { floodColor = nil }
                } label: {
                    RoundedRectangle(cornerRadius: 6, style: .continuous).fill(h.tone.color).frame(width: 22, height: 22)
                        .overlay(RoundedRectangle(cornerRadius: 6, style: .continuous).strokeBorder(ink.opacity(0.35), lineWidth: 1))
                        .frame(width: 44, height: 32).contentShape(Rectangle())
                }
                .accessibilityLabel("Show \(h.tone.name) again")
            }
        }
    }

    private func resultPanel(_ t: Tone) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(t.hex).font(.system(size: 44, weight: .semibold, design: .monospaced)).minimumScaleFactor(0.6).lineLimit(1)
                .textSelection(.enabled)
                .accessibilityLabel("\(t.name), code \(t.hex.dropFirst().map(String.init).joined(separator: " "))")
            Text(meta(t)).font(.footnote).opacity(0.72).fixedSize(horizontal: false, vertical: true).padding(.bottom, 14)
            HStack(spacing: 8) {
                chip("Copy", "doc.on.doc") { UIPasteboard.general.string = t.hex; store.show(Toast(text: "Copied \(t.hex)", symbol: "doc.on.doc")) }
                chip(store.isFavorite(t.hex) ? "Saved" : "Save", store.isFavorite(t.hex) ? "heart.fill" : "heart") { store.toggleFavorite(t, source: .camera) }
                Button { Task { await reader.read() } } label: { Text("Next").font(.subheadline.weight(.semibold)).frame(maxWidth: .infinity, minHeight: 48) }
                    .background(ink, in: Capsule()).foregroundStyle(t.color)
                    .accessibilityHint("Starts the next reading")
            }
        }
        .padding(.horizontal, 16).padding(.bottom, 8)
        .opacity(floodColor == nil ? 1 : 0)
    }
    private func meta(_ t: Tone) -> String {
        var p = [t.name, reader.resultTime.formatted(date: .omitted, time: .shortened), "held up"]
        if !reader.resultCalibrated { p.append("not calibrated") }
        return p.joined(separator: " · ")
    }
    private func chip(_ title: String, _ symbol: String, _ action: @escaping () -> Void) -> some View {
        Button(action: action) { Label(title, systemImage: symbol).font(.subheadline.weight(.semibold)).frame(maxWidth: .infinity, minHeight: 48) }
            .background(ink.opacity(0.12), in: Capsule())
    }

    private var accessOff: some View {
        VStack(spacing: 12) {
            Image(systemName: "camera").font(.title2).frame(width: 64, height: 64).background(ink.opacity(0.08), in: Circle())
            Text("Camera access is off").font(.title3.weight(.semibold))
            Text("Hold it up uses the front camera to read colors. Frames are analyzed on your iPhone and never saved.")
                .font(.body).opacity(0.7).multilineTextAlignment(.center)
            PrimaryButton(title: "Open iPhone Settings") { if let u = URL(string: UIApplication.openSettingsURLString) { UIApplication.shared.open(u) } }.padding(.top, 6)
            SecondaryButton(title: "Choose a photo instead", action: switchToPoint)
        }
        .padding(24)
    }
}

// MARK: - Calibration

struct CalibrationSheet: View {
    @Bindable var reader: ScreenFlashReader
    @Environment(\.dismiss) private var dismiss
    var body: some View {
        NavigationStack {
            VStack(alignment: .leading, spacing: 16) {
                Image(systemName: "doc.plaintext").font(.system(size: 40)).frame(width: 72, height: 72).background(Color.fill, in: Circle())
                Text("Calibrate once").font(.largeTitle.bold())
                Text("Your screen is the light. To know exactly how white it is, hold a plain sheet of white paper over the front camera, about a hand’s width away, and tap Start.")
                    .font(.body).foregroundStyle(Color.labelSecondary)
                Text("The screen will flash white, dark and white again. It takes two seconds and you only do it once.")
                    .font(.body).foregroundStyle(Color.labelSecondary)
                switch reader.calibration {
                case .running: Label("Hold the paper still…", systemImage: "hourglass").font(.headline)
                case .done: Label("Calibrated. Colors now read true to your screen.", systemImage: "checkmark.circle.fill").font(.headline).foregroundStyle(Color.success)
                case .failed(let why): Label(why, systemImage: "exclamationmark.triangle").font(.headline).foregroundStyle(Color.warning)
                case .none: EmptyView()
                }
                Spacer()
                if reader.calibration == .done {
                    PrimaryButton(title: "Done") { reader.calibration = .none; dismiss() }
                } else {
                    PrimaryButton(title: reader.calibration == .none ? "Start" : "Try again") { Task { await reader.calibrate() } }
                        .disabled(reader.calibration == .running)
                    SecondaryButton(title: "Not now") { reader.calibration = .none; dismiss() }.disabled(reader.calibration == .running)
                }
            }
            .padding(20)
            .foregroundStyle(reader.calibration == .running && reader.phase == .room ? Color.white : Color.primary)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background {
                // During calibration the whole screen becomes the light.
                if reader.calibration == .running { reader.screen.ignoresSafeArea() } else { Color(.systemBackground).ignoresSafeArea() }
            }
            .statusBarHidden(reader.calibration == .running)
            .toolbar(reader.calibration == .running ? .hidden : .visible, for: .navigationBar)
        }
        .interactiveDismissDisabled(reader.calibration == .running)
        .onAppear { reader.appear() }
    }
}

// MARK: - Today

/// Today: every colour held up today as a full-width band; make a palette from them.
struct TodayView: View {
    let held: [HeldTone]
    @Environment(AppStore.self) private var store
    @Environment(Router.self) private var router
    @Environment(\.dismiss) private var dismiss
    @State private var confirmClear = false
    var body: some View {
        NavigationStack {
            ScrollView {
                if held.isEmpty {
                    Text("Colors you hold up today appear here.").font(.body).foregroundStyle(.white.opacity(0.7)).padding(.top, 80)
                }
                VStack(spacing: 0) {
                    ForEach(held) { h in
                        VStack(alignment: .leading, spacing: 2) {
                            Text(h.tone.hex).font(.system(size: 24, weight: .semibold, design: .monospaced))
                            Text("\(h.tone.name) · \(h.at.formatted(date: .omitted, time: .shortened))").font(.caption).opacity(0.75)
                        }
                        .foregroundStyle(ColorMath.onColor(h.tone.rgb))
                        .frame(maxWidth: .infinity, minHeight: 112, alignment: .bottomLeading).padding(.horizontal, 20).padding(.bottom, 16)
                        .background(h.tone.color)
                        .contentShape(Rectangle())
                        .onTapGesture { dismiss(); router.push(.tone(h.tone)) }
                        .accessibilityElement(children: .combine).accessibilityAddTraits(.isButton)
                    }
                }
            }
            .background(Color(hex: "#0E0F11"))
            .navigationTitle("Today")
            .toolbar {
                ToolbarItem(placement: .confirmationAction) { Button("Done") { dismiss() } }
            }
            .safeAreaInset(edge: .bottom) {
                HStack(spacing: 10) {
                    Button { confirmClear = true } label: { Text("Clear").font(.headline).frame(maxWidth: .infinity, minHeight: 50) }
                        .background(.white.opacity(0.12), in: Capsule()).foregroundStyle(.white).disabled(held.isEmpty)
                    Button { dismiss(); router.editor = PaletteDraft(tones: uniqueTones) } label: { Text("Make palette").font(.headline).frame(maxWidth: .infinity, minHeight: 50) }
                        .background(.white, in: Capsule()).foregroundStyle(.black).disabled(held.isEmpty)
                }
                .padding(.horizontal, 16).padding(.vertical, 8)
            }
            .confirmationDialog("Clear today’s colors?", isPresented: $confirmClear, titleVisibility: .visible) {
                Button("Clear", role: .destructive) { store.clearHeldToday(); dismiss() }
            } message: { Text("Saved favorites and palettes are kept.") }
        }
        .preferredColorScheme(.dark)
    }
    private var uniqueTones: [Tone] {
        var seen = Set<String>(); return held.map(\.tone).filter { seen.insert($0.hex).inserted }
    }
}

#Preview("V2 / Hold it up / Idle") { HoldItUpView(switchToPoint: {}, openSettings: {}).environment(AppStore.preview).environment(Router()) }
#Preview("V2 / Flood shape") {
    VStack { ForEach([0.18, 0.45, 0.7], id: \.self) { t in FloodShape(t: t).fill(Color(hex: "#403C45")).frame(width: 130, height: 280).background(.white).border(.gray) } }
}
