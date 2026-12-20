import SwiftUI

/// One capture to celebrate: the colour that was just read, and what it is (spot, main colour of the frame, photo).
struct CaptureReveal: Identifiable, Equatable {
    let id = UUID()
    var tone: Tone
    var label: String
    static func == (a: Self, b: Self) -> Bool { a.id == b.id }
}

/// Shutter / photo moment: the read colour pours down from the top with a glowing rim, fills the screen,
/// shows its code, then lifts away to reveal the results. About 2 s; a tap skips it. Reduce Motion: a short fade.
struct CaptureRevealView: View {
    let reveal: CaptureReveal
    var reduceMotion: Bool
    var haptics: Bool
    var onFinish: () -> Void

    @State private var t = 0.0
    @State private var shown = false
    @State private var showText = false
    @State private var leaving = false
    @State private var finished = false

    private var ink: Color { ColorMath.onColor(reveal.tone.rgb) }
    /// The rim burns bright while the colour is moving and fades as it settles.
    private var rim: Double { t < 0.8 ? 1 : max(0, (1 - t) / 0.2) }

    var body: some View {
        ZStack(alignment: .bottomLeading) {
            FloodShape(t: t).fill(reveal.tone.color)
            if !reduceMotion {
                FloodEdge(t: t).stroke(.white, style: StrokeStyle(lineWidth: 14, lineCap: .round, lineJoin: .round))
                    .blur(radius: 10).opacity(0.75 * rim)
                FloodEdge(t: t).stroke(.white, style: StrokeStyle(lineWidth: 3, lineCap: .round, lineJoin: .round))
                    .opacity(0.95 * rim)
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
            .opacity(showText ? 1 : 0).offset(y: showText ? 0 : 18)
            .dynamicTypeSize(...DynamicTypeSize.accessibility2)
        }
        .ignoresSafeArea()
        .compositingGroup()
        .opacity(leaving || (reduceMotion && !shown) ? 0 : 1)
        .scaleEffect(leaving && !reduceMotion ? 1.06 : 1)
        .contentShape(Rectangle())
        .onTapGesture { finish() }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(reveal.label): \(reveal.tone.name), \(reveal.tone.hex)")
        .accessibilityHint("Tap to see the results")
        .accessibilityAddTraits(.isButton)
        .accessibilityAction { finish() }
        .sensoryFeedback(.impact(weight: .light), trigger: showText) { _, new in haptics && new }
        .task { await run() }
    }

    private func run() async {
        if reduceMotion {
            t = 1
            withAnimation(.linear(duration: 0.2)) { shown = true; showText = true }
            try? await Task.sleep(for: .milliseconds(1100))
        } else {
            withAnimation(.easeInOut(duration: 0.8)) { t = 1 }
            try? await Task.sleep(for: .milliseconds(560))
            withAnimation(.smooth(duration: 0.32)) { showText = true }
            try? await Task.sleep(for: .milliseconds(950))
        }
        guard !Task.isCancelled else { return }
        finish()
    }

    private func finish() {
        guard !finished else { return }
        finished = true
        withAnimation(.easeIn(duration: reduceMotion ? 0.2 : 0.3)) { leaving = true } completion: { onFinish() }
    }
}
