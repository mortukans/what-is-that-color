import SwiftUI
import PhotosUI

/// 02 Scanner (live) + 04 Frame review (frozen/imported) + 05 Scene results + 06 Spot inspector.
/// One view, because the frozen frame is the same surface the person was just looking at.
struct ScannerView: View {
    @Environment(AppStore.self) private var store
    @Bindable var scan: ScanSession
    var openTone: (Tone) -> Void
    var startPalette: ([Tone]) -> Void
    @State private var showPicker = false
    @State private var pickedItem: PhotosPickerItem?
    @Environment(\.scenePhase) private var scenePhase
    @State private var loupeAt: CGPoint?
    /// While a finger is on a frozen picture the picture stays put; it used to re-centre under the finger, so the
    /// smallest wobble read a different spot than the one touched.
    @State private var heldRect: CGRect?
    @State private var beforeTouch: (mode: ScanMode, target: CGPoint?, start: CGPoint)?
    @State private var pinchedTouch: CGPoint?      // where the touch began that turned into a pinch
    @State private var pinchBase: CGFloat?
    @GestureState private var touching = false
    @GestureState private var pinching = false
    @State private var lens: LensMorph?
    @State private var showTip = true
    @State private var sheetHeight: CGFloat = 330
    /// UI tests turn the reveal off so timed screenshots stay stable, except the test that captures it.
    private var revealEnabled: Bool { store.settings.captureEffect && (!LaunchConfig.uiTest || LaunchConfig.args.contains("-captureEffect")) }
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private func playReveal(_ tone: Tone, _ label: String) {
        scan.showReveal(tone: tone, label: label, reduceMotion: reduceMotion || LaunchConfig.args.contains("-reduceMotion"),
                        haptics: store.settings.haptics)
    }

    struct LensMorph: Equatable { var from: CGRect; var to: CGRect; var done = false }

    var body: some View {
        GeometryReader { geo in
            let area = CGRect(origin: .zero, size: geo.size)
            ZStack {
                Color.black.ignoresSafeArea()
                switch (scan.source, scan.cameraState) {
                case (.camera, .notDetermined):
                    EmptyState(symbol: "camera", title: "Point at anything", message: "Allow the camera to read colors live. Frames are analyzed on your iPhone and never saved.",
                               action: ("Allow camera", { Task { await scan.requestCamera() } }), secondary: ("Choose photo", { showPicker = true }))
                        .frame(maxWidth: .infinity, maxHeight: .infinity).background(Color(.systemBackground).ignoresSafeArea())
                case (.camera, .denied): AccessNotice(kind: .denied, choosePhoto: { showPicker = true })
                        .frame(maxWidth: .infinity, maxHeight: .infinity).background(Color(.systemBackground).ignoresSafeArea())
                case (.camera, .restricted): AccessNotice(kind: .restricted, choosePhoto: { showPicker = true })
                        .frame(maxWidth: .infinity, maxHeight: .infinity).background(Color(.systemBackground).ignoresSafeArea())
                case (.camera, .interrupted): AccessNotice(kind: .interrupted, choosePhoto: { showPicker = true }, retry: { scan.resumeCamera() })
                        .frame(maxWidth: .infinity, maxHeight: .infinity).background(Color(.systemBackground).ignoresSafeArea())
                default: photoLayer(in: area)
                }
            }
            .overlay(alignment: .top) { topBar }
            .overlay(alignment: .bottom) { bottom(in: area) }
            .overlay { lensOverlay }
            .overlay { if scan.isLoading { loading } }
        }
        .toolbar(scan.isFrozen ? .hidden : .automatic, for: .tabBar)   // focused review hides the tab bar
        .photosPicker(isPresented: $showPicker, selection: $pickedItem, matching: .images, photoLibrary: .shared())
        .onChange(of: pickedItem) { _, item in if let item { scan.open(item); pickedItem = nil } }
        .onChange(of: scan.photosOpened) { _, _ in
            // Not over another tab or a pushed page, when the photo took a while to arrive.
            if revealEnabled, scan.isOnScreen, let tone = scan.result?.lead?.tone { playReveal(tone, "Main color in photo") }
        }
        .onChange(of: scan.isFrozen) { _, frozen in if !frozen { scan.endReveal("retake") } }
        .onAppear {
            scan.isOnScreen = true
            if scan.isLive {
                scan.size = store.settings.sampleSize
                if scan.mode != store.settings.defaultMode { scan.setMode(store.settings.defaultMode) }
                scan.resumeCamera()
            }
        }
        .onDisappear { scan.isOnScreen = false; scan.stopCamera() }
        .onChange(of: scenePhase) { _, p in
            // Always release the camera when leaving the app, also while a frame is frozen.
            if p != .active { scan.stopCamera() } else { scan.resumeCamera() }
        }
    }

