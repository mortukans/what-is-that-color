import SwiftUI
import UIKit

/// One capture to celebrate: the colour that was just read, and what it is (spot, main colour of the frame, photo).
/// `frame(at:)` describes the whole effect as a function of time; `CaptureOverlay` turns it into Core Animation
/// keyframes that play in their own window, outside SwiftUI (SwiftUI-driven versions skipped on real devices).
struct CaptureReveal: Identifiable, Equatable {
    let id = UUID()
    var tone: Tone
    var label: String
    var reduceMotion = false
    static func == (a: Self, b: Self) -> Bool { a.id == b.id }

    // Timeline (seconds from start)
    static let pour = 0.8, textIn = 0.56, textFade = 0.32, hold = 0.95, exit = 0.3
    static let rmIn = 0.2, rmHold = 1.1, rmOut = 0.2
    var duration: Double { reduceMotion ? Self.rmIn + Self.rmHold + Self.rmOut : Self.textIn + Self.textFade + Self.hold + Self.exit }
    /// When the colour starts lifting away and the results show through.
    var fadeAt: Double { duration - (reduceMotion ? Self.rmOut : Self.exit) }
    var textAt: Double { reduceMotion ? 0 : Self.textIn }

    struct Frame { var t: Double; var text: Double; var opacity: Double; var scale: Double; var rim: Double }
    func frame(at e: Double) -> Frame {
        func clamp(_ x: Double) -> Double { min(1, max(0, x)) }
        if reduceMotion {
            let fadeIn = clamp(e / Self.rmIn), fadeOut = clamp((e - Self.rmIn - Self.rmHold) / Self.rmOut)
            return Frame(t: 1, text: 1, opacity: fadeIn * (1 - fadeOut), scale: 1, rim: 0)
        }
        let p = clamp(e / Self.pour)
        let t = p < 0.5 ? 2 * p * p : 1 - pow(-2 * p + 2, 2) / 2          // easeInOut
        let text = clamp((e - Self.textIn) / Self.textFade)
        let leave = clamp((e - Self.textIn - Self.textFade - Self.hold) / Self.exit)
        let leaveEased = leave * leave                                       // easeIn
        let rim = t < 0.8 ? 1 : max(0, (1 - t) / 0.2)
        return Frame(t: t, text: text, opacity: 1 - leaveEased, scale: 1 + 0.06 * leaveEased, rim: rim)
    }
}

/// Lifecycle log for the capture animation, readable in TestFlight builds (Settings › Capture animation log),
/// so a skipped pour on a real phone tells us which step went missing.
@MainActor enum RevealLog {
    private(set) static var lines: [String] = []
    private static let fmt: DateFormatter = { let f = DateFormatter(); f.dateFormat = "HH:mm:ss.SSS"; return f }()
    static func add(_ s: String) { lines.append("\(fmt.string(from: Date()))  \(s)"); if lines.count > 60 { lines.removeFirst(lines.count - 60) } }
}

/// TestFlight only: notes in the log whenever the main thread was blocked, so a "freeze" on a phone can be measured.
final class HangWatch: @unchecked Sendable {
    static let shared = HangWatch()
    private let queue = DispatchQueue(label: "hang-watch", qos: .userInteractive)
    private var timer: DispatchSourceTimer?
    private var waiting = false, suspended = false
    private var lastTick: CFTimeInterval = 0

    func start() {
        queue.async { [self] in
            guard timer == nil else { return }
            let t = DispatchSource.makeTimerSource(queue: queue)
            t.schedule(deadline: .now(), repeating: 0.1)
            t.setEventHandler { [weak self] in self?.tick() }
            timer = t
            t.resume()
        }
    }
    private func tick() {
        let now = CACurrentMediaTime()
        if lastTick > 0, now - lastTick > 1 { suspended = true }     // the whole app was paused by iOS, not a hang
        lastTick = now
        guard !waiting else { return }
        waiting = true; suspended = false
        DispatchQueue.main.async { [self] in
            let took = CACurrentMediaTime() - now
            queue.async { [self] in
                waiting = false
                guard took > 0.1, !suspended else { return }
                DispatchQueue.main.async { MainActor.assumeIsolated { RevealLog.add(String(format: "app blocked for %.2f s", took)) } }
            }
        }
    }
}

