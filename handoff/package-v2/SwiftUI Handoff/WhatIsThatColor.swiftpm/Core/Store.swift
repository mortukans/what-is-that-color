import SwiftUI
import Observation

/// Bundled stand-in photos and edge-case fixtures (original renders, see Asset Licenses).
enum SampleImage: String, CaseIterable, Identifiable, Codable {
    case cafe, holiday, flowers, night, accent, flat, split, white, black, mono, clear, broken
    var id: String { rawValue }
    var file: String? {
        switch self {
        case .cafe: "cafe.jpg"; case .holiday: "holiday.jpg"; case .flowers: "flowers.jpg"; case .night: "night.jpg"
        case .accent: "accent-wall.jpg"; case .flat: "flat-C54B36.png"; case .split: "half-blue-white.png"
        case .white: "pure-white.png"; case .black: "near-black.png"; case .mono: "flat-gray-mono.png"; case .clear: "transparent.png"
        case .broken: nil
        }
    }
    var label: String {
        switch self {
        case .cafe: "Café table"; case .holiday: "Harbour, holiday"; case .flowers: "Flower market"; case .night: "Street at night"
        case .accent: "Red wall"; case .flat: "Flat #C54B36 (screenshot)"; case .split: "Half blue, half white"; case .white: "Pure white"
        case .black: "Near black"; case .mono: "Flat monochrome"; case .clear: "Transparent PNG"; case .broken: "Damaged file"
        }
    }
    var isInCloud: Bool { self == .holiday }
    /// Staged shares for the untouched café frame (the design’s canonical numbers). Crops are measured live.
    var staged: [SharedTone]? {
        guard self == .cafe else { return nil }
        let f = Naming.fixtures
        return [SharedTone(tone: f["ivory"]!, share: 62), SharedTone(tone: f["bay"]!, share: 21), SharedTone(tone: f["tomato"]!, share: 12), SharedTone(tone: f["espresso"]!, share: 5)]
    }
    var image: UIImage? {
        guard let file else { return nil }
        let name = (file as NSString).deletingPathExtension, ext = (file as NSString).pathExtension
        guard let url = Bundle.module.url(forResource: name, withExtension: ext) ?? Bundle.module.url(forResource: name, withExtension: ext, subdirectory: "Samples") else { return nil }
        return UIImage(contentsOfFile: url.path)
    }
}

struct Toast: Identifiable, Equatable {
    let id = UUID()
    var text: String
    var symbol: String
    var undo: (() -> Void)?
    var view: (() -> Void)?
    static func == (a: Toast, b: Toast) -> Bool { a.id == b.id }
}

enum AppearanceSetting: String, CaseIterable, Codable, Identifiable { case auto = "Auto", light = "Light", dark = "Dark"; var id: String { rawValue } }
enum CodeFormat: String, CaseIterable, Codable, Identifiable { case hex = "HEX", rgb = "RGB", hsl = "HSL"; var id: String { rawValue } }
enum ScanMode: String, CaseIterable, Codable, Identifiable { case scene = "Scene", spot = "Spot"; var id: String { rawValue } }

struct Settings: Codable, Equatable {
    var defaultMode: ScanMode = .scene
    var sampleSize: SampleSize = .standard
    var codeFormat: CodeFormat = .hex
    var appearance: AppearanceSetting = .auto
    var haptics = true
    var keepRecents = false
}

enum StoreError: Error { case saveFailed }

/// Single source of truth for everything the person keeps. All data stays on device (Application Support/store.json).
@Observable @MainActor
final class AppStore {
    var favorites: [Favorite] = []
    var palettes: [Palette] = []
    var recents: [RecentScan] = []
    var settings = Settings() { didSet { persist() } }
    var hasCompletedWelcome = false { didSet { persist() } }
    var toast: Toast?
    /// Design/QA switch: the next save fails once so the recovery state can be reviewed.
    var simulateSaveFailure = false

    init(preview: Bool = false) {
        if preview { seed(); return }
        load()
        if palettes.isEmpty && favorites.isEmpty { seed() }
    }

    func seed() {
        let f = Naming.fixtures
        favorites = [Favorite(tone: f["tomato"]!, source: .camera), Favorite(tone: f["mist"]!, source: .photo),
                     Favorite(tone: f["bay"]!, source: .camera), Favorite(tone: f["ivory"]!, source: .camera)]
        let cafe = [f["ivory"]!, f["bay"]!, f["tomato"]!, f["espresso"]!]
        palettes = [Palette(name: "Café Window", tones: cafe, roles: Naming.autoRoles(cafe))]
    }