    private var loading: some View {
        VStack(spacing: 14) {
            ProgressView().controlSize(.large)
            Text("Opening photo…").font(.headline)
            Button("Cancel") { scan.cancelLoading() }.font(.headline).frame(minHeight: 44)
        }
        .padding(24).glass(RoundedRectangle(cornerRadius: 24, style: .continuous))
    }

    // MARK: Frame
    /// Where the frozen or imported image may sit: below the top bar, above the results sheet (which overlaps it by 28 pt).
    private func reviewRegion(_ area: CGRect) -> CGRect {
        let top: CGFloat = 96
        let bottom = area.height - (scan.isCropping ? 96 : sheetHeight) + 28
        return CGRect(x: 0, y: top, width: area.width, height: max(120, bottom - top))
    }
    private func geometry(_ area: CGRect) -> (rect: CGRect, mirror: Bool) {
        guard let img = scan.image else { return (area, false) }
        let iw = img.size.width, ih = img.size.height
        let mirror = scan.isMirrored
        if scan.isLive {
            // Live: aspect-fill the whole screen, exactly like the camera preview layer.
            let s = max(area.width / iw, area.height / ih)
            let w = iw * s, h = ih * s
            return (CGRect(x: (area.width - w) / 2, y: (area.height - h) / 2, width: w, height: h), mirror)
        }
        if let heldRect, scan.isFrozen, !scan.isCropping { return (heldRect, mirror) }
        // Frozen or imported: fill the free region above the sheet (no black bars), centred on the image; while cropping,
        // fit instead so the whole image can be cropped. Zoom keeps the Spot target centred.
        let r = reviewRegion(area)
        let s = (scan.isCropping ? min(r.width / iw, r.height / ih) : max(r.width / iw, r.height / ih)) * scan.zoom
        let w = iw * s, h = ih * s
        var x = r.midX - w / 2, y = r.midY - h / 2
        if scan.zoom > 1 || (!scan.isCropping && scan.mode == .spot && scan.target != nil) {
            let c = scan.target ?? CGPoint(x: iw / 2, y: ih / 2)
            x = r.midX - c.x * s; y = r.midY - c.y * s
            // Keep the image covering the region where it is larger; centre it where it is smaller.
            x = w > r.width ? min(max(x, r.maxX - w), r.minX) : r.midX - w / 2
            y = h > r.height ? min(max(y, r.maxY - h), r.minY) : r.midY - h / 2
        }
        return (CGRect(x: x, y: y, width: w, height: h), mirror)
    }
    private func toImage(_ p: CGPoint, _ area: CGRect) -> CGPoint? {
        guard let img = scan.image else { return nil }                              // no picture yet, or an error screen
        let g = geometry(area), s = g.rect.width / img.size.width
        guard g.rect.contains(p) else { return nil }                                // taps outside the photo stay inactive
        var x = (p.x - g.rect.minX) / s; if g.mirror { x = img.size.width - x }
        return CGPoint(x: x, y: (p.y - g.rect.minY) / s)
    }
    private func toScreen(_ p: CGPoint, _ area: CGRect) -> CGPoint {
        let g = geometry(area), s = g.rect.width / (scan.image?.size.width ?? 1)
        let x = g.mirror ? (scan.image?.size.width ?? 0) - p.x : p.x
        return CGPoint(x: g.rect.minX + x * s, y: g.rect.minY + p.y * s)
    }

