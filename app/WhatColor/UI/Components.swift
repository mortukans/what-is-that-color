import SwiftUI

// MARK: - Brand

/// The mark: lens ring with the palette strip emerging from its centre. Vector, scales with Dynamic Type when used inline.
struct LensMark: View {
    var mono = false
    var body: some View {
        Canvas { ctx, size in
            let s = min(size.width, size.height) / 120
            let ink = mono ? Color.primary : Color.brandInk
            ctx.stroke(Path(ellipseIn: CGRect(x: 14 * s, y: 28 * s, width: 56 * s, height: 56 * s)), with: .color(ink), lineWidth: 10 * s)
            var strip = Path()
            strip.move(to: CGPoint(x: 42 * s, y: 79 * s)); strip.addLine(to: CGPoint(x: 101 * s, y: 79 * s))
            strip.addArc(center: CGPoint(x: 101 * s, y: 90 * s), radius: 11 * s, startAngle: .degrees(-90), endAngle: .degrees(90), clockwise: false)
            strip.addLine(to: CGPoint(x: 42 * s, y: 101 * s)); strip.closeSubpath()
            if mono { ctx.fill(strip, with: .color(ink)) } else {
                ctx.clip(to: strip)
                let w = 59.0 / 3 * s
                for (i, c) in [Color.brandFog, .brandBay, .brandVermilion].enumerated() {
                    ctx.fill(Path(CGRect(x: 42 * s + Double(i) * w, y: 79 * s, width: w + 0.5, height: 22 * s)), with: .color(c))
                }
            }
            ctx.stroke(strip, with: .color(ink), lineWidth: 2.5 * s)
        }
        .aspectRatio(1, contentMode: .fit)
        .accessibilityHidden(true)
    }
}

// MARK: - Camera overlays

/// Two-tone target: 2 pt white ring between 1 pt black edges — survives white walls, black clothing and matching hues.
struct TwoToneTarget: View {
    var diameter: CGFloat = 34
    var body: some View {
        ZStack {
            Circle().strokeBorder(.black, lineWidth: 5)
            Circle().inset(by: 1).strokeBorder(.white, lineWidth: 3)
            Circle().fill(.white).frame(width: 3, height: 3).overlay(Circle().stroke(.black, lineWidth: 0.5))
        }
        .frame(width: diameter, height: diameter)
        .accessibilityHidden(true)
    }
}

/// Magnified view of the sampled area, lifted 150 pt above the finger (or below near the top edge).
struct SampleLoupe: View {
    let image: UIImage
    let point: CGPoint          // in image pixels
    let size: SampleSize
    var body: some View {
        let crop = CGRect(x: point.x - 18, y: point.y - 18, width: 36, height: 36)
        let cg = image.cgImage?.cropping(to: crop)
        ZStack {
            if let cg { Image(decorative: cg, scale: 1).resizable().interpolation(.none) }
            Rectangle().strokeBorder(.white, lineWidth: 1.5).frame(width: CGFloat(size.pixels) * 96 / 36, height: CGFloat(size.pixels) * 96 / 36)
                .overlay(Rectangle().strokeBorder(.black, lineWidth: 0.5))
        }
        .frame(width: 96, height: 96)
        .clipShape(Circle())
        .overlay(Circle().strokeBorder(.white, lineWidth: 3)).overlay(Circle().strokeBorder(.black.opacity(0.6), lineWidth: 0.5))
        .shadow(color: .black.opacity(0.3), radius: 8, y: 4)
        .accessibilityHidden(true)
    }
}

