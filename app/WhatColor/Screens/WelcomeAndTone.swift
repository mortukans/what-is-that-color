import SwiftUI
import PhotosUI

// MARK: - 01 Welcome

struct WelcomeView: View {
    var useCamera: () -> Void
    var choosePhoto: (PhotosPickerItem) -> Void
    @State private var showPicker = false
    @State private var item: PhotosPickerItem?
    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                Image("wordmark").resizable().scaledToFit().frame(height: 36).accessibilityLabel("What is that color?")
                ZStack(alignment: .bottom) {
                    if let img = WelcomeArt.cafe { Image(uiImage: img).resizable().scaledToFill().frame(height: 300).clipped() }
                }
                .frame(maxWidth: .infinity)
                .clipShape(RoundedRectangle(cornerRadius: 24, style: .continuous))
                .accessibilityLabel("A red espresso cup on a pale café table by a blue window")
                PaletteStrip(tones: WelcomeArt.strip, height: 22, corner: 8).accessibilityHidden(true)
                Text("Find the colors around you.").font(.largeTitle.bold())
                Text("Point your camera or choose a photo. Color analysis happens on your iPhone.")
                    .font(.body).foregroundStyle(Color.labelSecondary)
                PrimaryButton(title: "Use camera", symbol: "camera", action: useCamera)
                    .accessibilityIdentifier("welcome.camera")
                SecondaryButton(title: "Choose photo", symbol: "photo") { showPicker = true }
            }
            .padding(16)
        }
        .photosPicker(isPresented: $showPicker, selection: $item, matching: .images, photoLibrary: .shared())
        .onChange(of: item) { _, i in if let i { choosePhoto(i) } }
    }
}

// MARK: - 07 Tone detail

