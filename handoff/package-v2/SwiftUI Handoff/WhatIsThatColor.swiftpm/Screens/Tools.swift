import SwiftUI

// MARK: - 14 Pairings (next release)

struct HarmonyView: View {
    @Environment(Router.self) private var router
    let base: Tone
    @State private var kind: ColorMath.Harmony = .complementary
    @State private var locked: Set<Int> = [0]
    @State private var tones: [Tone] = []
    var body: some View {
        List {
            Section {
                Picker("Scheme", selection: $kind) { ForEach(ColorMath.Harmony.allCases) { Text($0.rawValue.capitalized).tag($0) } }.pickerStyle(.segmented)
                Text(blurb).font(.footnote).foregroundStyle(Color.labelSecondary)
                PaletteStrip(tones: tones, height: 72, corner: 14)
            }
            Section {
                ForEach(Array(tones.enumerated()), id: \.offset) { i, t in
                    HStack {
                        ToneRow(tone: t)
                        Text(i == 0 ? "Your color" : "Suggested").font(.caption).foregroundStyle(Color.labelSecondary)
                        Button { if locked.contains(i) { locked.remove(i) } else { locked.insert(i) } } label: { Image(systemName: locked.contains(i) ? "lock.fill" : "lock.open").frame(width: 44, height: 44) }
                            .disabled(i == 0).accessibilityLabel(locked.contains(i) ? "Unlock" : "Lock")
                    }
                }
            }
            Section("Sample design") { PalettePreview(palette: Palette(name: "Sunday Market", tones: tones, roles: Naming.autoRoles(tones))).listRowInsets(EdgeInsets()) }
            Button("Regenerate unlocked", systemImage: "sparkles") { regenerate(jitter: true) }
            Button("Save as new palette") { router.editor = PaletteDraft(tones: tones) }.bold()
        }
        .navigationTitle("Pairings").navigationBarTitleDisplayMode(.inline)
        .toolbar { ToolbarItem(placement: .principal) { HStack { Text("Pairings").font(.headline); NextReleaseBadge() } } }
        .onAppear { regenerate(jitter: false) }
        .onChange(of: kind) { regenerate(jitter: false) }
    }
    private var blurb: String {
        switch kind { case .complementary: "Opposite on the color wheel. Strong contrast."; case .analogous: "Neighbours on the wheel. Calm and related."
        case .monochrome: "One hue, several lightnesses."; case .triadic: "Three evenly spaced hues. Lively." }
    }
    private func regenerate(jitter: Bool) {
        let fresh = ColorMath.harmony(jitter ? ColorMath.rotate(base.hex, Double.random(in: -12...12)) : base.hex, kind).map(Naming.tone(hex:))
        tones = fresh.enumerated().map { i, t in i == 0 ? base : (locked.contains(i) && tones.indices.contains(i) ? tones[i] : t) }
    }
}

// MARK: - 15 Compare (next release)

struct CompareView: View {
    @State var a: Tone
    @State var b: Tone
    var body: some View {
        let r = ColorMath.contrast(a.rgb, b.rgb), pass = r >= 4.5     // unrounded threshold
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                HStack(spacing: 12) { side(a); side(b) }
                Button { withAnimation(.easeInOut(duration: 0.18)) { let t = a; a = b; b = t } } label: { Label("Swap", systemImage: "arrow.left.arrow.right").frame(maxWidth: .infinity, minHeight: 44) }
                    .background(Color.fill, in: Capsule())
                Text(ColorMath.describeDifference(a, b)).font(.body)
                VStack(alignment: .leading) { Text("Text in \(a.name) on \(b.name).").font(.subheadline); Text("Aa 123").font(.largeTitle.bold()) }
                    .foregroundStyle(a.color).padding(16).frame(maxWidth: .infinity, alignment: .leading).background(b.color, in: RoundedRectangle(cornerRadius: 16))
                Label { VStack(alignment: .leading) { Text(String(format: "%.2f : 1 · %@ AA for normal text", r, pass ? "Passes" : "Fails")).bold()
                        Text("The 4.5 : 1 threshold is checked without rounding. This check applies only to these two solid colors.") } } icon: {
                        Image(systemName: pass ? "checkmark.circle" : "exclamationmark.triangle") }
                    .font(.footnote).padding(12).background(pass ? Color.successTint : Color.warningTint, in: RoundedRectangle(cornerRadius: 12))
                    .foregroundStyle(pass ? Color.success : Color.warning)
            }.padding(16)
        }
        .toolbar { ToolbarItem(placement: .principal) { HStack { Text("Compare").font(.headline); NextReleaseBadge() } } }
        .navigationBarTitleDisplayMode(.inline)
    }
    private func side(_ t: Tone) -> some View {
        VStack(alignment: .leading, spacing: 4) { SampleFill(tone: t, corner: 16).frame(height: 110); Text(t.name).font(.headline); Text(t.hex).font(.footnote.monospaced()) }
    }
}