    @ViewBuilder private func photoLayer(in area: CGRect) -> some View {
        let g = geometry(area)
        ZStack(alignment: .topLeading) {
            // The preview stays mounted (hidden) while a frame is frozen: removing it as the session stops can block the app.
            if let cam = scan.camera {
                CameraPreview(session: cam.session).frame(width: area.width, height: area.height)
                    .opacity(scan.isLive ? 1 : 0)
                    .accessibilityLabel("Live camera").accessibilityHidden(!scan.isLive)
            }
            if scan.isLive, scan.camera != nil {
                EmptyView()
            } else if let img = scan.image {
                if scan.isFrozen, !scan.isCropping, let soft = scan.backdrop {
                    // A Spot near the photo's edge (or a wide photo) leaves room above it: a soft copy of the photo fills it.
                    Image(uiImage: soft).resizable().interpolation(.high).scaledToFill()
                        .frame(width: area.width + 80, height: area.height + 160).clipped()
                        .scaleEffect(x: g.mirror ? -1 : 1, y: 1).overlay(Color.black.opacity(0.25))
                        .position(x: area.midX, y: area.midY)
                        .allowsHitTesting(false).accessibilityHidden(true)
                }
                Image(uiImage: img).resizable().interpolation(.high)
                    .frame(width: g.rect.width, height: g.rect.height)
                    .scaleEffect(x: g.mirror ? -1 : 1, y: 1)
                    .position(x: g.rect.midX, y: g.rect.midY)
                    .accessibilityLabel(scan.isFrozen ? "Frozen frame" : "Live camera")
            } else if scan.loadError {
                EmptyState(symbol: "exclamationmark.triangle", title: "Couldn’t open this photo", message: "The file may be damaged or no longer available.",
                           action: ("Choose Another", { showPicker = true }), secondary: ("Back to camera", { scan.retake() }))
                    .frame(width: area.width, height: area.height).background(Color(.systemBackground))
            }
            if scan.mode == .spot, let t = scan.target {
                TwoToneTarget().position(toScreen(t, area)).animation(reduceMotion ? nil : Motion.targetEntry, value: scan.mode)
            }
            if let p = loupeAt, let img = scan.image, let t = scan.target {
                SampleLoupe(image: img, point: t, size: scan.size).scaleEffect(x: scan.isMirrored ? -1 : 1, y: 1).position(x: p.x, y: p.y < 220 ? p.y + 130 : p.y - 150)
            }
            if scan.isCropping { 
                // The front camera's picture is shown mirrored: mirror the box with it, so it frames what is under it.
                CropOverlay(scan: scan, imageRect: g.rect)
                    .scaleEffect(x: g.mirror ? -1 : 1, y: 1, anchor: UnitPoint(x: g.rect.midX / max(1, area.width), y: 0.5))
            }
        }
        .frame(width: area.width, height: area.height, alignment: .topLeading)
        // Live: end above the tab bar, so its glass always sits on black (the simulator's still photo used to run under it).
        .clipShape(Rectangle().inset(by: scan.isLive ? 0 : -400))
        .contentShape(Rectangle())
        .gesture(DragGesture(minimumDistance: 0)
            .updating($touching) { _, on, _ in on = true }
            .onChanged { v in
                // Fingers rarely lift together: the one left after a pinch must not read a spot.
                if pinchBase != nil { pinchedTouch = v.startLocation }
                guard !scan.isCropping, pinchedTouch != v.startLocation, let p = toImage(v.location, area) else { return }
                if scan.isFrozen, v.location.y > area.height - sheetHeight { return }
                if beforeTouch == nil { beforeTouch = (scan.mode, scan.target, v.startLocation) }
                if scan.isFrozen, heldRect == nil { heldRect = g.rect }
                scan.retarget(p); loupeAt = v.location; showTip = false
            }
            .onEnded { _ in endTouch() })
        .simultaneousGesture(MagnifyGesture()
            .updating($pinching) { _, on, _ in on = true }
            .onChanged { v in
                guard scan.isFrozen, !scan.isCropping else { return }
                if pinchBase == nil {
                    pinchBase = scan.zoom                      // each pinch carries on from the current zoom
                    // The pinch's first finger was read as a tap: undo that, a pinch only zooms.
                    pinchedTouch = beforeTouch?.start
                    if let b = beforeTouch { scan.target = b.target; if scan.mode != b.mode { scan.setMode(b.mode) } else if b.mode == .spot { scan.readSpot() } }
                    loupeAt = nil; heldRect = nil
                }
                scan.zoom = min(4, max(1, (pinchBase ?? 1) * v.magnification))
            }
            .onEnded { _ in pinchBase = nil })
        // Also when iOS cancels the gesture (a call, Control Center), which never reports an end.
        .onChange(of: touching) { _, on in if !on { endTouch() } }
        .onChange(of: pinching) { _, on in if !on { pinchBase = nil } }
    }
    private func endTouch() {
        loupeAt = nil; beforeTouch = nil; pinchedTouch = nil
        if heldRect != nil { withAnimation(reduceMotion ? nil : Motion.openTone) { heldRect = nil } }
    }