/// Floating readout over the camera. Name, code and chip change instantly (a cross-fade overlapped two names); height fixed for two-line names.
struct LiveReadout: View {
    let tone: Tone?
    var detail: String
    /// Scene: the top scene colours, so people see Scene reads the whole frame (not the centre).
    var strip: [Tone] = []
    var isFavorite: Bool
    var onFavorite: () -> Void
    var body: some View {
        HStack(spacing: 12) {
            Group { if let tone { SampleFill(tone: tone, corner: 12) } else { RoundedRectangle(cornerRadius: 12).fill(.gray.opacity(0.3)) } }
                .frame(width: 52, height: 52)
            VStack(alignment: .leading, spacing: 2) {
                Text(tone?.name ?? "Move over a color").font(.title3.weight(.semibold)).lineLimit(2).minimumScaleFactor(0.85)
                    .contentTransition(.identity)
                HStack(spacing: 6) {
                    Text(tone?.hex ?? "—").font(.footnote.monospaced()).lineLimit(1).fixedSize().accessibilityLabel("Code \(tone?.hex ?? "none")")
                    Text(detail).font(.footnote).lineLimit(1).minimumScaleFactor(0.6).foregroundStyle(.white.opacity(0.8))
                }
                if strip.count > 1 {
                    HStack(spacing: 0) { ForEach(Array(strip.enumerated()), id: \.offset) { _, t in Rectangle().fill(t.color) } }
                        .frame(width: 110, height: 8).clipShape(Capsule())
                        .overlay(Capsule().strokeBorder(.white.opacity(0.35), lineWidth: 0.5))
                        .padding(.top, 4).accessibilityHidden(true)
                        .transaction { $0.animation = nil }
                }
            }
            .frame(maxWidth: .infinity, minHeight: 56, alignment: .leading)
            FavoriteButton(isOn: isFavorite, action: onFavorite).foregroundStyle(.white)
        }
        .padding(12)
        .foregroundStyle(.white)
        .cameraGlass(RoundedRectangle(cornerRadius: 26, style: .continuous))
        .dynamicTypeSize(...DynamicTypeSize.accessibility1)
        .accessibilityElement(children: .contain)
        .accessibilityAction(named: "Read current color") {
            AccessibilityNotification.Announcement(tone.map { "\($0.name), \($0.descriptor.lowercased())" } ?? "No color yet").post()
        }
    }
}

// MARK: - Tones

struct ToneChip: View {
    let tone: Tone
    var size: CGFloat = 44
    var selected = false
    var body: some View {
        SampleFill(tone: tone, corner: size * 0.24).frame(width: size, height: size)
            .overlay { if selected { RoundedRectangle(cornerRadius: size * 0.24 + 4).strokeBorder(Color.ink, lineWidth: 2).padding(-4) } }
            .accessibilityHidden(true)
    }
}

struct ToneRow: View {
    let tone: Tone
    var share: Int? = nil
    var index: Int? = nil
    var isFavorite = false
    var trailing: AnyView? = nil
    var body: some View {
        HStack(spacing: 12) {
            if let index { Text("\(index)").font(.footnote.monospacedDigit()).foregroundStyle(Color.labelSecondary).frame(width: 18) }
            ToneChip(tone: tone, size: 36)
            VStack(alignment: .leading, spacing: 1) {
                Text(tone.name).font(.body).lineLimit(2)
                Text(tone.hex).font(.footnote.monospaced()).foregroundStyle(Color.labelSecondary)
                    .accessibilityLabel("Code \(tone.hex)")
            }
            Spacer(minLength: 8)
            if let share { Text("\(share)%").font(.body.monospacedDigit()).foregroundStyle(Color.labelSecondary) }
            if let trailing { trailing }
        }
        .frame(minHeight: 48)
        .accessibilityElement(children: .combine)
        .accessibilityLabel(toneAccessibilityLabel(tone, share: share, favorite: isFavorite))
    }
}

/// Proportional strip of measured coverage. Widths animate; fills never do. “Other” is a neutral hatched segment.
struct CoverageStrip: View {
    let result: SceneResult
    var height: CGFloat = 36
    var highlighted: Int? = nil
    var onTap: (Int) -> Void = { _ in }
    var body: some View {
        GeometryReader { geo in
            HStack(spacing: 0) {
                ForEach(Array(result.tones.enumerated()), id: \.element.id) { i, t in
                    Rectangle().fill(t.tone.color).transaction { $0.animation = nil }
                        .frame(width: geo.size.width * CGFloat(t.share) / 100)
                        .overlay { if highlighted == i { Rectangle().strokeBorder(Color.ink, lineWidth: 2) } }
                        .contentShape(Rectangle()).onTapGesture { onTap(i) }
                        .accessibilityLabel(toneAccessibilityLabel(t.tone, share: t.share))
                }
                if result.other > 0 {
                    Rectangle().fill(.fill.tertiary).overlay(Text("···").font(.caption2).foregroundStyle(.secondary))
                        .frame(width: geo.size.width * CGFloat(result.other) / 100)
                        .accessibilityLabel("Other, \(result.other) percent")
                }
            }
        }
        .frame(height: height)
        .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 12, style: .continuous).strokeBorder(Color.controlBorder.opacity(0.35), lineWidth: 0.5))
        .animation(.easeInOut(duration: 0.18), value: result.tones.map(\.share))
    }
}

