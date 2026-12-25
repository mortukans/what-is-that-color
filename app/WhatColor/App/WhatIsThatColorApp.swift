import SwiftUI
import PhotosUI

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
    var fill: FillRequest?
    /// Fill screen opens without the sheet slide: the colour pours in by itself.
    func showFill(_ r: FillRequest) { var t = Transaction(); t.disablesAnimations = true; withTransaction(t) { fill = r } }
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

    var body: some View {
        Group {
            if !store.hasCompletedWelcome && !welcomeDone {
                WelcomeView(useCamera: {
                    Task { await scan.requestCamera(); finishWelcome() }
                }, choosePhoto: { item in
                    scan.open(item); finishWelcome()
                })
            } else { tabs }
        }
        .environment(router)
        .onAppear {
            if SettingsView.isTestFlight { HangWatch.shared.start() }
            if let t = LaunchConfig.testPhoto {
                // `-photoDelay 6`: as if the photo first had to come from iCloud.
                if let d = LaunchConfig.value("-photoDelay").flatMap(Double.init) { scan.open { try? await Task.sleep(for: .seconds(d)); return t.photo } } else { scan.show(t.photo) }
            }
            if let t = LaunchConfig.value("-tab") { router.tab = t == "favorites" ? .favorites : t == "palettes" ? .palettes : .scan }
        }
    }
    private func finishWelcome() { withAnimation(Motion.identity) { welcomeDone = true; store.hasCompletedWelcome = true } }

    /// The live scanner is black in both themes, where ink on the tab bar would be invisible in light mode.
    private var scannerIsDark: Bool {
        router.tab == .scan && router.scanPath.isEmpty && (scan.source == .photo || scan.cameraState == .ok) && !scan.loadError
    }

    private var tabs: some View {
        TabView(selection: Binding(get: { router.tab }, set: { router.select($0) })) {
            NavigationStack(path: $router.scanPath) {
                ScannerView(scan: scan, openTone: { router.push(.tone($0)) }, startPalette: { router.editor = PaletteDraft(tones: $0) })
                .toolbar(.hidden, for: .navigationBar)
                .navigationDestination(for: Route.self, destination: destination)
            }
            .tint(.ink)
            .tabItem { Label("Scan", systemImage: "camera.viewfinder") }.tag(Tab.scan)

            NavigationStack(path: $router.favoritesPath) {
                FavoritesView().navigationDestination(for: Route.self, destination: destination)
            }
            .tint(.ink)
            .tabItem { Label("Favorites", systemImage: "heart") }.tag(Tab.favorites)

            NavigationStack(path: $router.palettesPath) {
                PalettesView().navigationDestination(for: Route.self, destination: destination)
            }
            .tint(.ink)
            .tabItem { Label("Palettes", systemImage: "square.stack") }.tag(Tab.palettes)
        }
        .tint(scannerIsDark ? .white : .ink)      // the selected tab; each tab's content keeps ink
        .overlay(alignment: .top) {
            if let t = store.toast { ToastView(toast: t) { store.toast = nil }.padding(.top, 52).transition(.move(edge: .top).combined(with: .opacity)) }
        }
        .sheet(item: Binding(get: { router.editor }, set: { router.editor = $0 })) { d in PaletteEditorView(draft: d) }
        .sheet(item: Binding(get: { router.addTo.map(ToneList.init) }, set: { router.addTo = $0?.tones })) { l in AddToPaletteSheet(tones: l.tones) }
        .sheet(item: Binding(get: { router.export.map(PaletteRef.init) }, set: { router.export = $0?.id })) { r in ExportSheet(paletteID: r.id) }
        .fullScreenCover(item: Binding(get: { router.fill }, set: { router.fill = $0 })) { r in FillScreenView(request: r) }
    }

    @ViewBuilder private func destination(_ r: Route) -> some View {
        switch r {
        case .tone(let t): ToneDetailView(tone: t)
        case .palette(let id): PaletteDetailView(id: id)
        case .settings: SettingsView(cameraState: scan.cameraState)
        }
    }
}

struct ToneList: Identifiable { var tones: [Tone]; var id: String { tones.map(\.hex).joined() } }
struct PaletteRef: Identifiable { var id: Palette.ID }

#Preview("App · seeded") { RootView().environment(AppStore.preview) }
