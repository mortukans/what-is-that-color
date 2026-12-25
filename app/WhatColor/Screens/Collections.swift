import SwiftUI
import PhotosUI

// MARK: - 08 Favorites

struct FavoritesView: View {
    @Environment(AppStore.self) private var store
    @Environment(Router.self) private var router
    @Environment(\.dynamicTypeSize) private var typeSize
    @State private var query = ""
    @State private var selecting = false
    @State private var selection: [String] = []          // ordered: the palette keeps the selection order
    @State private var sortByName = false

    private var shown: [Favorite] {
        let q = query.trimmingCharacters(in: .whitespaces).lowercased()
        let f = store.favorites.filter { q.isEmpty || $0.tone.name.lowercased().contains(q) || $0.tone.hex.lowercased().contains(q) || $0.tone.family.contains(q) || $0.nickname.lowercased().contains(q) }
        return sortByName ? f.sorted { $0.tone.name < $1.tone.name } : f
    }

    var body: some View {
        Group {
            if store.favorites.isEmpty {
                EmptyState(symbol: "heart", title: "No favorites yet", message: "Keep a color you love. Tap the heart while scanning.", action: ("Open Scanner", { router.select(.scan) }))
            } else if shown.isEmpty {
                EmptyState(symbol: "magnifyingglass", title: "No matches", message: "Nothing matches “\(query)”.", secondary: ("Clear Search", { query = "" }))
            } else if typeSize.isAccessibilitySize {
                List(shown) { f in cellButton(f) { ToneRow(tone: f.tone, isFavorite: true) } }          // large text: list instead of grid
            } else {
                ScrollView {
                    LazyVGrid(columns: [GridItem(.flexible(), spacing: 12), GridItem(.flexible(), spacing: 12)], spacing: 16) {
                        ForEach(shown) { f in cellButton(f) { tile(f) } }
                    }.padding(16)
                }
            }
        }
        .contentMargins(.bottom, 96, for: .scrollContent)
        .navigationTitle("Favorites")
        .searchable(text: $query, prompt: "Search name, family or HEX")
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) { Button { sortByName.toggle() } label: { Image(systemName: "arrow.up.arrow.down") }.accessibilityLabel(sortByName ? "Sorted by name" : "Sorted by date") }
            ToolbarItem(placement: .topBarTrailing) { Button(selecting ? "Cancel" : "Select") { selecting.toggle(); selection = [] }.disabled(store.favorites.isEmpty) }
        }
        .safeAreaInset(edge: .bottom) {
            if selecting && !selection.isEmpty {
                HStack {
                    Text("\(selection.count) selected").font(.headline)
                    Spacer()
                    Button(role: .destructive) { store.removeFavorites(Set(selection)); selection = []; selecting = false } label: { Image(systemName: "trash") }.frame(width: 44, height: 44).accessibilityLabel("Remove from Favorites")
                    Button("Create palette") {
                        let tones = selection.compactMap { h in store.favorites.first { $0.tone.hex == h }?.tone }
                        router.editor = PaletteDraft(tones: tones); selecting = false; selection = []
                    }.font(.headline).padding(.horizontal, 18).frame(minHeight: 44).background(Color.ink, in: Capsule()).foregroundStyle(Color.onInk)
                }
                .padding(12).glass(RoundedRectangle(cornerRadius: 26)).padding(.horizontal, 12)
            }
        }
    }

    private func cellButton<C: View>(_ f: Favorite, @ViewBuilder _ c: () -> C) -> some View {
        Button {
            if selecting { if let i = selection.firstIndex(of: f.tone.hex) { selection.remove(at: i) } else { selection.append(f.tone.hex) } }
            else { router.push(.tone(f.tone)) }
        } label: { c() }
        .buttonStyle(.plain)
        .sensoryFeedback(.selection, trigger: selection)
        .accessibilityLabel(toneAccessibilityLabel(f.tone, favorite: true) + (selection.contains(f.tone.hex) ? ", selected \(selection.firstIndex(of: f.tone.hex)! + 1)" : ""))
    }
    private func tile(_ f: Favorite) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            SampleFill(tone: f.tone, corner: 16).frame(height: 110)
                .overlay(alignment: .topTrailing) {
                    if selecting {
                        let n = selection.firstIndex(of: f.tone.hex)
                        ZStack {
                            if n != nil { Circle().fill(Color.ink) } else { Circle().fill(.black.opacity(0.25)) }
                            Circle().strokeBorder(.white, lineWidth: 1.5)
                            if let n { Text("\(n + 1)").font(.footnote.bold()).foregroundStyle(.white) }
                        }
                        .frame(width: 26, height: 26)
                        .overlay(Circle().stroke(.black.opacity(0.35), lineWidth: 0.5).padding(-0.5))
                        .padding(6)
                    }
                }
                .overlay { if selection.contains(f.tone.hex) { RoundedRectangle(cornerRadius: 20).strokeBorder(Color.ink, lineWidth: 2).padding(-4) } }
            Text(f.nickname.isEmpty ? f.tone.name : f.nickname).font(.subheadline.weight(.semibold)).lineLimit(2)
            Text(f.tone.hex).font(.caption.monospaced()).foregroundStyle(Color.labelSecondary)
        }
    }
}