    // MARK: Chrome
    /// One row: left action, Scene/Spot centred, right action. Dark camera glass so it reads over any photo.
    @ViewBuilder private var topBar: some View {
        // Hidden while cropping, and while there is no camera feed (permission not given): nothing to switch or tune yet.
        if !scan.isCropping && !(scan.isLive && scan.cameraState != .ok) {
            VStack(alignment: .leading, spacing: 8) {
                ZStack {
                    HStack {
                        leftAction
                        Spacer()
                        rightAction
                    }
                    Picker("Mode", selection: Binding(get: { scan.mode }, set: { scan.setMode($0) })) {
                        ForEach(ScanMode.allCases) { Text($0.rawValue).tag($0) }
                    }
                    .pickerStyle(.segmented).frame(width: 168)
                    .padding(3).cameraGlass(Capsule())
                    .sensoryFeedback(.selection, trigger: scan.mode)
                }
                if scan.isFrozen, scan.image != nil {
                    HStack(spacing: 8) {
                        Text(scan.crop == nil ? "Full image" : "Selected area").font(.footnote.weight(.medium)).foregroundStyle(.white)
                            .fixedSize().padding(.horizontal, 10).frame(height: 30).cameraGlass(Capsule())
                        if scan.crop != nil || scan.zoom > 1 {
                            Button { withAnimation(Motion.undo) { scan.zoom = 1; scan.resetCrop() } } label: {
                                Label("Reset", systemImage: "arrow.counterclockwise").font(.footnote.weight(.semibold)).padding(.horizontal, 10).frame(height: 30)
                            }
                            .cameraGlass(Capsule())
                        }
                        if scan.source == .photo {      // the tab bar is hidden here, so this is the only way out of a photo
                            Button { scan.retake() } label: {
                                Label("Camera", systemImage: "camera").font(.footnote.weight(.semibold)).padding(.horizontal, 10).frame(height: 30)
                            }
                            .cameraGlass(Capsule()).accessibilityLabel("Back to camera")
                        }
                    }
                    .padding(.leading, 4)
                } else if showTip && scan.mode == .scene && scan.cameraState == .ok {
                    Label("Tap any detail to sample it", systemImage: "eyedropper").font(.footnote.weight(.medium))
                        .padding(.horizontal, 12).padding(.vertical, 6).cameraGlass(Capsule())
                        .frame(maxWidth: .infinity)
                }
            }
            .foregroundStyle(.white)
            .environment(\.colorScheme, .dark)
            .padding(.horizontal, 16).padding(.top, 8)
            .overlay(alignment: .topTrailing) { if scan.isFrozen, scan.image != nil { zoomButtons.padding(.top, 8 + 44 + 12).padding(.trailing, 16) } }
            .dynamicTypeSize(...DynamicTypeSize.xxLarge)      // camera chrome must not cover the photo, nor its buttons each other
        }
    }

    @ViewBuilder private var leftAction: some View {
        if scan.isFrozen {
            Button(scan.source == .camera ? "Retake" : "Replace") { if scan.source == .camera { scan.retake() } else { showPicker = true } }
                .font(.subheadline.weight(.semibold)).padding(.horizontal, 10).frame(height: 44).cameraGlass(Capsule())
                .dynamicTypeSize(...DynamicTypeSize.large)      // on a 375 pt phone it must stay clear of Scene/Spot
        } else if scan.camera?.hasTorch == true && scan.facing == .back && scan.cameraState == .ok {
            Button { scan.toggleTorch() } label: {
                Image(systemName: scan.torchOn ? "flashlight.on.fill" : "flashlight.off.fill").frame(width: 44, height: 44)
                    .foregroundStyle(scan.torchOn ? Color.black : Color.white)
                    .background(scan.torchOn ? Color.white : Color.clear, in: Circle())
            }
            .cameraGlass(Circle()).accessibilityLabel(scan.torchOn ? "Turn torch off" : "Turn torch on")
        } else {
            Color.clear.frame(width: 44, height: 44)            // keeps Scene/Spot from shifting
        }
    }
    @ViewBuilder private var rightAction: some View {
        if scan.isFrozen, scan.image == nil {
            Color.clear.frame(width: 44, height: 44)            // the photo didn't open: nothing to crop
        } else if scan.isFrozen {
            Button { scan.beginCrop() } label: { Image(systemName: "crop").frame(width: 44, height: 44) }
                .cameraGlass(Circle()).accessibilityLabel("Crop")
        } else {
            NavigationLink(value: Route.settings) { Image(systemName: "gearshape").frame(width: 44, height: 44) }
                .cameraGlass(Circle()).accessibilityLabel("Settings")
        }
    }
    private var zoomButtons: some View {
        VStack(spacing: 10) {
            Button { withAnimation(Motion.openTone) { scan.zoom = min(4, scan.zoom * 1.5) } } label: { Image(systemName: "plus.magnifyingglass").frame(width: 44, height: 44) }
                .cameraGlass(Circle()).accessibilityLabel("Zoom in").disabled(scan.zoom >= 4)
            Button { withAnimation(Motion.openTone) { scan.zoom = max(1, scan.zoom / 1.5) } } label: { Image(systemName: "minus.magnifyingglass").frame(width: 44, height: 44) }
                .cameraGlass(Circle()).accessibilityLabel("Zoom out").disabled(scan.zoom <= 1)
        }
        .foregroundStyle(.white).environment(\.colorScheme, .dark)
    }