struct ToneDetailView: View {
    @Environment(AppStore.self) private var store
    @Environment(Router.self) private var router
    let tone: Tone
    @State private var nickname = ""
    @State private var headerOffset: CGFloat = 0           // how far the header has scrolled up
    /// The header runs under the status bar: 240 pt of colour below it.
    private var topInset: CGFloat {
        (UIApplication.shared.connectedScenes.first as? UIWindowScene)?.keyWindow?.safeAreaInsets.top ?? 59
    }
    var body: some View {
        let rgb = tone.rgb, hsl = ColorMath.hsl(rgb)
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                SampleFill(tone: tone, corner: 0).frame(height: 240 + topInset)
                    .accessibilityLabel(toneAccessibilityLabel(tone, favorite: store.isFavorite(tone.hex)))
                    .onTapGesture(count: 2) { router.showFill(FillRequest(tones: [tone])) }
                    .overlay(alignment: .bottomTrailing) {
                        // Fades out over the first 48 pt of scroll so it never slides under the heart / share buttons.
                        let o = max(0, min(1, 1 - headerOffset / 48))
                        FillScreenChip { router.showFill(FillRequest(tones: [tone])) }.padding(12)
                            .opacity(o).allowsHitTesting(o > 0.05)
                    }
                    .onGeometryChange(for: CGFloat.self) { -$0.frame(in: .scrollView).minY } action: { headerOffset = max(0, $0) }
                VStack(alignment: .leading, spacing: 4) {
                    TextField("Add a nickname", text: $nickname).font(.subheadline)
                    Text("Closest name").font(.caption).foregroundStyle(Color.labelSecondary)
                    Text(tone.name).font(.title.weight(.semibold)).fixedSize(horizontal: false, vertical: true)   // long names wrap, never truncate
                    Text(tone.descriptor).font(.subheadline).foregroundStyle(Color.labelSecondary)
                }
                .padding(.horizontal, 16)
                VStack(spacing: 0) {
                    CopyValueButton(label: "HEX", value: tone.hex); Divider()
                    CopyValueButton(label: "RGB", value: "\(rgb.r), \(rgb.g), \(rgb.b)"); Divider()
                    CopyValueButton(label: "HSL", value: "\(hsl.h)°, \(hsl.s)%, \(hsl.l)%")
                }
                .padding(.horizontal, 16).background(Color(.secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 16)).padding(.horizontal, 16)
                section("Text on this color") {
                    HStack { contrastTile("Black", RGB(0, 0, 0)); contrastTile("White", RGB(255, 255, 255)) }
                }
                section("Darker and lighter") {
                    HStack(spacing: 8) { ForEach(ColorMath.variations(tone.hex), id: \.self) { h in
                        let t = Naming.tone(hex: h)
                        Button { router.push(.tone(t)) } label: { SampleFill(tone: t, corner: 10).frame(height: 52) }.accessibilityLabel("\(t.name), \(h)")
                    } }
                    Text("Generated values — not measured.").font(.footnote).foregroundStyle(Color.labelSecondary)
                }
                Text("Camera readings vary with light. For paint or print matching, compare against a physical sample.").font(.footnote).foregroundStyle(Color.labelSecondary).padding(.horizontal, 16)
                Color.clear.frame(height: 8)
            }
        }
        .background(Color(.systemGroupedBackground))
        .ignoresSafeArea(edges: .top)
        .contentMargins(.bottom, 16, for: .scrollContent)
        // Pinned bottom bar: the scroll content stops above it, so nothing hides behind the button.
        .safeAreaInset(edge: .bottom, spacing: 0) {
            PrimaryButton(title: "Add to palette", symbol: "plus") { router.addTo = [tone] }
                .padding(.horizontal, 16).padding(.vertical, 10)
                .frame(maxWidth: .infinity)
                .background(.bar)
                .overlay(alignment: .top) { Divider() }
        }
        .toolbar {
            ToolbarItem(placement: .primaryAction) { FavoriteButton(isOn: store.isFavorite(tone.hex)) { store.toggleFavorite(tone, source: .manual); saveNickname(nickname) } }
            ToolbarItem(placement: .primaryAction) { ShareLink(item: "\(tone.name) \(tone.hex)") { Image(systemName: "square.and.arrow.up") } }
        }
        .onAppear { nickname = store.favorites.first { $0.tone.hex == tone.hex }?.nickname ?? "" }
        .onChange(of: nickname) { _, n in saveNickname(n) }
    }
    /// A nickname belongs to a favorite; one typed before tapping the heart is kept for that moment.
    private func saveNickname(_ n: String) {
        guard let i = store.favorites.firstIndex(where: { $0.tone.hex == tone.hex }), store.favorites[i].nickname != n else { return }
        store.favorites[i].nickname = n
    }
    private func contrastTile(_ label: String, _ fg: RGB) -> some View {
        let r = ColorMath.contrast(fg, tone.rgb)
        return VStack(alignment: .leading, spacing: 2) { Text(label).font(.headline); Text(String(format: "%.2f : 1 · %@", r, r >= 4.5 ? "passes" : "fails")).font(.footnote.monospacedDigit()) }
            .foregroundStyle(Color(fg)).padding(12).frame(maxWidth: .infinity, alignment: .leading)
            .background(tone.color, in: RoundedRectangle(cornerRadius: 12)).overlay { if ColorMath.needsHairline(tone.rgb) { RoundedRectangle(cornerRadius: 12).strokeBorder(Color.controlBorder.opacity(0.5), lineWidth: 0.5) } }
            .accessibilityElement(children: .ignore).accessibilityLabel("\(label) text, contrast \(String(format: "%.2f", r)) to 1, \(r >= 4.5 ? "passes" : "fails") for normal text")
    }
    private func section<C: View>(_ t: String, @ViewBuilder _ c: () -> C) -> some View {
        VStack(alignment: .leading, spacing: 8) { Text(t.uppercased()).font(.footnote).foregroundStyle(Color.labelSecondary); c() }.padding(.horizontal, 16)
    }
}

#Preview("07 / Tone / Detail / Light") {
    NavigationStack { ToneDetailView(tone: Naming.fixtures["tomato"]!) }.environment(AppStore.preview).environment(Router())
}
#Preview("07 / Tone / Long name / Dark") {
    NavigationStack { ToneDetailView(tone: Naming.fixtures["patina"]!) }.environment(AppStore.preview).environment(Router()).preferredColorScheme(.dark)
}
#Preview("01 / Welcome / Light") { WelcomeView(useCamera: {}, choosePhoto: { _ in }) }
