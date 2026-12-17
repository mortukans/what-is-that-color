import SwiftUI

@main
struct WhatIsThatColorApp: App {
    @State private var store = AppStore()
    var body: some Scene {
        WindowGroup {
            RootView().environment(store)
                .preferredColorScheme(store.settings.appearance == .auto ? nil : (store.settings.appearance == .dark ? .dark : .light))
                .tint(.ink)
        }
    }
}

enum Tab: Hashable { case scan, favorites, palettes }

/// Every push destination. Sheets (editor, export, pickers) are presented from RootView so any tab can open them.
enum Route: Hashable {
    case tone(Tone)
    case palette(Palette.ID)
    case pairings(Tone)          // next release
    case compare(Tone, Tone)     // next release
    case recents                 // next release
    case settings
}

@MainActor @Observable
final class Router {
    var tab: Tab = .scan
    var scanPath = NavigationPath()
    var favoritesPath = NavigationPath()
    var palettesPath = NavigationPath()
    var editor: PaletteDraft?
    var addTo: [Tone]?
    var export: Palette.ID?
    func push(_ r: Route) {
        switch tab { case .scan: scanPath.append(r); case .favorites: favoritesPath.append(r); case .palettes: palettesPath.append(r) }
    }
    /// Tapping the selected tab again pops to its root.
    func select(_ t: Tab) {
        if t == tab { switch t { case .scan: scanPath = .init(); case .favorites: favoritesPath = .init(); case .palettes: palettesPath = .init() } }
        tab = t
    }
}

struct RootView: View {
    @Environment(AppStore.self) private var store
    @State private var router = Router()
    @State private var scan = ScanSession()
    @State private var welcomeDone = false
    @AppStorage("scanStyle") private var scanStyle = "hold"

    var body: some View {
        Group {
            if !store.hasCompletedWelcome && !welcomeDone {
                WelcomeView(useCamera: { scan.cameraState = .ok; finishWelcome() },
                            deniedCamera: { scan.cameraState = .denied; finishWelcome() },
                            choosePhoto: { s in Task { await scan.open(s) }; finishWelcome() })
            } else { tabs }
        }
        .environment(router)
    }
    private func finishWelcome() { withAnimation(Motion.identity) { welcomeDone = true; store.hasCompletedWelcome = true } }

    private var tabs: some View {
        TabView(selection: Binding(get: { router.tab }, set: { router.select($0) })) {
            NavigationStack(path: $router.scanPath) {
                Group {
                    // V2: "Hold it up" (front camera + screen flash) is the default; "Point at it" is the V1 live scanner.
                    if scanStyle == "hold" { HoldItUpView() }
                    else { ScannerView(scan: scan, openTone: { router.push(.tone($0)) }, startPalette: { router.editor = PaletteDraft(tones: $0) }) }
                }
                    .overlay(alignment: .topTrailing) {
                        Menu { Picker("Scan style", selection: $scanStyle) { Text("Hold it up").tag("hold"); Text("Point at it").tag("point") } } label: { Image(systemName: "ellipsis").frame(width: 44, height: 44) }.padding(.trailing, 64).padding(.top, 8)
                            .accessibilityLabel("Scan style")
                    }
                    .toolbar(.hidden, for: .navigationBar)
                    .navigationDestination(for: Route.self, destination: destination)
            }
            .tabItem { Label("Scan", systemImage: "camera.viewfinder") }.tag(Tab.scan)

            NavigationStack(path: $router.favoritesPath) {
                FavoritesView().navigationDestination(for: Route.self, destination: destination)
            }
            .tabItem { Label("Favorites", systemImage: "heart") }.tag(Tab.favorites)

            NavigationStack(path: $router.palettesPath) {
                PalettesView().navigationDestination(for: Route.self, destination: destination)
            }
            .tabItem { Label("Palettes", systemImage: "square.stack") }.tag(Tab.palettes)
        }
        .overlay(alignment: .top) {
            if let t = store.toast { ToastView(toast: t) { store.toast = nil }.padding(.top, 52).transition(.move(edge: .top).combined(with: .opacity)) }
        }
        // Design pass: a returning person has already granted the (simulated) camera.
        .onAppear { if scan.cameraState == .notDetermined && scan.source == .camera { scan.cameraState = .ok; scan.startCamera() } }
        .sheet(item: Binding(get: { router.editor }, set: { router.editor = $0 })) { d in PaletteEditorView(draft: d) }
        .sheet(item: Binding(get: { router.addTo.map(ToneList.init) }, set: { router.addTo = $0?.tones })) { l in AddToPaletteSheet(tones: l.tones) }
        .sheet(item: Binding(get: { router.export.map(PaletteRef.init) }, set: { router.export = $0?.id })) { r in ExportSheet(paletteID: r.id) }
    }

    @ViewBuilder private func destination(_ r: Route) -> some View {
        switch r {
        case .tone(let t): ToneDetailView(tone: t)
        case .palette(let id): PaletteDetailView(id: id)
        case .pairings(let t): HarmonyView(base: t)
        case .compare(let a, let b): CompareView(a: a, b: b)
        case .recents: RecentScansView()
        case .settings: SettingsView(cameraState: scan.cameraState)
        }
    }
}

struct ToneList: Identifiable { var tones: [Tone]; var id: String { tones.map(\.hex).joined() } }
struct PaletteRef: Identifiable { var id: Palette.ID }

#Preview("App · seeded") { RootView().environment(AppStore.preview) }