// MARK: - 10 Palettes

struct PalettesView: View {
    @Environment(AppStore.self) private var store
    @Environment(Router.self) private var router
    @State private var query = ""
    @State private var confirmDelete: Palette?
    var body: some View {
        let list = store.palettes.filter { query.isEmpty || $0.name.localizedCaseInsensitiveContains(query) }
        Group {
            if store.palettes.isEmpty {
                EmptyState(symbol: "square.stack", title: "No palettes yet", message: "Start with a photo or your favorite colors.",
                           action: ("Choose Photo", { router.select(.scan) }), secondary: ("New Palette", { router.editor = PaletteDraft(tones: []) }))
            } else {
                ScrollView { LazyVStack(spacing: 18) { ForEach(list) { p in
                    NavigationLink(value: Route.palette(p.id)) {
                        VStack(alignment: .leading, spacing: 6) {
                            PaletteStrip(tones: p.tones, height: 64, corner: 14)
                            HStack { VStack(alignment: .leading) { Text(p.name).font(.headline); Text(p.countText).font(.footnote).foregroundStyle(Color.labelSecondary) }; Spacer()
                                Menu { menu(p) } label: { Image(systemName: "ellipsis").frame(width: 44, height: 44) }.accessibilityLabel("More for \(p.name)") }
                        }
                    }
                    .buttonStyle(.plain).contextMenu { menu(p) }
                    .accessibilityLabel("\(p.name), \(p.countText): \(p.tones.map(\.name).joined(separator: ", "))")
                } }.padding(16) }
            }
        }
        .contentMargins(.bottom, 96, for: .scrollContent)
        .navigationTitle("Palettes")
        .searchable(text: $query, prompt: "Search palettes")
        .toolbar { ToolbarItem(placement: .primaryAction) { Button { router.editor = PaletteDraft(tones: []) } label: { Image(systemName: "plus") }.accessibilityLabel("New palette") } }
        .confirmationDialog("Delete “\(confirmDelete?.name ?? "")”?", isPresented: Binding(get: { confirmDelete != nil }, set: { if !$0 { confirmDelete = nil } }), titleVisibility: .visible) {
            Button("Delete", role: .destructive) { if let p = confirmDelete { store.delete(p.id) } }
        } message: { Text("This palette will be deleted. Your favorites are kept.") }
    }
    @ViewBuilder private func menu(_ p: Palette) -> some View {
        Button("Rename", systemImage: "pencil") { router.editor = PaletteDraft(editing: p) }
        Button("Duplicate", systemImage: "plus.square.on.square") { store.duplicate(p.id) }
        Button("Share", systemImage: "square.and.arrow.up") { router.export = p.id }
        Button("Delete", systemImage: "trash", role: .destructive) { confirmDelete = p }
    }
}

// MARK: - 11 Palette detail