/// Saved palette: equal bands in the user’s order. The first band can carry the lens notch (signature) on hero surfaces.
struct PaletteStrip: View {
    let tones: [Tone]
    var height: CGFloat = 120
    var corner: CGFloat = 18
    var highlighted: Int? = nil
    var onTap: (Int) -> Void = { _ in }
    var body: some View {
        HStack(spacing: 0) {
            ForEach(Array(tones.enumerated()), id: \.offset) { i, t in
                Rectangle().fill(t.color).transaction { $0.animation = nil }
                    .overlay { if highlighted == i { Rectangle().strokeBorder(Color.ink, lineWidth: 3).padding(1.5).overlay(Rectangle().strokeBorder(Color(.systemBackground), lineWidth: 1.5)) } }
                    .contentShape(Rectangle()).onTapGesture { onTap(i) }
                    .accessibilityLabel("\(i + 1). \(t.name)").accessibilityAddTraits(.isButton)
            }
        }
        .frame(height: height)
        .clipShape(RoundedRectangle(cornerRadius: corner, style: .continuous))
    }
}

// MARK: - Actions

struct FavoriteButton: View {
    let isOn: Bool
    let action: () -> Void
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    var body: some View {
        Button(action: action) {
            Image(systemName: isOn ? "heart.fill" : "heart").font(.title3)
                .symbolEffect(.bounce, value: reduceMotion ? false : isOn)
                .frame(width: 44, height: 44)
        }
        .buttonStyle(.plain)
        .sensoryFeedback(.success, trigger: isOn) { _, new in new }
        .accessibilityLabel(isOn ? "Remove from Favorites" : "Save to Favorites")
    }
}

struct CopyValueButton: View {
    let label: String
    let value: String
    @State private var copied = false
    var body: some View {
        Button {
            UIPasteboard.general.string = value; copied = true
            Task { try? await Task.sleep(for: .seconds(1.2)); copied = false }
        } label: {
            HStack {
                Text(label).foregroundStyle(.primary)
                Spacer()
                Text(value).font(.body.monospaced()).foregroundStyle(.primary)
                Image(systemName: copied ? "checkmark" : "doc.on.doc").foregroundStyle(Color.labelSecondary).frame(width: 24)
            }
            .frame(minHeight: 44)
        }
        .accessibilityLabel("Copy \(label) \(value)")
        .accessibilityHint(copied ? "Copied" : "")
    }
}

// MARK: - Palette preview (roles never reorder the saved tones)

