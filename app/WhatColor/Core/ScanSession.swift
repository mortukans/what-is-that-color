import SwiftUI
import Observation
import AVFoundation
import PhotosUI

/// "Point at it": live camera or an imported photo, Scene and Spot readings, freeze, crop.
@Observable @MainActor
final class ScanSession {
    enum Source: Equatable { case camera, photo }
    enum Facing { case back, front }
    enum CameraState: Equatable { case notDetermined, ok, denied, restricted, interrupted }

    let camera: LiveCamera? = (LiveCamera.isAvailable && !LaunchConfig.uiTest) ? LiveCamera() : nil
    var cameraState: CameraState = ScanSession.currentAuthorization()
    var source: Source = .camera
    var facing: Facing = .back
    var mode: ScanMode = .scene
    var size: SampleSize = .standard
    var isFrozen = false
    var isCropping = false
    var image: UIImage?
    var pixels: PixelBuffer?
    var target: CGPoint?            // image pixels
    var reading: Tone?
    var result: SceneResult?
    var crop: CGRect?               // image pixels; nil = full image
    var cropDraft: CGRect?
    var inspected: Int?
    var zoom: CGFloat = 1
    var loadError = false
    var isLoading = false
    var torchOn = false
    var lensOrigin: CGPoint?        // screen point the freeze outline starts from
    var photosOpened = 0            // bumps each time a photo is opened, so the scanner can play the capture reveal
    private var analysing = false
    private var awaitingFirstFrame = false
    private var cameraWatch: Task<Void, Never>?
    private var idleStop: Task<Void, Never>?
    private var loadTask: Task<Void, Never>?
    /// The capture pour in progress, if any. Kept here (not in the view) so it survives view rebuilds.
    var reveal: CaptureReveal?

    var isLive: Bool { source == .camera && !isFrozen }
    var sourceKind: SourceKind { source == .photo ? .photo : .camera }
    /// Live frames come from a real camera (false in the simulator, where a still photo stands in).
    var hasRealCamera: Bool { camera != nil }

    nonisolated static func currentAuthorization() -> CameraState {
        if LaunchConfig.uiTest {
            switch LaunchConfig.value("-cameraState") { case "denied": return .denied; case "notDetermined": return .notDetermined; default: return .ok }
        }
        switch AVCaptureDevice.authorizationStatus(for: .video) {
        case .authorized: return .ok
        case .denied: return .denied
        case .restricted: return .restricted
        default: return .notDetermined
        }
    }

    init() {
        camera?.onFrame = { [weak self] cg in Task { @MainActor in self?.ingest(cg) } }
        camera?.onRuntimeError = { [weak self] why in Task { @MainActor in
            guard let self else { return }
            RevealLog.add("camera error \(why)")
            if self.isLive, self.cameraState == .ok { self.camera?.restart(front: self.facing == .front); self.watchCamera() }
        } }
        camera?.onInterrupted = { [weak self] on in Task { @MainActor in
            guard let self else { return }
            RevealLog.add(on ? "camera interrupted" : "camera interruption ended")
            if on, !self.isLive { return }          // a frozen frame or photo doesn't need the camera
            if on { self.cameraState = .interrupted } else if self.cameraState == .interrupted { self.cameraState = .ok }
        } }
    }

    // MARK: Camera

    func requestCamera() async {
        if cameraState == .notDetermined {
            _ = await AVCaptureDevice.requestAccess(for: .video)
            cameraState = Self.currentAuthorization()
        }
        if cameraState == .ok { startCamera() }
    }

    func startCamera() {
        guard cameraState == .ok else { return }
        idleStop?.cancel()
        source = .camera; isFrozen = false; crop = nil; result = nil; reading = nil
        if let camera {
            image = nil; pixels = nil
            camera.start(front: facing == .front)
            RevealLog.add("camera start")
            watchCamera()
        } else {
            // Simulator / UI tests: the bundled café photo stands in for the live feed.
            image = WelcomeArt.cafe; pixels = image.flatMap(PixelBuffer.init)
            refresh()
        }
    }
    func stopCamera() { idleStop?.cancel(); camera?.stop(); torchOn = false; cameraWatch?.cancel() }

    /// Shutter: stopping the session here made every Retake wait about half a second for a restart, and could block
    /// the main thread while the preview was being removed. Keep it running, unread, and stop only if the frozen
    /// frame stays up for a while (which also turns the iOS camera indicator off).
    private func pauseCamera() {
        cameraWatch?.cancel()
        if torchOn { torchOn = false; camera?.setTorch(false) }
        camera?.pause()
        idleStop?.cancel()
        idleStop = Task { @MainActor [weak self] in
            try? await Task.sleep(for: .seconds(10))
            guard !Task.isCancelled, let self, !self.isLive else { return }
            RevealLog.add("camera off (frame still frozen)")
            self.camera?.stop()
        }
    }

    /// Retake must always bring the live picture back: if no frame arrives soon after a start, restart the
    /// session (up to twice). Every step goes to the TestFlight log.
    private func watchCamera() {
        awaitingFirstFrame = true
        cameraWatch?.cancel()
        cameraWatch = Task { @MainActor [weak self] in
            for attempt in 1...2 {
                try? await Task.sleep(for: .seconds(2))
                guard !Task.isCancelled, let self, self.isLive, self.cameraState == .ok, self.awaitingFirstFrame else { return }
                RevealLog.add("camera: no frames after 2 s, restart \(attempt)")
                self.analysing = false
                self.camera?.restart(front: self.facing == .front)
            }
        }
    }
    func flip() {
        facing = facing == .back ? .front : .back
        torchOn = false
        target = nil; reading = nil; result = nil
        if mode == .spot, let px = pixels { target = CGPoint(x: px.width / 2, y: px.height / 2) }
        if isLive { startCamera() }
    }
    func toggleTorch() { torchOn.toggle(); camera?.setTorch(torchOn) }

