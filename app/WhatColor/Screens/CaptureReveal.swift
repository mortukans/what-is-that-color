import SwiftUI
import UIKit

/// One capture to celebrate: the colour that was just read, and what it is (spot, main colour of the frame, photo).
/// The whole effect is a pure function of the time since the overlay first appeared, so it cannot be lost to a
/// view rebuild, a cancelled task or a dropped implicit animation (all of which skipped the pour on real devices).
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

extension ScanSession {
    /// Starts the pour. The overlay lives at the app root (above tabs and scanner) and its clock starts on its first
    /// drawn frame (`revealAppeared`), so a slow first frame or a scanner rebuild can't eat the effect.
    /// A fallback clears it even if it is never drawn.
    func showReveal(tone: Tone, label: String, reduceMotion: Bool, haptics: Bool) {
        let r = CaptureReveal(tone: tone, label: label, reduceMotion: reduceMotion)
        revealHaptics = haptics
        reveal = r
        Task { @MainActor [weak self] in
            try? await Task.sleep(for: .seconds(r.duration + 3))
            if self?.reveal == r { self?.reveal = nil }
        }
    }

    /// Called by the overlay once, when it is first on screen; the timeline runs from here.
    func revealAppeared(_ r: CaptureReveal, at origin: Date) {
        let haptics = revealHaptics
        Task { @MainActor [weak self] in
            try? await Task.sleep(for: .seconds(max(0, r.textAt - Date().timeIntervalSince(origin))))
            if haptics, self?.reveal == r { UIImpactFeedbackGenerator(style: .light).impactOccurred() }
            try? await Task.sleep(for: .seconds(max(0, r.duration + 0.05 - Date().timeIntervalSince(origin))))
            if self?.reveal == r { self?.reveal = nil }
        }
    }
}

/// Shutter / photo moment: the read colour pours down from the top with a glowing rim, fills the screen,
/// shows its code, then lifts away to reveal the results. About 2 s; a tap skips it. Reduce Motion: a short fade.
struct CaptureRevealView: View {
    let reveal: CaptureReveal
    var onAppear: (Date) -> Void = { _ in }
    var onSkip: () -> Void
    @State private var origin: Date?

    private var ink: Color { ColorMath.onColor(reveal.tone.rgb) }

    var body: some View {
        TimelineView(.animation) { ctx in
            let f = reveal.frame(at: origin.map { max(0, ctx.date.timeIntervalSince($0)) } ?? 0)
            ZStack(alignment: .bottomLeading) {
                FloodShape(t: f.t).fill(reveal.tone.color)
                if !reveal.reduceMotion {
                    FloodEdge(t: f.t).stroke(.white, style: StrokeStyle(lineWidth: 14, lineCap: .round, lineJoin: .round))
                        .blur(radius: 10).opacity(0.75 * f.rim)
                    FloodEdge(t: f.t).stroke(.white, style: StrokeStyle(lineWidth: 3, lineCap: .round, lineJoin: .round))
                        .opacity(0.95 * f.rim)
                }
                VStack(alignment: .leading, spacing: 6) {
                    Text(reveal.label.uppercased()).font(.caption.weight(.semibold)).tracking(1.4).opacity(0.7)
                    Text(reveal.tone.hex).font(.system(size: 56, weight: .semibold, design: .monospaced))
                        .minimumScaleFactor(0.5).lineLimit(1)
                    Text(reveal.tone.name).font(.title3.weight(.medium)).opacity(0.85).lineLimit(2)
                    Text(reveal.tone.descriptor).font(.subheadline).opacity(0.65)
                }
                .foregroundStyle(ink)
                .padding(.horizontal, 24).padding(.bottom, 64)
                .opacity(f.text).offset(y: 18 * (1 - f.text))
                .dynamicTypeSize(...DynamicTypeSize.accessibility2)
            }
            .ignoresSafeArea()
            .compositingGroup()
            .opacity(f.opacity)
            .scaleEffect(f.scale)
        }
        .ignoresSafeArea()
        .contentShape(Rectangle())
        .onTapGesture { if let o = origin, Date().timeIntervalSince(o) > 0.5 { onSkip() } }   // no accidental skip right after the shutter
        .onAppear { if origin == nil { let now = Date(); origin = now; onAppear(now) } }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(reveal.label): \(reveal.tone.name), \(reveal.tone.hex)")
        .accessibilityHint("Tap to see the results")
        .accessibilityAddTraits(.isButton)
        .accessibilityAction { onSkip() }
        .transaction { $0.animation = nil }
    }
}
