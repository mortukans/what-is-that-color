import SwiftUI

/// What to show full screen: one saved colour, or a palette to swipe through.
struct FillRequest: Identifiable {
    let id = UUID()
    var tones: [Tone]
    var start = 0
    var title: String?          // palette name, nil for a single tone
}

/// The colour pours down from the Dynamic Island. Only the shape animates; the fill is the final colour from frame 0.
struct FloodShape: Shape {
    var t: Double                                           // 0…1
    var animatableData: Double { get { t } set { t = newValue } }
    func path(in r: CGRect) -> Path {
        var p = Path()
        p.move(to: .zero); p.addLine(to: CGPoint(x: r.width, y: 0))
        for pt in Self.edge(t: t, in: r) { p.addLine(to: pt) }
        p.closeSubpath()
        return p
    }

    /// The wavy leading edge, right to left. Shared with `FloodEdge` so the glowing rim sits exactly on the fill.
    static func edge(t: Double, in r: CGRect) -> [CGPoint] {
        let W = r.width, H = r.height, cx = W / 2
        let e = t < 0.5 ? 2 * t * t : 1 - pow(-2 * t + 2, 2) / 2
        let base = -40 + e * (H + 48)          // the edge reaches the bottom at t ≈ 1, so the pour lasts the full 0.9 s
        let amp = sin(min(1, t * 1.6) * .pi) * 170 + 40 * (1 - t)
        let sig = 40 + e * W * 0.9
        var pts: [CGPoint] = []
        var x = W
        while x >= 0 {
            let g = exp(-pow((x - cx) / sig, 2))
            let wob1 = sin(x / 37 + t * 9) * 12 * (1 - t)
            let wob2 = sin(x / 19 - t * 14) * 6 * (1 - t)
            let wob3 = sin(x / 71 - t * 5) * 18 * sin(t * .pi)
            let lift = t < 0.18 ? -60 * (1 - g) : 0
            let y = base + amp * g + (wob1 + wob2 + wob3) * g * 1.4 + lift
            pts.append(CGPoint(x: x, y: max(0, y)))
            x -= 6
        }
        if pts.last?.x != 0 { pts.append(CGPoint(x: 0, y: pts.last?.y ?? 0)) }
        return pts
    }
}

/// Just the leading edge of the pour, as an open line, for the bright rim of the capture reveal.
struct FloodEdge: Shape {
    var t: Double
    var animatableData: Double { get { t } set { t = newValue } }
    func path(in r: CGRect) -> Path {
        var p = Path()
        let pts = FloodShape.edge(t: t, in: r)
        guard let first = pts.first else { return p }
        p.move(to: first)
        for pt in pts.dropFirst() { p.addLine(to: pt) }
        return p
    }
}

/// "Fill screen": the display becomes one saved colour. Nothing is measured here.
struct FillScreenView: View {
    let request: FillRequest
    @Environment(AppStore.self) private var store
    @Environment(\.dismiss) private var dismiss
    @Environment(\.accessibilityReduceMotion) private var systemReduceMotion
    private var reduceMotion: Bool { systemReduceMotion || LaunchConfig.args.contains("-reduceMotion") }
    @State private var page: Int?
    @State private var pour: Double = 0
    @State private var revealed = false
    @State private var drag: CGFloat = 0

    private var index: Int { page ?? request.start }
    private var current: Tone { request.tones[min(max(0, index), request.tones.count - 1)] }
    private var ink: Color { ColorMath.onColor(current.rgb) }
    private var isPalette: Bool { request.tones.count > 1 }

    var body: some View {
        ZStack {
            if revealed { pages } else {
                // Opening: the first colour pours from the top. Reduce Motion: a 0.2 s cross-fade instead.
                FloodShape(t: pour).fill(current.color).ignoresSafeArea()
                    .opacity(reduceMotion ? pour : 1)
            }
        }
        .offset(y: max(0, drag))
        // Swipe down closes. Only vertical drags count, so sideways paging through a palette keeps working.
        .simultaneousGesture(DragGesture(minimumDistance: 20).onChanged { v in
            if abs(v.translation.height) > abs(v.translation.width) { drag = v.translation.height }
        }.onEnded { v in
            if v.translation.height > 120 && abs(v.translation.height) > abs(v.translation.width) { dismiss() }
            else { withAnimation(.spring(response: 0.3)) { drag = 0 } }
        })
        .statusBarHidden(false)
        .presentationBackground(.clear)
        .onAppear {
            page = request.start
            withAnimation(reduceMotion ? .linear(duration: 0.2) : .easeInOut(duration: 0.9)) { pour = 1 } completion: { revealed = true }
        }
    }