// MARK: - 16 Export & share

enum ExportKind: String, CaseIterable, Identifiable { case png = "PNG Card", hex = "HEX List", css = "CSS", swift = "SwiftUI"; var id: String { rawValue } }

/// The shared card. Signature: lens ring opens into the joined strip. No photo, date or notes are ever included.
struct PaletteCardView: View {
    let palette: Palette
    var names = true, codes = true
    var body: some View {
        VStack(alignment: .leading, spacing: 24) {
            Text(palette.name).font(.system(size: 54, weight: .semibold))
            ZStack(alignment: .topLeading) {
                Circle().stroke(Color.brandInk, lineWidth: 14).frame(width: 88, height: 88).offset(y: -66)
                UnevenRoundedRectangle(bottomTrailingRadius: 100, topTrailingRadius: 100)
                    .fill(.clear)
                    .background { HStack(spacing: 0) { ForEach(Array(palette.tones.enumerated()), id: \.offset) { _, t in Rectangle().fill(t.color) } } }
                    .clipShape(UnevenRoundedRectangle(bottomTrailingRadius: 100, topTrailingRadius: 100))
                    .overlay(UnevenRoundedRectangle(bottomTrailingRadius: 100, topTrailingRadius: 100).stroke(Color.brandInk, lineWidth: 5))
                    .frame(height: 200).padding(.leading, 44)
            }
            .padding(.top, 66)
            if names || codes {
                VStack(alignment: .leading, spacing: 20) { ForEach(Array(palette.tones.enumerated()), id: \.offset) { _, t in
                    HStack(spacing: 28) { SampleFill(tone: t, corner: 0).frame(width: 56, height: 56)
                        VStack(alignment: .leading, spacing: 4) { if names { Text(t.name).font(.system(size: 38, weight: .semibold)).lineLimit(1) }
                            if codes { Text(t.hex).font(.system(size: 32, design: .monospaced)).foregroundStyle(Color(hex: "#4A4E55")) } } }
                } }
            }
            Text("What is that color?").font(.system(size: 26, weight: .medium)).foregroundStyle(Color(hex: "#6A6E74"))
        }
        .foregroundStyle(Color.brandInk)
        .padding(72).frame(width: 1080, alignment: .leading)
        .background(Color(hex: "#F5F3EF"))
        .environment(\.colorScheme, .light)
    }
}