struct PalettePreview: View {
    let palette: Palette
    var body: some View {
        let t = palette.tones; let r = t.isEmpty ? [0, 0, 0] : palette.usableRoles
        if t.isEmpty { EmptyView() } else {
            VStack(alignment: .leading, spacing: 8) {
                Text(palette.name).font(.title3.weight(.bold)).foregroundStyle(t[r[1]].color)
                Text("Background, heading and button roles.").font(.footnote).foregroundStyle(ColorMath.onColor(t[r[0]].rgb))
                Text("Button").font(.subheadline.weight(.semibold)).padding(.horizontal, 16).padding(.vertical, 8)
                    .background(t[r[2]].color, in: Capsule()).foregroundStyle(ColorMath.onColor(t[r[2]].rgb))
            }
            .padding(16).frame(maxWidth: .infinity, alignment: .leading)
            .background(t[r[0]].color, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("Preview. Background \(t[r[0]].name), heading \(t[r[1]].name), button \(t[r[2]].name).")
        }
    }
}

// MARK: - States

struct EmptyState: View {
    let symbol: String, title: String, message: String
    var action: (String, () -> Void)? = nil
    var secondary: (String, () -> Void)? = nil
    var body: some View {
        // Very large text on a small phone doesn't fit: then it scrolls, so the buttons can always be reached.
        ViewThatFits(in: .vertical) { column; ScrollView { column } }
    }
    private var column: some View {
        VStack(spacing: 12) {
            Image(systemName: symbol).font(.title2).frame(width: 64, height: 64).background(Color.fill, in: Circle())
            Text(title).font(.title3.weight(.semibold)).multilineTextAlignment(.center)
            Text(message).font(.body).foregroundStyle(Color.labelSecondary).multilineTextAlignment(.center)
            if let action { PrimaryButton(title: action.0, action: action.1).padding(.top, 6) }
            if let secondary { SecondaryButton(title: secondary.0, action: secondary.1) }
        }
        .padding(24).frame(maxWidth: .infinity)
    }
}

/// Camera denied / restricted / interrupted. Photo import always stays available.
struct AccessNotice: View {
    enum Kind { case denied, restricted, interrupted }
    let kind: Kind
    var choosePhoto: () -> Void
    var retry: () -> Void = {}
    var body: some View {
        switch kind {
        case .denied:
            EmptyState(symbol: "camera", title: "Camera access is off", message: "You can still choose photos to analyze. To scan live, allow camera access in Settings.",
                       action: ("Choose photo", choosePhoto), secondary: ("Open iPhone Settings", { if let u = URL(string: UIApplication.openSettingsURLString) { UIApplication.shared.open(u) } }))
        case .restricted:
            EmptyState(symbol: "lock", title: "Camera not available", message: "This iPhone restricts camera use. Photos still work.", action: ("Choose photo", choosePhoto))
        case .interrupted:
            EmptyState(symbol: "exclamationmark.triangle", title: "Camera paused", message: "Another app is using the camera, or the session was interrupted.",
                       action: ("Choose photo", choosePhoto), secondary: ("Try again", retry))
        }
    }
}

struct PrimaryButton: View {
    let title: String; var symbol: String? = nil; let action: () -> Void
    var body: some View {
        Button(action: action) { Label { Text(title) } icon: { if let symbol { Image(systemName: symbol) } }
            .font(.headline).frame(maxWidth: .infinity, minHeight: 50) }
            .background(Color.ink, in: Capsule()).foregroundStyle(Color.onInk)
    }
}
struct SecondaryButton: View {
    let title: String; var symbol: String? = nil; let action: () -> Void
    var body: some View {
        Button(action: action) { Label { Text(title) } icon: { if let symbol { Image(systemName: symbol) } }
            .font(.headline).frame(maxWidth: .infinity, minHeight: 50) }
            .background(Color.fill, in: Capsule()).foregroundStyle(.primary)
    }
}

struct NextReleaseBadge: View {
    var body: some View {
        Text("NEXT RELEASE").font(.caption2.weight(.bold)).padding(.horizontal, 6).padding(.vertical, 3)
            .background(Color.warningTint, in: RoundedRectangle(cornerRadius: 5)).foregroundStyle(Color.warning)
            .accessibilityLabel("Next release feature")
    }
}

struct ToastView: View {
    let toast: Toast
    var dismiss: () -> Void
    var body: some View {
        HStack(spacing: 10) {
            Image(systemName: toast.symbol)
            Text(toast.text).font(.subheadline.weight(.semibold)).lineLimit(1)
            if let v = toast.view { Button("View") { v(); dismiss() }.font(.subheadline.weight(.semibold)) }
            if let u = toast.undo { Button("Undo") { withAnimation(Motion.undo) { u() }; dismiss() }.font(.subheadline.weight(.semibold)) }
        }
        .padding(.horizontal, 16).frame(minHeight: 44)
        .glass(Capsule())
        .accessibilityElement(children: .contain)
        .task(id: toast.id) {
            // A newer toast cancels this wait; the old one must not take the new one (and its Undo) away with it.
            do { try await Task.sleep(for: .seconds(4)) } catch { return }
            dismiss()
        }
    }
}

// MARK: - Previews

#Preview("Components") {
    let f = Naming.fixtures
    ScrollView {
        VStack(spacing: 20) {
            LensMark().frame(width: 120)
            ZStack { Image(systemName: "photo").resizable().foregroundStyle(.gray); TwoToneTarget() }.frame(width: 80, height: 80)
            LiveReadout(tone: f["tomato"], detail: "9 × 9 px", isFavorite: true, onFavorite: {}).background(.brown)
            ToneRow(tone: f["patina"]!, share: 12, index: 1)
            CoverageStrip(result: SceneResult(kind: .multi, tones: zip(WelcomeArt.strip, [62, 21, 12, 5]).map { SharedTone(tone: $0, share: $1) }, other: 0, isDark: false))
            PaletteStrip(tones: [f["tomato"]!, f["bay"]!, f["mist"]!], highlighted: 1)
            PalettePreview(palette: Palette(name: "Sunday in Riga", tones: [f["tomato"]!, f["bay"]!, f["mist"]!], roles: [2, 1, 0]))
            AccessNotice(kind: .interrupted, choosePhoto: {})
        }.padding()
    }
}
