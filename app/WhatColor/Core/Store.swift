import SwiftUI
import Observation

/// The welcome screen's editorial photo (an original render shipped with the design package) and its colours.
/// Also stands in for the live camera in the simulator and UI tests.
enum WelcomeArt {
    static var cafe: UIImage? {
        guard let url = Bundle.main.url(forResource: "cafe", withExtension: "jpg") else { return nil }
        return UIImage(contentsOfFile: url.path)
    }
    static var strip: [Tone] { let f = Naming.fixtures; return [f["ivory"]!, f["bay"]!, f["tomato"]!, f["espresso"]!] }
}

/// Launch arguments used by UI tests and screenshots.
enum LaunchConfig {
    static let args = ProcessInfo.processInfo.arguments
    static var uiTest: Bool { args.contains("-uitest") }
    static func value(_ key: String) -> String? {
        guard let i = args.firstIndex(of: key), args.indices.contains(i + 1) else { return nil }
        return args[i + 1]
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
    var captureEffect = true

    init() {}
    /// Tolerant: settings saved by an older build (missing keys) keep what they have instead of resetting.
    init(from d: Decoder) throws {
        let c = try d.container(keyedBy: CodingKeys.self)
        let base = Settings()
        defaultMode = (try? c.decodeIfPresent(ScanMode.self, forKey: .defaultMode)) ?? base.defaultMode
        sampleSize = (try? c.decodeIfPresent(SampleSize.self, forKey: .sampleSize)) ?? base.sampleSize
        codeFormat = (try? c.decodeIfPresent(CodeFormat.self, forKey: .codeFormat)) ?? base.codeFormat
        appearance = (try? c.decodeIfPresent(AppearanceSetting.self, forKey: .appearance)) ?? base.appearance
        haptics = (try? c.decodeIfPresent(Bool.self, forKey: .haptics)) ?? base.haptics
        keepRecents = (try? c.decodeIfPresent(Bool.self, forKey: .keepRecents)) ?? base.keepRecents
        captureEffect = (try? c.decodeIfPresent(Bool.self, forKey: .captureEffect)) ?? base.captureEffect
    }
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
        if LaunchConfig.uiTest {
            if LaunchConfig.args.contains("-seed") { seed() }
            hasCompletedWelcome = !LaunchConfig.args.contains("-welcome")
            if let a = LaunchConfig.value("-appearance"), let v = AppearanceSetting(rawValue: a.capitalized) { settings.appearance = v }
            return
        }
        load()
    }

    func seed() {
        let f = Naming.fixtures
        favorites = [Favorite(tone: f["tomato"]!, source: .camera), Favorite(tone: f["mist"]!, source: .photo),
                     Favorite(tone: f["bay"]!, source: .camera), Favorite(tone: f["ivory"]!, source: .camera)]
        let cafe = [f["ivory"]!, f["bay"]!, f["tomato"]!, f["espresso"]!]
        let riga = [f["tomato"]!, f["bay"]!, f["mist"]!]
        palettes = [Palette(name: "Sunday in Riga", note: "Old Town, late afternoon.", tones: riga, roles: Naming.autoRoles(riga)),
                    Palette(name: "Café Window", tones: cafe, roles: Naming.autoRoles(cafe))]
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
    private struct Snapshot: Codable {
        var favorites: [Favorite]; var palettes: [Palette]; var recents: [RecentScan]; var settings: Settings; var welcome: Bool
    }
    private var url: URL { URL.applicationSupportDirectory.appending(path: "store.json") }
    private var loading = false
    private func persist() {
        guard !loading, !LaunchConfig.uiTest else { return }
        let s = Snapshot(favorites: favorites, palettes: palettes, recents: recents, settings: settings, welcome: hasCompletedWelcome)
        try? FileManager.default.createDirectory(at: URL.applicationSupportDirectory, withIntermediateDirectories: true)
        try? JSONEncoder().encode(s).write(to: url, options: .atomic)
    }
    private func load() {
        guard let d = try? Data(contentsOf: url), let s = try? JSONDecoder().decode(Snapshot.self, from: d) else { return }
        loading = true; defer { loading = false }
        favorites = s.favorites; palettes = s.palettes; recents = s.recents; settings = s.settings; hasCompletedWelcome = s.welcome
    }
}

extension AppStore {
    @MainActor static var preview: AppStore { AppStore(preview: true) }
}