struct PaletteDetailView: View {
    @Environment(AppStore.self) private var store
    @Environment(Router.self) private var router
    @Environment(\.dismiss) private var dismiss
    let id: Palette.ID
    @State private var highlighted: Int?
    @State private var confirmDelete = false
    var body: some View {
        if let p = store.palettes.first(where: { $0.id == id }) {
            ScrollViewReader { proxy in
                List {
                    Section {
                        VStack(alignment: .leading, spacing: 12) {
                            PaletteStrip(tones: p.tones, height: 150, highlighted: highlighted) { i in withAnimation(.easeOut(duration: 0.12)) { highlighted = i; proxy.scrollTo(i, anchor: .center) } }
                                .overlay(alignment: .bottomTrailing) {
                                    FillScreenChip { router.showFill(FillRequest(tones: p.tones, start: highlighted ?? 0, title: p.tones.count > 1 ? p.name : nil)) }.padding(10)
                                }
                            HStack {
                                SecondaryButton(title: "Share", symbol: "square.and.arrow.up") { router.export = p.id }
                                SecondaryButton(title: "Copy All HEX", symbol: "doc.on.doc") { UIPasteboard.general.string = p.tones.map(\.hex).joined(separator: "\n"); store.show(Toast(text: p.tones.count == 1 ? "Copied 1 code" : "Copied \(p.tones.count) codes", symbol: "doc.on.doc")) }
                            }
                        }
                        .buttonStyle(.borderless)          // a List row otherwise fires every button it contains
                        .listRowInsets(EdgeInsets()).listRowBackground(Color.clear)
                    } header: {
                        if !p.note.isEmpty {
                            Text(p.note).font(.subheadline).foregroundStyle(Color.labelSecondary).textCase(nil).padding(.bottom, 4)
                        }
                    }
                    Section {
                        ForEach(Array(p.tones.enumerated()), id: \.offset) { i, t in
                            Button { router.push(.tone(t)) } label: {
                                ToneRow(tone: t, index: i + 1, isFavorite: store.isFavorite(t.hex),
                                        trailing: AnyView(Button { UIPasteboard.general.string = t.hex } label: { Image(systemName: "doc.on.doc").frame(width: 44, height: 44) }.accessibilityLabel("Copy \(t.hex)")))
                            }
                            .buttonStyle(.plain).id(i).listRowBackground(highlighted == i ? Color.fill : Color(.secondarySystemGroupedBackground))
                        }
                    }
                    Section {
                        PalettePreview(palette: p).listRowInsets(EdgeInsets())
                    } header: {
                        HStack { Text("Preview"); Spacer(); Button("Swap roles") { swapRoles(p) }.font(.footnote.weight(.semibold)) }
                    } footer: {
                        Text("Background: \(p.tones[safe: p.usableRoles[0]]?.name ?? "") · Heading: \(p.tones[safe: p.usableRoles[1]]?.name ?? "") · Button: \(p.tones[safe: p.usableRoles[2]]?.name ?? ""). Swapping roles keeps the saved order.")
                    }
                    Button("Delete Palette", role: .destructive) { confirmDelete = true }
                }
            }
            .contentMargins(.bottom, 96, for: .scrollContent)
            .navigationTitle(p.name).navigationBarTitleDisplayMode(.large)
            .toolbar { Button("Edit") { router.editor = PaletteDraft(editing: p) } }
            .confirmationDialog("Delete “\(p.name)”?", isPresented: $confirmDelete, titleVisibility: .visible) {
                Button("Delete", role: .destructive) { store.delete(p.id); dismiss() }
            } message: { Text("This palette will be deleted. Your favorites are kept.") }
        } else {
            EmptyState(symbol: "square.stack", title: "Palette not found", message: "It may have been deleted.")
        }
    }
    private func swapRoles(_ p: Palette) {
        guard let i = store.palettes.firstIndex(where: { $0.id == p.id }) else { return }
        let n = max(1, p.tones.count); store.palettes[i].roles = p.usableRoles.map { ($0 + 1) % n }
    }
}

extension Array { subscript(safe i: Int) -> Element? { indices.contains(i) ? self[i] : nil } }

// MARK: - 12 Create & edit