    @ViewBuilder private func bottom(in area: CGRect) -> some View {
        if scan.isCropping {
            HStack { SecondaryButton(title: "Cancel") { scan.cancelCrop() }; PrimaryButton(title: "Apply") { scan.applyCrop() } }.padding(16)
        } else if scan.isFrozen, let r = scan.result {
            SceneResultsSheet(scan: scan, result: r, openTone: openTone, startPalette: startPalette)
                .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { h in withAnimation(Motion.openTone) { sheetHeight = h } }
        } else if scan.isLive && scan.cameraState == .ok {
            VStack(spacing: 14) {
                let tone = scan.mode == .spot ? scan.reading : scan.result?.lead?.tone
                LiveReadout(tone: tone, detail: scan.mode == .spot ? "\(scan.size.pixels) × \(scan.size.pixels) px" : "About \(scan.result?.lead?.share ?? 0)%",
                            strip: scan.mode == .scene ? Array((scan.result?.tones ?? []).prefix(4).map(\.tone)) : [],
                            isFavorite: tone.map { store.isFavorite($0.hex) } ?? false,
                            onFavorite: { if let tone { store.toggleFavorite(tone, source: .camera) } })
                HStack {
                    Button { showPicker = true } label: { Image(systemName: "photo.on.rectangle").font(.system(size: 22)).frame(width: 48, height: 48) }.cameraGlass(Circle()).accessibilityLabel("Choose photo")
                    Spacer()
                    Button {
                        let c = CGPoint(x: area.midX, y: area.height - 150)
                        if revealEnabled {
                            // Freeze first so the reveal shows exactly what the results will say; the pour replaces the lens outline.
                            let shown = scan.mode == .spot ? scan.reading : scan.result?.lead?.tone   // what the live readout said
                            scan.freeze(from: nil)
                            let caught = (scan.mode == .spot ? scan.reading : scan.result?.lead?.tone) ?? shown
                            if let caught { playReveal(caught, scan.mode == .spot ? "Spot" : "Main color") }
                            else { RevealLog.add("shutter: no colour read yet, no animation") }
                            return
                        }
                        lens = LensMorph(from: CGRect(x: (scan.target.map { toScreen($0, area).x } ?? c.x) - 26, y: (scan.target.map { toScreen($0, area).y } ?? c.y) - 26, width: 52, height: 52),
                                         to: CGRect(x: 16, y: area.height - 360, width: area.width - 32, height: 36))
                        scan.freeze(from: nil)
                    } label: {
                        Circle().fill(.white).frame(width: 72, height: 72).overlay(Circle().stroke(Color.brandInk, lineWidth: 4).padding(5))
                    }
                    .accessibilityLabel("Freeze frame").sensoryFeedback(.impact(weight: .heavy), trigger: scan.isFrozen)
                    .disabled(scan.image == nil)
                    Spacer()
                    Button { scan.flip() } label: { Image(systemName: "arrow.triangle.2.circlepath.camera").font(.system(size: 22)).frame(width: 48, height: 48) }.cameraGlass(Circle()).accessibilityLabel("Switch camera")
                }
                .foregroundStyle(.white).environment(\.colorScheme, .dark).padding(.horizontal, 24)
            }
            .padding(.horizontal, 16).padding(.bottom, 8)
        }
    }