    /// A live frame: keep it as the current image and read it, one analysis at a time.
    private func ingest(_ cg: CGImage) {
        guard isLive else { return }
        if awaitingFirstFrame { awaitingFirstFrame = false; cameraWatch?.cancel(); RevealLog.add("camera: first frame") }
        guard !analysing else { return }
        analysing = true
        let mode = self.mode, target = self.target, size = self.size
        Task.detached(priority: .userInitiated) {
            let img = UIImage(cgImage: cg)
            let px = PixelBuffer(img)
            var res: SceneResult?; var spot: Tone?
            if let px {
                if mode == .spot, let t = target { spot = Analyzer.sample(px, at: t, size: size).map(Naming.tone(measured:)) }
                else { res = Analyzer.analyse(px, maxPoints: 2500) }
            }
            await MainActor.run {
                self.analysing = false
                guard self.isLive else { return }
                self.image = img; self.pixels = px
                if self.mode == .spot {
                    if self.target == nil, let px { self.target = CGPoint(x: px.width / 2, y: px.height / 2) }
                    if let spot, !Self.sameLook(self.reading, spot) { self.reading = spot }
                } else if let res, !Self.sameLook(self.result?.lead?.tone, res.lead?.tone) { self.result = res }
            }
        }
    }

    /// Live readout hysteresis: ignore frame-to-frame changes the eye would not call a different colour,
    /// so the name does not flicker between neighbours (Steel Gray / Ash Gray / Pewter) while the phone moves.
    nonisolated static func sameLook(_ a: Tone?, _ b: Tone?) -> Bool {
        guard let a, let b else { return false }
        return ColorMath.deltaE2000(ColorMath.lab(a.rgb), ColorMath.lab(b.rgb)) < 3.5
    }

    /// Shutter: stop the frame immediately, then analyse it fully.
    func freeze(from screenPoint: CGPoint?) {
        guard image != nil else { return }
        lensOrigin = screenPoint; isFrozen = true
        RevealLog.add("freeze")
        pauseCamera()
        analyse()
    }
    func retake() { RevealLog.add("retake"); CaptureOverlay.shared.cancel("retake"); isFrozen = false; isCropping = false; crop = nil; inspected = nil; zoom = 1; startCamera() }

    // MARK: Photos

    func open(_ item: PhotosPickerItem) {
        loadTask?.cancel()
        isLoading = true; loadError = false
        loadTask = Task {
            let data = try? await item.loadTransferable(type: Data.self)
            guard !Task.isCancelled else { return }
            let img = data.flatMap(UIImage.init(data:)).flatMap { PhotoNormalizer.normalize($0) }
            isLoading = false
            guard let img else { loadError = true; source = .photo; isFrozen = true; image = nil; pixels = nil; result = nil; return }
            open(image: img)
        }
    }
    func cancelLoading() { loadTask?.cancel(); loadTask = nil; isLoading = false }

    func open(image img: UIImage) {
        guard let px = PixelBuffer(img) else { loadError = true; return }
        stopCamera()
        loadError = false
        source = .photo; image = img; pixels = px; isFrozen = true; crop = nil; zoom = 1; mode = .scene; target = nil; reading = nil; inspected = nil
        analyse()
        photosOpened += 1
    }

    // MARK: Reading

    func refresh() {
        if mode == .spot { readSpot() } else if let px = pixels { result = Analyzer.analyse(px, region: isFrozen ? crop : nil) }
    }
    func setMode(_ m: ScanMode) {
        mode = m
        if m == .spot, target == nil, let px = pixels { target = CGPoint(x: px.width / 2, y: px.height / 2) }
        refresh()
    }
    func retarget(_ p: CGPoint) { target = p; if mode != .spot { mode = .spot }; readSpot() }
    func nudge(dx: CGFloat, dy: CGFloat) { guard let t = target else { return }; retarget(CGPoint(x: t.x + dx, y: t.y + dy)) }
    func readSpot() {
        guard let px = pixels, let t = target else { reading = nil; return }
        let c = CGPoint(x: min(CGFloat(px.width - 1), max(0, t.x)), y: min(CGFloat(px.height - 1), max(0, t.y)))
        target = c
        reading = Analyzer.sample(px, at: c, size: size).map(Naming.tone(measured:))
    }
    func analyse() {
        guard let px = pixels else { return }
        result = Analyzer.analyse(px, region: crop)
        if mode == .spot { readSpot() }
    }

    // MARK: Crop
    func beginCrop() { isCropping = true; cropDraft = crop ?? image.map { CGRect(x: $0.size.width * 0.1, y: $0.size.height * 0.3, width: $0.size.width * 0.8, height: $0.size.height * 0.4) } }
    func applyCrop() { crop = cropDraft; isCropping = false; analyse() }
    func cancelCrop() { cropDraft = nil; isCropping = false }
    func resetCrop() { crop = nil; analyse() }
}