    // MARK: Favorites
    func isFavorite(_ hex: String) -> Bool { favorites.contains { $0.tone.hex == hex } }
    /// Toggle is idempotent per HEX: heart → unheart → heart leaves exactly one favorite.
    func toggleFavorite(_ tone: Tone, source: SourceKind) {
        if let i = favorites.firstIndex(where: { $0.tone.hex == tone.hex }) {
            let removed = favorites.remove(at: i)
            show(Toast(text: "Removed from Favorites", symbol: "heart.slash", undo: { [weak self] in self?.favorites.insert(removed, at: min(i, self?.favorites.count ?? 0)) }))
        } else {
            favorites.insert(Favorite(tone: tone, source: source), at: 0)
            show(Toast(text: "Saved to Favorites", symbol: "heart.fill", undo: { [weak self] in self?.favorites.removeAll { $0.tone.hex == tone.hex } }))
        }
        persist()
    }
    func removeFavorites(_ hexes: Set<String>) {
        let before = favorites
        favorites.removeAll { hexes.contains($0.tone.hex) }
        show(Toast(text: hexes.count == 1 ? "Removed from Favorites" : "Removed \(hexes.count) favorites", symbol: "trash", undo: { [weak self] in self?.favorites = before }))
        persist()
    }

    // MARK: Palettes (palettes store copies of tones, so removing a favorite never changes a palette)
    @discardableResult
    func save(_ p: Palette) throws -> Palette {
        if simulateSaveFailure { simulateSaveFailure = false; throw StoreError.saveFailed }
        var p = p; p.name = p.name.trimmingCharacters(in: .whitespacesAndNewlines)
        if let i = palettes.firstIndex(where: { $0.id == p.id }) { palettes[i] = p } else { palettes.insert(p, at: 0) }
        persist(); return p
    }
    func add(_ tones: [Tone], to id: Palette.ID) {
        guard let i = palettes.firstIndex(where: { $0.id == id }) else { return }
        let new = tones.filter { t in !palettes[i].tones.contains { $0.hex == t.hex } }
        guard !new.isEmpty else { show(Toast(text: "Already added", symbol: "checkmark.circle")); return }
        let before = palettes[i]; palettes[i].tones += new; persist()
        show(Toast(text: "Added to \(palettes[i].name)", symbol: "checkmark.circle", undo: { [weak self] in
            if let k = self?.palettes.firstIndex(where: { $0.id == id }) { self?.palettes[k] = before } }))
    }
    func delete(_ id: Palette.ID) { palettes.removeAll { $0.id == id }; persist() }
    func duplicate(_ id: Palette.ID) {
        guard let p = palettes.first(where: { $0.id == id }) else { return }
        var c = p; c.id = UUID(); c.name = p.name + " copy"; c.createdAt = .now; palettes.insert(c, at: 0); persist()
    }

    // MARK: Recents (opt-in, last 30, colours only — never pixels)
    func addRecent(_ r: SceneResult, source: SourceKind) {
        guard settings.keepRecents, r.kind != .empty else { return }
        recents.insert(RecentScan(tones: r.tones.map(\.tone), shares: r.tones.map(\.share), other: r.other, source: source), at: 0)
        if recents.count > 30 { recents.removeLast(recents.count - 30) }
        persist()
    }

    func show(_ t: Toast) { withAnimation(.easeOut(duration: 0.2)) { toast = t } }

    // MARK: Persistence
    private struct Snapshot: Codable { var favorites: [Favorite]; var palettes: [Palette]; var recents: [RecentScan]; var settings: Settings; var welcome: Bool }
    private var url: URL { URL.applicationSupportDirectory.appending(path: "store.json") }
    private func persist() {
        let s = Snapshot(favorites: favorites, palettes: palettes, recents: recents, settings: settings, welcome: hasCompletedWelcome)
        try? FileManager.default.createDirectory(at: URL.applicationSupportDirectory, withIntermediateDirectories: true)
        try? JSONEncoder().encode(s).write(to: url, options: .atomic)
    }
    private func load() {
        guard let d = try? Data(contentsOf: url), let s = try? JSONDecoder().decode(Snapshot.self, from: d) else { return }
        favorites = s.favorites; palettes = s.palettes; recents = s.recents; settings = s.settings; hasCompletedWelcome = s.welcome
    }
}

extension AppStore {
    @MainActor static var preview: AppStore { AppStore(preview: true) }
}