/// The capture pour's leading edge: a soft wave that comes down evenly across the whole top of the screen
/// (not out of the Dynamic Island). `t` is already eased by `CaptureReveal.frame(at:)`.
///
/// Only the thin wavy edge is a shape that changes; it rides on a plain rectangle that slides down. Redrawing one
/// screen-sized shape every frame made the pour stutter on phones.
enum CapturePour {
    /// How far above the edge's own origin the wavy strip reaches; the plain rectangle covers everything above it.
    static let overlap: CGFloat = 60
    /// Where the edge's origin is on screen.
    static func base(t: Double, height: CGFloat) -> CGFloat { -30 + t * (height + 64) }
    /// The edge, relative to `base`, from right to left.
    static func edge(t: Double, width W: CGFloat) -> [CGPoint] {
        var pts: [CGPoint] = []
        var x = W
        while x > -6 {
            let wave = (sin(x / 53 + t * 7) * 22 + sin(x / 23 - t * 11) * 8) * (1 - t) + sin(x / 97 + t * 3) * 12 * sin(t * .pi)
            pts.append(CGPoint(x: x, y: wave))
            x -= 6
        }
        return pts
    }
    static func strip(t: Double, width: CGFloat) -> CGPath {
        let p = CGMutablePath()
        p.move(to: CGPoint(x: -6, y: -overlap)); p.addLine(to: CGPoint(x: width, y: -overlap))
        for pt in edge(t: t, width: width) { p.addLine(to: pt) }
        p.closeSubpath()
        return p
    }
    static func rim(t: Double, width: CGFloat) -> CGPath {
        let p = CGMutablePath()
        p.addLines(between: edge(t: t, width: width))
        return p
    }
}

extension ScanSession {
    /// Starts the pour for a capture. It plays in `CaptureOverlay`'s own window; `reveal` mirrors whether it is up.
    func showReveal(tone: Tone, label: String, reduceMotion: Bool, haptics: Bool) {
        let r = CaptureReveal(tone: tone, label: label, reduceMotion: reduceMotion)
        RevealLog.add("start \(label) \(tone.hex)\(reduceMotion ? " (reduce motion)" : "")")
        reveal = r
        let onRetake: (() -> Void)? = source == .camera ? { [weak self] in self?.retake() } : nil
        CaptureOverlay.shared.play(r, haptics: haptics, onRetake: onRetake) { [weak self] in if self?.reveal == r { self?.reveal = nil } }
    }
    func endReveal(_ why: String) {
        CaptureOverlay.shared.cancel(why)
        reveal = nil
    }
}

/// Shutter / photo moment: the read colour pours down from the top with a glowing rim, fills the screen,
/// shows its code, then lifts away to reveal the results. About 2 s; a tap skips it. Reduce Motion: a short fade.
///
/// It runs in its own window above the whole app and is animated by Core Animation keyframes, so once started it
/// plays on the render server: SwiftUI updates, tab-bar changes, scanner rebuilds or a busy main thread can't drop it.
@MainActor final class CaptureOverlay {
    static let shared = CaptureOverlay()
    private var window: UIWindow?
    private var currentID: UUID?
    private var onEnd: (() -> Void)?

    func play(_ r: CaptureReveal, haptics: Bool, onRetake: (() -> Void)?, onEnd: @escaping () -> Void) {
        finish(nil)
        let scenes = UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }
        guard let scene = scenes.first(where: { $0.activationState == .foregroundActive }) ?? scenes.first else {
            RevealLog.add("no window scene, skipped"); onEnd(); return
        }
        let w = OverlayWindow(windowScene: scene)
        w.windowLevel = .alert + 1
        w.backgroundColor = .clear
        w.passThroughAt = CACurrentMediaTime() + r.fadeAt
        w.rootViewController = CaptureOverlayController(reveal: r, size: w.bounds.size) { [weak self] onRetakeButton in
            guard let self, self.currentID == r.id else { return }
            if onRetakeButton, let onRetake { self.finish("tapped Retake"); onRetake() } else { self.finish("tapped") }
        }
        w.isHidden = false
        window = w; currentID = r.id; self.onEnd = onEnd
        RevealLog.add("overlay on screen")
        if haptics {
            DispatchQueue.main.asyncAfter(deadline: .now() + r.textAt) { [weak self] in
                MainActor.assumeIsolated { if self?.currentID == r.id { UIImpactFeedbackGenerator(style: .light).impactOccurred() } }
            }
        }
        DispatchQueue.main.asyncAfter(deadline: .now() + r.duration + 0.05) { [weak self] in
            MainActor.assumeIsolated { if self?.currentID == r.id { self?.finish("finished") } }
        }
    }
    func cancel(_ why: String) { if window != nil { finish(why) } }
    private func finish(_ why: String?) {
        guard let w = window else { return }
        if let why { RevealLog.add("ended: \(why)") }
        w.isUserInteractionEnabled = false
        let wasKey = w.isKeyWindow
        w.isHidden = true; w.rootViewController = nil; window = nil; currentID = nil
        // Hand touches and focus straight back to the app's own window.
        if wasKey || w.windowScene?.keyWindow == nil || w.windowScene?.keyWindow === w {
            w.windowScene?.windows.first(where: { $0 !== w && !$0.isHidden && $0.windowLevel == .normal })?.makeKey()
        }
        let e = onEnd; onEnd = nil; e?()
    }
}

