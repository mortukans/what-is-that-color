import SwiftUI

// MARK: - 16 Export & share

enum ExportKind: String, CaseIterable, Identifiable { case png = "PNG Card", hex = "HEX List"; var id: String { rawValue } }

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
    private func text(_ p: Palette) -> String {
        p.tones.map { "\($0.hex) \($0.name)" }.joined(separator: "\n")
    }
}

// MARK: - 18 Settings, help and access

struct SettingsView: View {
    @Environment(AppStore.self) private var store
    let cameraState: ScanSession.CameraState
    var calibrate: () -> Void = {}
    @State private var showDiagnostics = false
    var body: some View {
        @Bindable var store = store
        Form {
            Section {
                LabeledContent("Screen white", value: ScreenWhite.saved.map { "Calibrated \($0.date.formatted(date: .abbreviated, time: .omitted))" } ?? "Not calibrated")
                Button("Calibrate with white paper", action: calibrate)
            } header: { Text("Hold it up") } footer: {
                Text("Hold it up lights the object with your screen. Calibrating once with a plain sheet of white paper tells the app exactly how white your screen is.")
            }
            Section("Point at it") {
                Picker("Default mode", selection: $store.settings.defaultMode) { ForEach(ScanMode.allCases) { Text($0.rawValue).tag($0) } }
                Picker("Sample size", selection: $store.settings.sampleSize) { ForEach(SampleSize.allCases) { Text($0.rawValue).tag($0) } }
            }
            Section("Appearance") {
                Picker("Theme", selection: $store.settings.appearance) { ForEach(AppearanceSetting.allCases) { Text($0.rawValue).tag($0) } }
                Toggle("Haptics", isOn: $store.settings.haptics).tint(Color.success)
            }
            Section("Privacy") {
                Text("Color analysis happens on your iPhone. Camera frames are read in memory and never saved. Favorites and palettes are stored only on this device. A frozen frame is lost when you leave it.").font(.footnote)
                Button { if let u = URL(string: UIApplication.openSettingsURLString) { UIApplication.shared.open(u) } } label: {
                    LabeledContent("Camera access", value: cameraState == .ok ? "Allowed" : cameraState == .denied ? "Off" : cameraState == .restricted ? "Restricted" : "Not asked")
                }.foregroundStyle(.primary)
            }
            Section("How to get a better reading") {
                tip("Hold it close", "With Hold it up, keep the object about a hand’s width from the front camera so it covers it.")
                tip("Avoid strong light", "Bright windows and lamps drown out the screen’s light. Turn away or cup your hand around it.")
                tip("Avoid glare", "Tilt shiny objects so reflections leave the surface.")
                tip("Use Point at it for walls", "Large or far surfaces read better with the rear camera.")
                tip("Use Wide on textures", "Fabric, wood and grain read more evenly with a wider sample.")
            }
            Section {
                LabeledContent("Version", value: Self.version)
                if Self.isTestFlight { Button("Diagnostics") { showDiagnostics = true } }
            } footer: { Text("Camera readings vary with light and materials. For paint or print matching, compare against a physical sample.") }
        }
        .navigationTitle("Settings").navigationBarTitleDisplayMode(.inline)
        .sheet(isPresented: $showDiagnostics) { DiagnosticsView() }
    }
    static var version: String {
        let i = Bundle.main.infoDictionary
        return "\(i?["CFBundleShortVersionString"] as? String ?? "1.0") (\(i?["CFBundleVersion"] as? String ?? "1"))"
    }
    static var isTestFlight: Bool { Bundle.main.appStoreReceiptURL?.lastPathComponent == "sandboxReceipt" }
    private func tip(_ t: String, _ d: String) -> some View {
        Label { VStack(alignment: .leading, spacing: 2) { Text(t).font(.headline); Text(d).font(.footnote).foregroundStyle(Color.labelSecondary) } } icon: { Image(systemName: "info.circle") }
    }
}

/// TestFlight only: the raw numbers of the last Hold it up reading, to tune thresholds on real devices.
struct DiagnosticsView: View {
    var body: some View {
        NavigationStack {
            ScrollView {
                Text(DiagnosticsLog.last.isEmpty ? "No reading yet." : DiagnosticsLog.last).font(.footnote.monospaced()).textSelection(.enabled)
                    .frame(maxWidth: .infinity, alignment: .leading).padding()
            }
            .navigationTitle("Diagnostics").navigationBarTitleDisplayMode(.inline)
            .toolbar { ShareLink(item: DiagnosticsLog.last) }
        }
    }
}
enum DiagnosticsLog { nonisolated(unsafe) static var last = "" }

#Preview("16 / Export / Card") {
    let f = Naming.fixtures
    return PaletteCardView(palette: Palette(name: "Sunday in Riga", tones: [f["tomato"]!, f["bay"]!, f["mist"]!])).scaleEffect(0.35)
}
#Preview("18 / Settings / Dark") { NavigationStack { SettingsView(cameraState: .ok) }.environment(AppStore.preview).preferredColorScheme(.dark) }