    private var pages: some View {
        GeometryReader { geo in
            ScrollView(.horizontal, showsIndicators: false) {
                LazyHStack(spacing: 0) {
                    ForEach(Array(request.tones.enumerated()), id: \.offset) { i, t in
                        t.color.containerRelativeFrame(.horizontal).id(i)
                            .transaction { $0.animation = nil }
                    }
                }
                .scrollTargetLayout()
            }
            .scrollTargetBehavior(.viewAligned)
            .contentMargins(.horizontal, isPalette ? 22 : 0, for: .scrollContent)
            .scrollPosition(id: $page)
            .scrollDisabled(!isPalette)
            .background(isPalette ? Color.black : current.color)
            .ignoresSafeArea()
            .overlay { chrome(width: geo.size.width) }
        }
    }

    private func chrome(width: CGFloat) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack {
                Button { dismiss() } label: { Image(systemName: "xmark").font(.body.weight(.semibold)).frame(width: 44, height: 44).background(ink.opacity(0.12), in: Circle()) }
                    .accessibilityLabel("Close")
                Spacer()
                if let title = request.title {
                    Text("\(title) · \(index + 1) of \(request.tones.count)").font(.footnote.weight(.semibold))
                        .padding(.horizontal, 12).padding(.vertical, 6).background(ink.opacity(0.1), in: Capsule())
                }
                Spacer()
                Color.clear.frame(width: 44, height: 44)
            }
            .padding(.horizontal, isPalette ? 30 : 16).padding(.top, 8)
            Spacer()
            Text("On-screen colour — screens aren’t paint").font(.subheadline.weight(.medium)).frame(maxWidth: .infinity)
            Spacer()
            VStack(alignment: .leading, spacing: 8) {
                Text(current.hex).font(.system(size: 44, weight: .semibold, design: .monospaced)).minimumScaleFactor(0.6).lineLimit(1)
                    .textSelection(.enabled)
                    .accessibilityLabel("\(current.name), code \(current.hex.dropFirst().map(String.init).joined(separator: " "))")
                Text(request.title.map { "\(current.name) · \($0)" } ?? current.name).font(.footnote).opacity(0.72)
                if isPalette {
                    HStack(spacing: 6) { ForEach(request.tones.indices, id: \.self) { i in Circle().fill(ink.opacity(i == index ? 0.9 : 0.3)).frame(width: 6, height: 6) } }
                        .frame(maxWidth: .infinity).padding(.top, 6).accessibilityHidden(true)
                }
                HStack(spacing: 8) {
                    chip("Copy", "doc.on.doc") { UIPasteboard.general.string = current.hex; store.show(Toast(text: "Copied \(current.hex)", symbol: "doc.on.doc")) }
                    chip(store.isFavorite(current.hex) ? "Saved" : "Save", store.isFavorite(current.hex) ? "heart.fill" : "heart") { store.toggleFavorite(current, source: .manual) }
                    Button { dismiss() } label: { Text("Done").font(.subheadline.weight(.semibold)).frame(maxWidth: .infinity, minHeight: 48) }
                        .background(ink, in: Capsule()).foregroundStyle(current.color)
                }
                .padding(.top, 8)
            }
            .padding(.horizontal, isPalette ? 30 : 16).padding(.bottom, 12)
        }
        .foregroundStyle(ink)
        .animation(.linear(duration: 0.12), value: index)
    }

    private func chip(_ title: String, _ symbol: String, _ action: @escaping () -> Void) -> some View {
        Button(action: action) { Label(title, systemImage: symbol).font(.subheadline.weight(.semibold)).frame(maxWidth: .infinity, minHeight: 48) }
            .background(ink.opacity(0.14), in: Capsule())
    }
}

/// Dark-glass "Fill screen" chip used on Tone detail and Palette detail.
struct FillScreenChip: View {
    var action: () -> Void
    var body: some View {
        Button(action: action) { Label("Fill screen", systemImage: "arrow.up.left.and.arrow.down.right").font(.footnote.weight(.semibold)).padding(.horizontal, 12).frame(height: 34) }
            .foregroundStyle(.white).cameraGlass(Capsule())
            .accessibilityHint("Shows the color on the whole screen")
    }
}

#Preview("Fill screen / palette") {
    let f = Naming.fixtures
    return FillScreenView(request: FillRequest(tones: [f["tomato"]!, f["bay"]!, f["mist"]!], start: 1, title: "Sunday in Riga")).environment(AppStore.preview)
}