    /// Signature: the lens outline opens into the coverage strip. Only the outline moves; strip colours are already final.
    @ViewBuilder private var lensOverlay: some View {
        if let l = lens, !reduceMotion {
            let r = l.done ? l.to : l.from
            RoundedRectangle(cornerRadius: l.done ? 14 : r.height / 2, style: .continuous)
                .stroke(.white, lineWidth: 3).overlay(RoundedRectangle(cornerRadius: l.done ? 14 : r.height / 2).stroke(.black, lineWidth: 1).padding(-2))
                .frame(width: r.width, height: r.height).position(x: r.midX, y: r.midY)
                .opacity(l.done ? 0 : 1)
                .allowsHitTesting(false)
                .onAppear {
                    withAnimation(Motion.freezeOutline) { lens?.done = true } completion: { lens = nil }
                }
        }
    }
}

// MARK: - 05 Scene results

struct SceneResultsSheet: View {
    @Environment(AppStore.self) private var store
    @Bindable var scan: ScanSession
    let result: SceneResult
    var openTone: (Tone) -> Void
    var startPalette: ([Tone]) -> Void
    @State private var expanded = false
    @Environment(\.dynamicTypeSize) private var typeSize

    /// Collapsed, the sheet is 330 pt but grows when its content needs more (two-line names, the dark-photo note, Spot
    /// with scene colours), so the bottom buttons are never cut off on a phone with a Home button.
    private var maxHeight: CGFloat? { typeSize.isAccessibilitySize || expanded ? (expanded ? 560 : 330) : nil }

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Capsule().fill(.tertiary).frame(width: 36, height: 5).frame(maxWidth: .infinity).onTapGesture { withAnimation { expanded.toggle() } }
                .accessibilityLabel(expanded ? "Collapse results" : "Expand results").accessibilityAddTraits(.isButton)
            if typeSize.isAccessibilitySize {
                ScrollView { VStack(alignment: .leading, spacing: 10) { if scan.mode == .spot { SpotInspector(scan: scan, openTone: openTone) } else { content } } }
                    .contentMargins(.bottom, 50, for: .scrollContent)   // home indicator (34 pt) + 16 pt, so the last button shows in full
            } else if scan.mode == .spot { SpotInspector(scan: scan, openTone: openTone) } else { content }
        }
        .padding(.horizontal, 20).padding(.top, 6).padding(.bottom, 12)
        .frame(maxWidth: .infinity, minHeight: 330, maxHeight: maxHeight, alignment: .top)
        .background {   // down to the screen edge, under the home indicator
            UnevenRoundedRectangle(topLeadingRadius: 34, topTrailingRadius: 34)
                .fill(Color(.secondarySystemGroupedBackground)).ignoresSafeArea(edges: .bottom)
        }
        .transition(.move(edge: .bottom))
    }

    @ViewBuilder private var content: some View {
        switch result.kind {
        case .empty:
            EmptyState(symbol: "photo", title: "No visible colors in this image", message: "The photo is fully transparent.")
        case .single:
            let t = result.tones[0].tone
            Text("One main color found").font(.footnote.weight(.semibold)).foregroundStyle(Color.labelSecondary)
            header(t, share: 100)
            SampleFill(tone: t, corner: 12).frame(height: 36)
            HStack { SecondaryButton(title: store.isFavorite(t.hex) ? "Saved" : "Save Color") { store.toggleFavorite(t, source: scan.sourceKind) }
                     PrimaryButton(title: "Add to Palette") { startPalette([t]) } }
        case .tie:
            Text("Two leading colors").font(.footnote.weight(.semibold)).foregroundStyle(Color.labelSecondary).lineLimit(nil)
            if typeSize.isAccessibilitySize {
                // Large text: one row per colour, everything wraps, HEX never truncates.
                VStack(alignment: .leading, spacing: 12) { ForEach(result.tones.prefix(2)) { s in
                    Button { openTone(s.tone) } label: {
                        HStack(alignment: .top, spacing: 12) {
                            ToneChip(tone: s.tone, size: 44)
                            VStack(alignment: .leading, spacing: 2) {
                                Text(s.tone.name).font(.headline).fixedSize(horizontal: false, vertical: true)
                                Text(s.tone.descriptor).font(.footnote).foregroundStyle(Color.labelSecondary).fixedSize(horizontal: false, vertical: true)
                                Text(s.tone.hex).font(.footnote.monospaced()).fixedSize()
                                Text("About \(s.share)%").font(.footnote).foregroundStyle(Color.labelSecondary).fixedSize(horizontal: false, vertical: true)
                            }
                        }
                    }
                    .buttonStyle(.plain).frame(maxWidth: .infinity, alignment: .leading)
                } }
            } else {
                HStack(alignment: .top) { ForEach(result.tones.prefix(2)) { s in
                    Button { openTone(s.tone) } label: { VStack(alignment: .leading, spacing: 4) { ToneChip(tone: s.tone, size: 52); Text(s.tone.name).font(.headline); Text(s.tone.descriptor).font(.footnote).foregroundStyle(Color.labelSecondary); Text(s.tone.hex).font(.footnote.monospaced()); Text("About \(s.share)%").font(.footnote).foregroundStyle(Color.labelSecondary) } }
                        .buttonStyle(.plain).frame(maxWidth: .infinity, alignment: .leading)
                } }
            }
            CoverageStrip(result: result)
            actions
        case .multi:
            Text(scan.crop == nil ? "Main color" : "Main color · selected area").font(.footnote.weight(.semibold)).foregroundStyle(Color.labelSecondary)
            if let lead = result.lead { header(lead.tone, share: lead.share) }
            CoverageStrip(result: result, highlighted: scan.inspected) { scan.inspected = $0 }
            if result.isDark {
                Label("It’s quite dark. Results may be less accurate.", systemImage: "exclamationmark.triangle").font(.footnote)
                    .padding(10).frame(maxWidth: .infinity, alignment: .leading).background(Color.warningTint, in: RoundedRectangle(cornerRadius: 12)).foregroundStyle(Color.warning)
            }
            if expanded {
                ScrollView { VStack(spacing: 0) { ForEach(Array(result.tones.enumerated()), id: \.element.id) { i, s in
                    Button { openTone(s.tone) } label: { ToneRow(tone: s.tone, share: s.share, isFavorite: store.isFavorite(s.tone.hex)) }.buttonStyle(.plain)
                        .background(scan.inspected == i ? Color.fill : .clear)
                    Divider()
                }
                if result.other > 0 { HStack { Text("Other").foregroundStyle(Color.labelSecondary); Spacer(); Text("\(result.other)%").monospacedDigit() }.frame(minHeight: 44) } } }
            }
            actions
        }
    }
    private func header(_ t: Tone, share: Int) -> some View {
        HStack(alignment: .top) {
            Button { openTone(t) } label: { VStack(alignment: .leading, spacing: 2) {
                Text(t.name).font(.title2.weight(.semibold)).fixedSize(horizontal: false, vertical: true)
                Text(t.descriptor).font(.subheadline).foregroundStyle(Color.labelSecondary).fixedSize(horizontal: false, vertical: true)
                Text(t.hex).font(.body.monospaced()).fixedSize()
                Text("About \(share)% of the \(scan.crop == nil ? "image" : "selected area")").font(.footnote).foregroundStyle(Color.labelSecondary)
            } }.buttonStyle(.plain)
            Spacer()
            FavoriteButton(isOn: store.isFavorite(t.hex)) { store.toggleFavorite(t, source: scan.sourceKind) }
        }
        .accessibilityElement(children: .contain)
    }
    @ViewBuilder private var actions: some View {
        let pick = Button { scan.setMode(.spot) } label: { Label("Pick a detail", systemImage: "eyedropper").font(.headline) }.frame(minHeight: 50).padding(.horizontal, 8).foregroundStyle(.primary)
        let save = PrimaryButton(title: "Save palette") { startPalette(result.tones.map(\.tone)) }
        if typeSize.isAccessibilitySize {
            VStack(spacing: 8) { save; SecondaryButton(title: "Pick a detail", symbol: "eyedropper") { scan.setMode(.spot) } }
        } else {
            HStack { pick; save }
        }
    }
}