@Observable final class PaletteDraft: Identifiable {
    let id = UUID()
    var editing: Palette.ID?
    var name: String
    var note: String
    var tones: [Tone]
    var roles: [Int]
    var triedSave = false
    let original: [Tone]
    private let originalText: [String]
    init(tones: [Tone]) {
        self.tones = tones; self.original = tones; self.note = ""; self.roles = Naming.autoRoles(tones)
        self.name = tones.count >= 2 ? "\(tones[0].name) & \(tones[1].name)" : ""
        originalText = []
    }
    init(editing p: Palette) { editing = p.id; name = p.name; note = p.note; tones = p.tones; original = p.tones; roles = p.roles; originalText = [p.name, p.note] }
    var isDirty: Bool { tones != original || (editing == nil ? !tones.isEmpty : [name, note] != originalText) }
    var nameError: Bool { triedSave && name.trimmingCharacters(in: .whitespaces).isEmpty }
    var tonesError: Bool { triedSave && tones.isEmpty }
}

struct PaletteEditorView: View {
    @Environment(AppStore.self) private var store
    @Environment(Router.self) private var router
    @Environment(\.dismiss) private var dismiss
    @Bindable var draft: PaletteDraft
    @State private var confirmDiscard = false
    @State private var saveFailed = false
    @State private var showManual = false
    @State private var showFavPicker = false
    @State private var showPhoto = false
    @State private var photoItem: PhotosPickerItem?
    var body: some View {
        NavigationStack {
            List {
                Section {
                    TextField("Palette name", text: $draft.name).font(.headline)
                    TextField("Add a note (optional)", text: $draft.note)
                } footer: { if draft.nameError { Label("Give the palette a name.", systemImage: "exclamationmark.triangle").foregroundStyle(Color.error) } }
                Section {
                    if draft.tones.isEmpty {
                        Text("Add at least one color").font(.footnote).frame(maxWidth: .infinity, minHeight: 44).foregroundStyle(Color.labelSecondary)
                    } else {
                        PaletteStrip(tones: draft.tones, height: 56, corner: 12).listRowInsets(EdgeInsets(top: 8, leading: 16, bottom: 8, trailing: 16))
                        ForEach(Array(draft.tones.enumerated()), id: \.element.hex) { i, t in
                            ToneRow(tone: t).contextMenu {
                                Button("Move Up", systemImage: "arrow.up") { move(i, i - 1) }.disabled(i == 0)
                                Button("Move Down", systemImage: "arrow.down") { move(i, i + 1) }.disabled(i == draft.tones.count - 1)
                                Button("Remove", systemImage: "minus.circle", role: .destructive) { _ = withAnimation { draft.tones.remove(at: i) } }
                            }
                            .accessibilityAction(named: "Move up") { move(i, i - 1) }
                            .accessibilityAction(named: "Move down") { move(i, i + 1) }
                        }
                        .onMove { from, to in withAnimation(Motion.reorderSettle) { draft.tones.move(fromOffsets: from, toOffset: to) } }
                        .onDelete { draft.tones.remove(atOffsets: $0) }
                    }
                } footer: {
                    if draft.tonesError { Label("Add at least one color.", systemImage: "exclamationmark.triangle").foregroundStyle(Color.error) }
                    else { Text("Bands are equal here because you choose the order.") }
                }
                Section("Add colors") {
                    Button("Favorites", systemImage: "heart") { showFavPicker = true }
                    Button("Sample Photo", systemImage: "photo") { showPhoto = true }
                    Button("Scan", systemImage: "camera.viewfinder") { dismiss(); router.select(.scan) }
                    Button("Enter HEX", systemImage: "number") { showManual = true }
                }
            }
            .environment(\.editMode, .constant(.active))           // drag handles always visible
            .sensoryFeedback(.impact(weight: .light), trigger: draft.tones.map(\.hex))
            .navigationTitle(draft.editing == nil ? "New Palette" : "Edit Palette").navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { if draft.isDirty { confirmDiscard = true } else { dismiss() } } }
                ToolbarItem(placement: .confirmationAction) { Button("Save", action: save).bold() }
            }
            .interactiveDismissDisabled(draft.isDirty)
            .confirmationDialog("Discard changes?", isPresented: $confirmDiscard, titleVisibility: .visible) {
                Button("Discard", role: .destructive) { dismiss() }; Button("Keep Editing", role: .cancel) {}
            } message: { Text("Your edits to this palette will be lost.") }
            .alert("Couldn’t save the palette", isPresented: $saveFailed) {
                Button("Cancel", role: .cancel) {}; Button("Try Again", action: save)
            } message: { Text("Your draft is safe. Try again in a moment.") }
            .sheet(isPresented: $showManual) { ManualToneSheet { t in if !draft.tones.contains(where: { $0.hex == t.hex }) { draft.tones.append(t) } } }
            .sheet(isPresented: $showFavPicker) { FavoritePickerSheet { ts in draft.tones += ts.filter { t in !draft.tones.contains { $0.hex == t.hex } } } }
            // Nested picker: cancelling returns here with the draft untouched.
            .photosPicker(isPresented: $showPhoto, selection: $photoItem, matching: .images, photoLibrary: .shared())
            .onChange(of: photoItem) { _, item in
                guard let item else { return }
                photoItem = nil
                Task {
                    let data = try? await item.loadTransferable(type: Data.self)
                    let found = await Task.detached(priority: .userInitiated) { () -> [Tone]? in      // a big photo would freeze the editor
                        guard let data, let raw = UIImage(data: data), let img = PhotoNormalizer.normalize(raw, maxSide: 1200), let px = PixelBuffer(img) else { return nil }
                        return Analyzer.analyse(px).tones.map(\.tone)
                    }.value
                    guard let found else {
                        store.show(Toast(text: "Couldn’t open this photo", symbol: "exclamationmark.triangle")); return
                    }
                    draft.tones += found.filter { t in !draft.tones.contains { $0.hex == t.hex } }
                }
            }
        }
    }
    private func move(_ a: Int, _ b: Int) {
        guard draft.tones.indices.contains(b) else { return }
        withAnimation(Motion.reorderSettle) { draft.tones.swapAt(a, b) }
    }
    private func save() {
        draft.triedSave = true
        guard !draft.nameError, !draft.tonesError else { return }
        var p = Palette(name: draft.name, note: draft.note, tones: draft.tones, roles: draft.editing == nil ? Naming.autoRoles(draft.tones) : draft.roles)
        if let id = draft.editing { p.id = id }
        do { let saved = try store.save(p); store.show(Toast(text: "Saved “\(saved.name)”", symbol: "checkmark.circle")); dismiss()
             if draft.editing == nil { router.select(.palettes); router.palettesPath.append(Route.palette(saved.id)) } }
        catch { saveFailed = true }
    }
}

