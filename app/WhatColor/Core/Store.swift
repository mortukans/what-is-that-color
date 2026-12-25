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
    /// `-openPhoto cafe|dark|red|broken`: the scanner starts as if that photo had just been chosen (UI tests only).
    static var testPhoto: (name: String, photo: PreparedPhoto?)? {
        guard uiTest, let name = value("-openPhoto") else { return nil }
        if name == "cafe" { return (name, WelcomeArt.cafe.flatMap(PreparedPhoto.init(image:))) }
        let bands: [UIColor] = name == "dark" ? [UIColor(red: 0.07, green: 0.10, blue: 0.09, alpha: 1), UIColor(red: 0.20, green: 0.06, blue: 0.05, alpha: 1), UIColor(red: 0.07, green: 0.08, blue: 0.24, alpha: 1)]
            : name == "red" ? [UIColor(red: 197 / 255, green: 75 / 255, blue: 54 / 255, alpha: 1)] : []
        guard !bands.isEmpty else { return (name, nil) }
        let f = UIGraphicsImageRendererFormat(); f.scale = 1; f.preferredRange = .standard
        let img = UIGraphicsImageRenderer(size: CGSize(width: 600, height: 400), format: f).image { c in
            var x = 0.0
            for (i, b) in bands.enumerated() { let w = i == 0 && bands.count > 1 ? 340.0 : bands.count == 1 ? 600 : 130; b.setFill(); c.fill(CGRect(x: x, y: 0, width: w, height: 400)); x += w }
        }
        return (name, PreparedPhoto(image: img))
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

enum AppearanceSetting: String, CaseIterable, Codable, Identifiable, Sendable { case auto = "Auto", light = "Light", dark = "Dark"; var id: String { rawValue } }
enum CodeFormat: String, CaseIterable, Codable, Identifiable, Sendable { case hex = "HEX", rgb = "RGB", hsl = "HSL"; var id: String { rawValue } }
enum ScanMode: String, CaseIterable, Codable, Identifiable, Sendable { case scene = "Scene", spot = "Spot"; var id: String { rawValue } }

struct Settings: Codable, Equatable, Sendable {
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
    // Every change is saved, whatever made it: undo, nicknames and role swaps used to be lost on the next launch.
    var favorites: [Favorite] = [] { didSet { persist() } }
    var palettes: [Palette] = [] { didSet { persist() } }
    var recents: [RecentScan] = [] { didSet { persist() } }
    var settings = Settings() { didSet { persist() } }
    var hasCompletedWelcome = false { didSet { persist() } }
    var toast: Toast?
    /// Design/QA switch: the next save fails once so the recovery state can be reviewed.
    var simulateSaveFailure = false

    init(preview: Bool = false, url: URL = URL.applicationSupportDirectory.appending(path: "store.json")) {
        self.url = url
        if preview { seed(); return }
        if LaunchConfig.uiTest {
            if LaunchConfig.args.contains("-seed") { seed() }
            hasCompletedWelcome = !LaunchConfig.args.contains("-welcome")
            if let a = LaunchConfig.value("-appearance"), let v = AppearanceSetting(rawValue: a.capitalized) { settings.appearance = v }
            return
        }
        load()
        saves = true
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
    }
    func removeFavorites(_ hexes: Set<String>) {
        let before = favorites
        favorites.removeAll { hexes.contains($0.tone.hex) }
        show(Toast(text: hexes.count == 1 ? "Removed from Favorites" : "Removed \(hexes.count) favorites", symbol: "trash", undo: { [weak self] in self?.favorites = before }))
    }

    // MARK: Palettes (palettes store copies of tones, so removing a favorite never changes a palette)
    @discardableResult
    func save(_ p: Palette) throws -> Palette {
        if simulateSaveFailure { simulateSaveFailure = false; throw StoreError.saveFailed }
        var p = p; p.name = p.name.trimmingCharacters(in: .whitespacesAndNewlines)
        if let i = palettes.firstIndex(where: { $0.id == p.id }) { palettes[i] = p } else { palettes.insert(p, at: 0) }
        return p
    }
    func add(_ tones: [Tone], to id: Palette.ID) {
        guard let i = palettes.firstIndex(where: { $0.id == id }) else { return }
        let new = tones.filter { t in !palettes[i].tones.contains { $0.hex == t.hex } }
        guard !new.isEmpty else { show(Toast(text: "Already added", symbol: "checkmark.circle")); return }
        let before = palettes[i]; palettes[i].tones += new
        show(Toast(text: "Added to \(palettes[i].name)", symbol: "checkmark.circle", undo: { [weak self] in
            if let k = self?.palettes.firstIndex(where: { $0.id == id }) { self?.palettes[k] = before } }))
    }
    func delete(_ id: Palette.ID) { palettes.removeAll { $0.id == id } }
    func duplicate(_ id: Palette.ID) {
        guard let p = palettes.first(where: { $0.id == id }) else { return }
        var c = p; c.id = UUID(); c.name = p.name + " copy"; c.createdAt = .now; palettes.insert(c, at: 0)
    }

    // MARK: Recents (opt-in, last 30, colours only — never pixels)
    func addRecent(_ r: SceneResult, source: SourceKind) {
        guard settings.keepRecents, r.kind != .empty else { return }
        recents.insert(RecentScan(tones: r.tones.map(\.tone), shares: r.tones.map(\.share), other: r.other, source: source), at: 0)
        if recents.count > 30 { recents.removeLast(recents.count - 30) }
    }

    func show(_ t: Toast) { withAnimation(.easeOut(duration: 0.2)) { toast = t } }

    // MARK: Persistence
    private struct Snapshot: Codable, Sendable {
        var favorites: [Favorite]; var palettes: [Palette]; var recents: [RecentScan]; var settings: Settings; var welcome: Bool
    }
    @ObservationIgnored private let url: URL
    @ObservationIgnored private var saves = false         // on once the saved file has been read; never for previews and UI tests
    private static let saveQueue = DispatchQueue(label: "store-save", qos: .userInitiated)
    private func persist() {
        guard saves else { return }
        let s = Snapshot(favorites: favorites, palettes: palettes, recents: recents, settings: settings, welcome: hasCompletedWelcome)
        // In order, but off the main thread, so tapping the heart never waits for the disk.
        Self.saveQueue.async { [url] in
            try? FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
            try? JSONEncoder().encode(s).write(to: url, options: .atomic)
        }
    }
    /// Waits for pending saves (tests).
    static func finishSaving() { saveQueue.sync {} }
    private func load() {
        guard let d = try? Data(contentsOf: url), let s = try? JSONDecoder().decode(Snapshot.self, from: d) else { return }
        favorites = s.favorites; palettes = s.palettes; recents = s.recents; settings = s.settings; hasCompletedWelcome = s.welcome
    }
}

extension AppStore {
    @MainActor static var preview: AppStore { AppStore(preview: true) }
}