// MARK: - 06 Spot inspector

struct SpotInspector: View {
    @Environment(AppStore.self) private var store
    @Bindable var scan: ScanSession
    var openTone: (Tone) -> Void
    @State private var showScene = false
    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            if let t = scan.reading {
                HStack(alignment: .top) {
                    Button { openTone(t) } label: { VStack(alignment: .leading) { Text(t.name).font(.title2.weight(.semibold)); Text(t.descriptor).font(.subheadline).foregroundStyle(Color.labelSecondary); Text(t.hex).font(.body.monospaced()); Text("\(scan.size.pixels) × \(scan.size.pixels) px sample").font(.footnote).foregroundStyle(Color.labelSecondary) } }.buttonStyle(.plain)
                    Spacer(); FavoriteButton(isOn: store.isFavorite(t.hex)) { store.toggleFavorite(t, source: scan.sourceKind) }
                }
                HStack { SecondaryButton(title: "Copy HEX", symbol: "doc.on.doc") { UIPasteboard.general.string = t.hex }; PrimaryButton(title: "Add to Palette") { openTone(t) } }
            }
            Picker("Sample size", selection: Binding(get: { scan.size }, set: { scan.size = $0; scan.readSpot() })) { ForEach(SampleSize.allCases) { Text($0.rawValue).tag($0) } }.pickerStyle(.segmented)
            Text("Wider samples smooth out grain and texture.").font(.footnote).foregroundStyle(Color.labelSecondary)
            HStack(spacing: 8) {
                nudge("arrow.left", -1, 0, "left"); nudge("arrow.up", 0, -1, "up"); nudge("arrow.down", 0, 1, "down"); nudge("arrow.right", 1, 0, "right")
                Spacer()
                Button(showScene ? "Hide scene colors" : "Show scene colors") { showScene.toggle() }.font(.subheadline.weight(.semibold)).underline().lineLimit(1).minimumScaleFactor(0.7)
            }
            .foregroundStyle(.primary)
            if showScene, let r = scan.result { CoverageStrip(result: r, height: 28) }
        }
    }
    private func nudge(_ symbol: String, _ dx: CGFloat, _ dy: CGFloat, _ name: String) -> some View {
        Button { scan.nudge(dx: dx, dy: dy) } label: { Image(systemName: symbol).frame(width: 44, height: 44) }
            .background(Color.fill, in: Circle()).accessibilityLabel("Move target \(name) one pixel")
    }
}