struct ExportSheet: View {
    @Environment(AppStore.self) private var store
    @Environment(\.dismiss) private var dismiss
    @Environment(\.displayScale) private var displayScale
    let paletteID: Palette.ID
    @State private var kind: ExportKind = .png
    @State private var names = true
    @State private var codes = true
    var body: some View {
        NavigationStack {
            if let p = store.palettes.first(where: { $0.id == paletteID }) {
                ScrollView {
                    VStack(alignment: .leading, spacing: 14) {
                        Picker("Format", selection: $kind) { ForEach(ExportKind.allCases) { Text($0.rawValue).tag($0) } }.pickerStyle(.segmented)
                        if kind == .png {
                            PaletteCardView(palette: p, names: names, codes: codes).scaleEffect(0.3, anchor: .topLeading)
                                .frame(width: 324, height: CGFloat(520 + (names || codes ? p.tones.count * 76 : 0)) * 0.3 + 40, alignment: .topLeading)
                                .clipShape(RoundedRectangle(cornerRadius: 14)).shadow(color: .black.opacity(0.12), radius: 10, y: 4)
                            Toggle("Show Names", isOn: $names).tint(Color.success)
                            Toggle("Show Codes", isOn: $codes).tint(Color.success)
                        } else {
                            Text(text(p)).font(.footnote.monospaced()).textSelection(.enabled).padding(12).frame(maxWidth: .infinity, alignment: .leading)
                                .background(Color(.secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 12))
                            if kind == .swift { Text("Advanced. Explicit sRGB components, so the values match exactly.").font(.footnote).foregroundStyle(Color.labelSecondary) }
                        }
                        Text("Exports never include the source photo, the date or private notes.").font(.footnote).foregroundStyle(Color.labelSecondary)
                        HStack {
                            SecondaryButton(title: "Copy", symbol: "doc.on.doc") { UIPasteboard.general.string = text(p) }.disabled(kind == .png)
                            if kind == .png, let img = render(p) {
                                ShareLink(item: Image(uiImage: img), preview: SharePreview(p.name, image: Image(uiImage: img))) { Label("Share", systemImage: "square.and.arrow.up").font(.headline).frame(maxWidth: .infinity, minHeight: 50) }
                                    .background(Color.ink, in: Capsule()).foregroundStyle(Color.onInk)
                            } else {
                                ShareLink(item: text(p)) { Label("Share", systemImage: "square.and.arrow.up").font(.headline).frame(maxWidth: .infinity, minHeight: 50) }
                                    .background(Color.ink, in: Capsule()).foregroundStyle(Color.onInk)
                            }
                        }
                    }.padding(16)
                }
                .navigationTitle("Export").navigationBarTitleDisplayMode(.inline)
                .toolbar { ToolbarItem(placement: .confirmationAction) { Button("Done") { dismiss() } } }
            }
        }
        .presentationDetents([.large])
    }
    @MainActor private func render(_ p: Palette) -> UIImage? {
        let r = ImageRenderer(content: PaletteCardView(palette: p, names: names, codes: codes)); r.scale = 1; return r.uiImage   // 1080 px wide
    }
    private func ident(_ n: String) -> String {
        let w = n.split(whereSeparator: { !$0.isLetter && !$0.isNumber }).map(String.init)
        return (w.first?.lowercased() ?? "tone") + w.dropFirst().map { $0.prefix(1).uppercased() + $0.dropFirst().lowercased() }.joined()
    }
    private func text(_ p: Palette) -> String {
        switch kind {
        case .png, .hex: return p.tones.map { "\($0.hex) \($0.name)" }.joined(separator: "\n")
        case .css: return ":root {\n" + p.tones.map { "  --\($0.name.lowercased().split(separator: " ").joined(separator: "-")): \($0.hex);" }.joined(separator: "\n") + "\n}"
        case .swift:
            return "import SwiftUI\n\nextension Color {\n" + p.tones.map { t in
                let c = t.rgb
                return String(format: "    static let %@ = Color(.sRGB, red: %.4f, green: %.4f, blue: %.4f) // %@", ident(t.name), Double(c.r) / 255, Double(c.g) / 255, Double(c.b) / 255, t.hex)
            }.joined(separator: "\n") + "\n}"
        }
    }
}

// MARK: - 17 Recents (next release)

struct RecentScansView: View {
    @Environment(AppStore.self) private var store
    @Environment(Router.self) private var router
    @State private var confirmClear = false
    var body: some View {
        @Bindable var store = store
        List {
            if !store.settings.keepRecents {
                Section {
                    Label("Recent scans are off. Favorites and palettes still work.", systemImage: "info.circle")
                    Toggle("Keep recent scans", isOn: $store.settings.keepRecents)
                } footer: { Text("When on, the last 30 freezes and imports are kept as color strips. Photos and live frames are never stored.") }
            } else if store.recents.isEmpty {
                Text("No recent scans yet.").foregroundStyle(Color.labelSecondary)
            } else {
                ForEach(store.recents) { r in
                    VStack(alignment: .leading, spacing: 6) {
                        CoverageStrip(result: SceneResult(kind: .multi, tones: zip(r.tones, r.shares).map { SharedTone(tone: $0, share: $1) }, other: r.other, isDark: false))
                        HStack { Text("\(r.source == .camera ? "Camera" : "Photo") · \(r.at.formatted(date: .omitted, time: .shortened))").font(.footnote).foregroundStyle(Color.labelSecondary)
                            Spacer()
                            Button("Save Palette") { router.editor = PaletteDraft(tones: r.tones) }.font(.footnote.weight(.semibold)) }
                    }
                    .swipeActions { Button("Delete", role: .destructive) { store.recents.removeAll { $0.id == r.id } } }
                }
                Button("Clear All", role: .destructive) { confirmClear = true }
            }
        }
        .toolbar { ToolbarItem(placement: .principal) { HStack { Text("Recent Scans").font(.headline); NextReleaseBadge() } } }
        .navigationBarTitleDisplayMode(.inline)
        .confirmationDialog("Clear all recent scans?", isPresented: $confirmClear, titleVisibility: .visible) { Button("Clear All", role: .destructive) { store.recents = [] } }
    }
}

