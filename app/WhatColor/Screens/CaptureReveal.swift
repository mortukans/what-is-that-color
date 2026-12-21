import SwiftUI
import UIKit

/// One capture to celebrate: the colour that was just read, and what it is (spot, main colour of the frame, photo).
/// The whole effect is a pure function of the time since `start`, so it cannot be lost to a view rebuild,
/// a cancelled task or a dropped implicit animation (all of which skipped the pour on real devices).
struct CaptureReveal: Identifiable, Equatable {
    let id = UUID()
    var tone: Tone
    var label: String
    var reduceMotion = false
    let start = Date()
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
    /// Starts the pour and owns its end: the session (not the view) clears it after `duration`, so it always plays out.
    func showReveal(tone: Tone, label: String, reduceMotion: Bool, haptics: Bool) {
        let r = CaptureReveal(tone: tone, label: label, reduceMotion: reduceMotion)
        reveal = r
        Task { @MainActor [weak self] in
            try? await Task.sleep(for: .seconds(r.textAt))
            if haptics, self?.reveal == r { UIImpactFeedbackGenerator(style: .light).impactOccurred() }
            try? await Task.sleep(for: .seconds(r.duration - r.textAt + 0.05))
            if self?.reveal == r { self?.reveal = nil }
        }
    }
}

/// Shutter / photo moment: the read colour pours down from the top with a glowing rim, fills the screen,
/// shows its code, then lifts away to reveal the results. About 2 s; a tap skips it. Reduce Motion: a short fade.
struct CaptureRevealView: View {
    let reveal: CaptureReveal
    var onSkip: () -> Void

    private var ink: Color { ColorMath.onColor(reveal.tone.rgb) }

    var body: some View {
        TimelineView(.animation) { ctx in
            let f = reveal.frame(at: ctx.date.timeIntervalSince(reveal.start))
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
        .onTapGesture { onSkip() }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(reveal.label): \(reveal.tone.name), \(reveal.tone.hex)")
        .accessibilityHint("Tap to see the results")
        .accessibilityAddTraits(.isButton)
        .accessibilityAction { onSkip() }
        .transaction { $0.animation = nil }
    }
}