// MARK: - 04 Crop

struct CropOverlay: View {
    @Bindable var scan: ScanSession
    let imageRect: CGRect
    @State private var move: (at: CGPoint, from: CGRect)?      // where this drag began and the box at that moment
    var body: some View {
        let s = imageRect.width / (scan.image?.size.width ?? 1)
        let r = scan.cropDraft ?? .zero
        let box = CGRect(x: imageRect.minX + r.minX * s, y: imageRect.minY + r.minY * s, width: r.width * s, height: r.height * s)
        ZStack {
            Path { p in p.addRect(imageRect); p.addRect(box) }.fill(.black.opacity(0.55), style: FillStyle(eoFill: true))
            Rectangle().strokeBorder(.white, lineWidth: 2).frame(width: box.width, height: box.height)
                .contentShape(Rectangle())                       // the whole box moves, not only its thin outline
                .position(x: box.midX, y: box.midY)
                .gesture(DragGesture().onChanged { v in
                    guard var d = scan.cropDraft else { return }
                    if move?.at != v.startLocation { move = (v.startLocation, d) }
                    let from = move?.from ?? d
                    d.origin.x = max(0, min(from.minX + v.translation.width / s, (scan.image?.size.width ?? 0) - d.width))
                    d.origin.y = max(0, min(from.minY + v.translation.height / s, (scan.image?.size.height ?? 0) - d.height))
                    scan.cropDraft = d
                })
                .accessibilityLabel("Crop area").accessibilityHint("Drag to move. Use the corner handles to resize.")
            ForEach(0..<4) { i in
                let corner = CGPoint(x: i % 2 == 0 ? box.minX : box.maxX, y: i < 2 ? box.minY : box.maxY)
                Circle().fill(.white).frame(width: 22, height: 22).overlay(Circle().stroke(.black, lineWidth: 1)).frame(width: 44, height: 44).contentShape(Rectangle())
                    .position(corner)
                    .gesture(DragGesture().onChanged { v in
                        guard var d = scan.cropDraft else { return }
                        let p = CGPoint(x: (v.location.x - imageRect.minX) / s, y: (v.location.y - imageRect.minY) / s)
                        let full = scan.image?.size ?? .zero
                        let minSide = min(80, full.width, full.height)
                        if i % 2 == 0 { let nx = min(p.x, d.maxX - minSide); d.size.width = d.maxX - max(0, nx); d.origin.x = max(0, nx) } else { d.size.width = max(minSide, min(p.x, full.width) - d.minX) }
                        if i < 2 { let ny = min(p.y, d.maxY - minSide); d.size.height = d.maxY - max(0, ny); d.origin.y = max(0, ny) } else { d.size.height = max(minSide, min(p.y, full.height) - d.minY) }
                        scan.cropDraft = d
                    })
            }
        }
    }
}

#Preview("02 / Scan / Spot / Light") {
    let s = ScanSession(); s.cameraState = .ok
    return NavigationStack { ScannerView(scan: s, openTone: { _ in }, startPalette: { _ in }) }
        .environment(AppStore.preview)
        .task { s.startCamera(); s.retarget(CGPoint(x: 613, y: 1470)) }
}