// MARK: - 13 Enter HEX

struct ManualToneSheet: View {
    var add: (Tone) -> Void
    @Environment(\.dismiss) private var dismiss
    @State private var text = ""
    @State private var lastValid: String?
    @State private var color = Color(hex: "#C54B36")
    var body: some View {
        let valid = ColorMath.normalize(text)
        let shown = valid ?? (text.isEmpty ? nil : lastValid)
        NavigationStack {
            Form {
                Group {
                    if let shown { SampleFill(tone: Naming.tone(hex: shown), corner: 16) }
                    else {
                        RoundedRectangle(cornerRadius: 16, style: .continuous).strokeBorder(Color.controlBorder, style: StrokeStyle(lineWidth: 1.5, dash: [6, 5]))
                            .overlay(Text("Type a HEX or pick a color").font(.subheadline).foregroundStyle(Color.labelSecondary))
                    }
                }
                .frame(height: 120).listRowInsets(EdgeInsets()).listRowBackground(Color.clear)
                HStack {
                    ColorPicker("Picker", selection: $color, supportsOpacity: false).labelsHidden()
                    TextField("#C54B36", text: $text).font(.body.monospaced()).textInputAutocapitalization(.characters).autocorrectionDisabled()
                        .onChange(of: text) { _, n in if let v = ColorMath.normalize(n) { lastValid = v } }
                }
                if !text.isEmpty && valid == nil { Label("Enter a color like #C54B36.", systemImage: "exclamationmark.triangle").foregroundStyle(Color.error).font(.footnote) }
                else { Text("3 or 6 digits. Opacity isn’t used.").font(.footnote).foregroundStyle(Color.labelSecondary) }
                if let shown { Text("\(Naming.tone(hex: shown).name) · closest name").font(.footnote).foregroundStyle(Color.labelSecondary) }
            }
            .scrollContentBackground(.hidden)
            .background(Color(.systemGroupedBackground))
            .onChange(of: color) { _, c in
                let r = UIColor(c).cgColor.converted(to: CGColorSpace(name: CGColorSpace.sRGB)!, intent: .defaultIntent, options: nil)?.components ?? [0, 0, 0]
                text = ColorMath.hex(RGB(r[0] * 255, r[1] * 255, r[2] * 255))
            }
            .navigationTitle("Enter a Color").navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) { Button("Add") { if let v = valid { add(Naming.tone(hex: v)); dismiss() } }.disabled(valid == nil) }
            }
        }
        .presentationDetents([.medium, .large])
        .presentationBackground(Color(.systemGroupedBackground))
    }
}