/// Never becomes the key window, so the app's own window keeps focus and touches the moment the pour ends.
final class OverlayWindow: UIWindow {
    override var canBecomeKey: Bool { false }
    /// From here on the results are showing through, so touches belong to the buttons underneath.
    var passThroughAt: CFTimeInterval = .infinity
    override func hitTest(_ point: CGPoint, with event: UIEvent?) -> UIView? {
        CACurrentMediaTime() >= passThroughAt ? nil : super.hitTest(point, with: event)
    }
}

/// Builds the pour once and hands every moment of it to Core Animation as keyframes sampled from `frame(at:)`.
final class CaptureOverlayController: UIViewController {
    private let reveal: CaptureReveal
    private let size: CGSize
    private let onTap: (_ onRetakeButton: Bool) -> Void

    init(reveal: CaptureReveal, size: CGSize, onTap: @escaping (_ onRetakeButton: Bool) -> Void) {
        self.reveal = reveal; self.size = size; self.onTap = onTap
        super.init(nibName: nil, bundle: nil)
    }
    required init?(coder: NSCoder) { fatalError("not used") }

    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = .clear
        view.isAccessibilityElement = true
        view.accessibilityLabel = "\(reveal.label): \(reveal.tone.name), \(reveal.tone.hex)"
        view.accessibilityHint = "Tap to see the results"
        view.accessibilityTraits = .button
        view.addGestureRecognizer(UITapGestureRecognizer(target: self, action: #selector(tap(_:))))
        build()
    }

    /// Any tap counts at once: on Retake it retakes, anywhere else it skips to the results. (The shutter's own touch
    /// belongs to the app window, so it can't reach this.)
    @objc private func tap(_ g: UITapGestureRecognizer) {
        onTap(Self.isRetake(g.location(in: view), safeTop: view.safeAreaInsets.top))
    }
    /// The top-left corner where the scanner's Retake button sits under the pour (16 pt in, 8 pt down, 44 pt tall).
    nonisolated static func isRetake(_ p: CGPoint, safeTop: CGFloat) -> Bool { p.x <= 130 && p.y <= safeTop + 64 }

    private func build() {
        let r = reveal, b = CGRect(origin: .zero, size: size)
        let stage = UIView(frame: b)
        view.addSubview(stage)

        // Everything that pours sits in one layer that only slides; its origin is the wave's `base`.
        let color = UIColor(r.tone.color).cgColor
        let pour = CALayer()
        pour.frame = b
        stage.layer.addSublayer(pour)
        let sheet = CALayer()
        sheet.backgroundColor = color
        sheet.frame = CGRect(x: 0, y: -b.height - 100, width: b.width, height: b.height + 100 - CapturePour.overlap + 1)
        pour.addSublayer(sheet)
        let strip = CAShapeLayer()
        strip.frame = b
        strip.fillColor = color
        pour.addSublayer(strip)

        var rims: [(CAShapeLayer, Double)] = []
        if !r.reduceMotion {
            for (width, alpha) in [(18.0, 0.22), (9.0, 0.35), (3.0, 0.95)] {   // soft glow under a bright line
                let l = CAShapeLayer()
                l.frame = b; l.fillColor = nil; l.strokeColor = UIColor.white.cgColor
                l.lineWidth = width; l.lineCap = .round; l.lineJoin = .round
                l.opacity = 0
                pour.addSublayer(l)
                rims.append((l, alpha))
            }
        }

        let ink = UIColor(ColorMath.onColor(r.tone.rgb))
        func label(_ text: String, _ font: UIFont, _ alpha: CGFloat, lines: Int = 1) -> UILabel {
            let l = UILabel()
            l.text = text; l.font = font; l.textColor = ink.withAlphaComponent(alpha); l.numberOfLines = lines
            l.adjustsFontForContentSizeCategory = false
            return l
        }
        let caption = label(r.label.uppercased(), .systemFont(ofSize: 12, weight: .semibold), 0.7)
        caption.attributedText = NSAttributedString(string: r.label.uppercased(), attributes: [.kern: 1.4, .font: UIFont.systemFont(ofSize: 12, weight: .semibold), .foregroundColor: ink.withAlphaComponent(0.7)])
        let hex = label(r.tone.hex, .monospacedSystemFont(ofSize: 56, weight: .semibold), 1)
        hex.adjustsFontSizeToFitWidth = true; hex.minimumScaleFactor = 0.5
        let name = label(r.tone.name, .systemFont(ofSize: 20, weight: .medium), 0.85, lines: 2)
        let desc = label(r.tone.descriptor, .systemFont(ofSize: 15), 0.65)
        let stack = UIStackView(arrangedSubviews: [caption, hex, name, desc])
        stack.axis = .vertical; stack.alignment = .leading; stack.spacing = 6
        stack.translatesAutoresizingMaskIntoConstraints = false
        stage.addSubview(stack)
        NSLayoutConstraint.activate([
            stack.leadingAnchor.constraint(equalTo: stage.leadingAnchor, constant: 24),
            stack.trailingAnchor.constraint(lessThanOrEqualTo: stage.trailingAnchor, constant: -24),
            stack.bottomAnchor.constraint(equalTo: stage.bottomAnchor, constant: -64),
        ])
        stage.layoutIfNeeded()

        // Sample the timeline at 60 fps and play it as linear keyframes.
        let n = max(2, Int((r.duration * 60).rounded(.up)))
        let times = (0...n).map { Double($0) / Double(n) }
        let frames = times.map { r.frame(at: $0 * r.duration) }
        func anim(_ key: String, _ values: [Any]) -> CAKeyframeAnimation {
            let a = CAKeyframeAnimation(keyPath: key)
            a.values = values
            a.keyTimes = times.map { NSNumber(value: $0) }
            a.duration = r.duration
            a.calculationMode = .linear
            a.fillMode = .both
            a.isRemovedOnCompletion = false
            return a
        }
        if r.reduceMotion {
            pour.backgroundColor = color
        } else {
            // The wave only needs new shapes while it is moving; after that nothing is redrawn.
            let pn = Int((CaptureReveal.pour * 60).rounded(.up))
            let pTimes = (0...pn).map { Double($0) / Double(pn) }
            let ts = pTimes.map { r.frame(at: $0 * CaptureReveal.pour).t }
            func pourAnim(_ key: String, _ values: [Any]) -> CAKeyframeAnimation {
                let a = anim(key, values)
                a.keyTimes = pTimes.map { NSNumber(value: $0) }
                a.duration = CaptureReveal.pour
                return a
            }
            pour.add(pourAnim("transform.translation.y", ts.map { CapturePour.base(t: $0, height: b.height) }), forKey: "pour")
            strip.path = CapturePour.strip(t: 1, width: b.width)
            strip.add(pourAnim("path", ts.map { CapturePour.strip(t: $0, width: b.width) }), forKey: "wave")
            let rimPaths = ts.map { CapturePour.rim(t: $0, width: b.width) }
            for (l, alpha) in rims {
                l.path = rimPaths.last
                l.add(pourAnim("path", rimPaths), forKey: "wave")
                l.add(anim("opacity", frames.map { alpha * $0.rim }), forKey: "rim")
            }
        }
        stack.layer.opacity = 0
        stack.layer.add(anim("opacity", frames.map { $0.text }), forKey: "text")
        stack.layer.add(anim("transform.translation.y", frames.map { 18 * (1 - $0.text) }), forKey: "rise")
        stage.layer.opacity = 0                                   // the end state, if the animations were ever dropped
        stage.layer.add(anim("opacity", frames.map { $0.opacity }), forKey: "fade")
        stage.layer.add(anim("transform.scale", frames.map { $0.scale }), forKey: "scale")
    }
}