// MARK: - 18 Settings, help and access

struct SettingsView: View {
    @Environment(AppStore.self) private var store
    let cameraState: ScanSession.CameraState
    var body: some View {
        @Bindable var store = store
        Form {
            Section("Scanning") {
                Picker("Default mode", selection: $store.settings.defaultMode) { ForEach(ScanMode.allCases) { Text($0.rawValue).tag($0) } }
                Picker("Sample size", selection: $store.settings.sampleSize) { ForEach(SampleSize.allCases) { Text($0.rawValue).tag($0) } }
                Picker("Code format", selection: $store.settings.codeFormat) { ForEach(CodeFormat.allCases) { Text($0.rawValue).tag($0) } }
            }
            Section("Appearance") {
                Picker("Theme", selection: $store.settings.appearance) { ForEach(AppearanceSetting.allCases) { Text($0.rawValue).tag($0) } }
                Toggle("Haptics", isOn: $store.settings.haptics).tint(Color.success)
            }
            Section("History") {
                Toggle("Keep recent scans", isOn: $store.settings.keepRecents).tint(Color.success)
                NavigationLink(value: Route.recents) { LabeledContent("Recent scans", value: "\(store.recents.count)") }
            }
            Section("Privacy") {
                Text("Color analysis happens on your iPhone. Favorites and palettes are stored only on this device. A frozen frame stays in memory until you leave it and is never saved to your photo library.").font(.footnote)
                Button { if let u = URL(string: UIApplication.openSettingsURLString) { UIApplication.shared.open(u) } } label: {
                    LabeledContent("Camera access", value: cameraState == .ok ? "Allowed" : cameraState == .denied ? "Off" : "Not asked")
                }.foregroundStyle(.primary)
            }
            Section("How to get a better reading") {
                tip("Avoid glare", "Tilt the phone so reflections leave the surface.")
                tip("Watch for shadows", "Your hand or phone can darken the color. Step aside.")
                tip("Mixed lighting", "Warm lamps and daylight together shift colors. Use one light source if you can.")
                tip("Use Wide on textures", "Fabric, wood and grain read more evenly with a wider sample.")
            }
            Section { LabeledContent("Version", value: "1.0 (1)") }
        }
        .navigationTitle("Settings").navigationBarTitleDisplayMode(.inline)
    }
    private func tip(_ t: String, _ d: String) -> some View {
        Label { VStack(alignment: .leading, spacing: 2) { Text(t).font(.headline); Text(d).font(.footnote).foregroundStyle(Color.labelSecondary) } } icon: { Image(systemName: "info.circle") }
    }
}

#Preview("14 / Pairings / Light") { NavigationStack { HarmonyView(base: Naming.fixtures["tomato"]!) }.environment(AppStore.preview).environment(Router()) }
#Preview("15 / Compare / Fails / Light") { NavigationStack { CompareView(a: Naming.fixtures["bay"]!, b: Naming.fixtures["mist"]!) } }
#Preview("16 / Export / Card") {
    let f = Naming.fixtures
    return PaletteCardView(palette: Palette(name: "Sunday in Riga", tones: [f["tomato"]!, f["bay"]!, f["mist"]!])).scaleEffect(0.35)
}
#Preview("18 / Settings / Dark") { NavigationStack { SettingsView(cameraState: .ok) }.environment(AppStore.preview).preferredColorScheme(.dark) }