// MARK: - 09 Add to palette

struct AddToPaletteSheet: View {
    @Environment(AppStore.self) private var store
    @Environment(Router.self) private var router
    @Environment(\.dismiss) private var dismiss
    let tones: [Tone]
    var body: some View {
        NavigationStack {
            List {
                Section { ForEach(tones) { ToneRow(tone: $0) } }
                Button { dismiss(); router.editor = PaletteDraft(tones: tones) } label: { Label("New palette", systemImage: "plus") }
                Section { ForEach(store.palettes) { p in
                    let has = tones.allSatisfy { t in p.tones.contains(t) }
                    Button { store.add(tones, to: p.id); dismiss() } label: {
                        HStack { PaletteStrip(tones: p.tones, height: 28, corner: 8).frame(width: 64)
                            VStack(alignment: .leading) { Text(p.name); if has { Text("Already added").font(.footnote).foregroundStyle(Color.labelSecondary) } }
                            Spacer(); if has { Image(systemName: "checkmark") } }
                    }.disabled(has).foregroundStyle(.primary)
                } }
            }
            .navigationTitle("Add to Palette").navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } } }
        }
        .presentationDetents([.medium, .large])
    }
}

struct FavoritePickerSheet: View {
    @Environment(AppStore.self) private var store
    @Environment(\.dismiss) private var dismiss
    var add: ([Tone]) -> Void
    @State private var picked: [Tone] = []
    var body: some View {
        NavigationStack {
            List(store.favorites) { f in
                Button { if let i = picked.firstIndex(of: f.tone) { picked.remove(at: i) } else { picked.append(f.tone) } } label: {
                    HStack { ToneRow(tone: f.tone); if picked.contains(f.tone) { Image(systemName: "checkmark.circle.fill") } }
                }.foregroundStyle(.primary)
            }
            .contentMargins(.bottom, 96, for: .scrollContent)
        .navigationTitle("Favorites").navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) { Button("Add \(picked.count)") { add(picked); dismiss() }.disabled(picked.isEmpty) }
            }
        }
    }
}

#Preview("08 / Favorites / Light") { NavigationStack { FavoritesView() }.environment(AppStore.preview).environment(Router()) }
#Preview("10 / Palettes / Dark") { NavigationStack { PalettesView() }.environment(AppStore.preview).environment(Router()).preferredColorScheme(.dark) }
#Preview("11 / Palette / Detail / Light") {
    let s = AppStore.preview; let f = Naming.fixtures
    let p = Palette(name: "Sunday in Riga", note: "Old Town, late afternoon.", tones: [f["tomato"]!, f["bay"]!, f["mist"]!], roles: Naming.autoRoles([f["tomato"]!, f["bay"]!, f["mist"]!]))
    s.palettes.insert(p, at: 0)
    return NavigationStack { PaletteDetailView(id: p.id) }.environment(s).environment(Router())
}
#Preview("12 / Editor / Light") {
    let f = Naming.fixtures
    return PaletteEditorView(draft: PaletteDraft(tones: [f["tomato"]!, f["bay"]!, f["mist"]!])).environment(AppStore.preview).environment(Router())
}
#Preview("13 / Enter HEX") { ManualToneSheet { _ in } }

extension Palette {
    /// "1 color", "4 colors".
    /// The saved roles, or automatic ones when the colours were edited since: a role may point past the end, or
    /// background and heading may be the same colour (invisible title) after adding to a one-colour palette.
    var usableRoles: [Int] {
        let ok = roles.count == 3 && roles.allSatisfy(tones.indices.contains) && (tones.count == 1 || roles[0] != roles[1])
        return ok ? roles : Naming.autoRoles(tones)
    }
    var countText: String { tones.count == 1 ? "1 color" : "\(tones.count) colors" }
}
