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

    let camera: LiveCamera?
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
    /// The live picture should be running right now. False while frozen, on another tab, or in the background, so
    /// late camera notifications can't switch the camera back on or show "Camera paused" for nothing.
    private(set) var wantsCamera = false
    /// The scanner is the visible screen (not another tab, not under a pushed page).
    var isOnScreen = false {
        didSet { if isOnScreen, let p = waitingPhoto { waitingPhoto = nil; show(p) } }
    }
    /// A photo that became ready while another tab or page was open. Showing it there hid that tab's bar (no way back)
    /// and poured over it, so it waits for the scanner. The inner nil is a photo that didn't open.
    @ObservationIgnored private var waitingPhoto: PreparedPhoto??
    private var stalled = false      // the watchdog gave up; a late frame puts the live picture back
    /// Replaced in tests.
    @ObservationIgnored var authorization: () -> CameraState = ScanSession.currentAuthorization
    var backdrop: UIImage?           // small, already blurred copy of the frozen picture, for the space around it
    /// How long the watchdog waits for a first frame before each step. Shorter in tests.
    @ObservationIgnored var watchStep: Duration = .seconds(2)
    private var cameraWatch: Task<Void, Never>?
    private var idleStop: Task<Void, Never>?
    private var loadTask: Task<Void, Never>?
    /// The capture pour in progress, if any. Kept here (not in the view) so it survives view rebuilds.
    var reveal: CaptureReveal?

    var isLive: Bool { source == .camera && !isFrozen }
    /// The front camera is shown like a mirror; its pixels are not mirrored.
    var isMirrored: Bool { facing == .front && source == .camera }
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

    /// Tests pass a camera of their own: without a device behind it, it is a camera that never sends a picture.
    init(camera: LiveCamera? = (LiveCamera.isAvailable && !LaunchConfig.uiTest) ? LiveCamera() : nil) {
        self.camera = camera
        camera?.onFrame = { [weak self] cg in Task { @MainActor in self?.ingest(cg) } }
        camera?.onRuntimeError = { [weak self] why in Task { @MainActor in
            guard let self else { return }
            RevealLog.add("camera error \(why)")
            if self.wantsCamera, self.isLive, self.cameraState == .ok {
                self.camera?.restart(front: self.facing == .front)
                // Already waiting for a first picture: a camera that fails again and again must still reach "Try again".
                if !self.awaitingFirstFrame { self.watchCamera() }
            }
        } }
        camera?.onInterrupted = { [weak self] on in Task { @MainActor in self?.cameraInterrupted(on) } }
    }

    /// Another app or a call took the camera (true) or gave it back (false).
    func cameraInterrupted(_ on: Bool) {
        RevealLog.add(on ? "camera interrupted" : "camera interruption ended")
        if on {
            guard wantsCamera, isLive else { return }   // a frozen frame, a photo or another tab doesn't need the camera
            cameraWatch?.cancel(); torchOn = false; cameraState = .interrupted
        } else if cameraState == .interrupted {
            cameraState = .ok
            if wantsCamera, isLive { startCamera() }
        }
    }

    /// The scanner came (back) on screen, or the app came back to the front: read the permission again (it may have
    /// changed in Settings) and start the live picture. Also clears an interruption left over from the background.
    func resumeCamera() {
        guard isOnScreen, isLive else { return }
        cameraState = authorization()
        startCamera()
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
        wantsCamera = true; stalled = false
        source = .camera; isFrozen = false; crop = nil; result = nil; reading = nil
        if let camera {
            image = nil; pixels = nil
            camera.start(front: facing == .front)
            RevealLog.add("camera start")
            watchCamera()
        } else {
            // Simulator / UI tests: the bundled café photo stands in for the live feed.
            image = WelcomeArt.cafe; pixels = image.flatMap(PixelBuffer.init)
            if mode == .spot, target == nil, let px = pixels { target = CGPoint(x: px.width / 2, y: px.height / 2) }
            refresh()
        }
    }
    func stopCamera() { wantsCamera = false; idleStop?.cancel(); camera?.stop(); torchOn = false; cameraWatch?.cancel() }

    /// Shutter: stopping the session here made every Retake wait about half a second for a restart, and could block
    /// the main thread while the preview was being removed. Keep it running, unread, and stop only if the frozen
    /// frame stays up for a while (which also turns the iOS camera indicator off).
    private func pauseCamera() {
        cameraWatch?.cancel()
        wantsCamera = false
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
            guard let step = self?.watchStep else { return }
            for attempt in 1...2 {
                try? await Task.sleep(for: step)
                guard !Task.isCancelled, let self, self.isLive, self.cameraState == .ok, self.awaitingFirstFrame else { return }
                RevealLog.add("camera: no frames after 2 s, restart \(attempt)")
                self.analysing = false
                self.camera?.restart(front: self.facing == .front)
            }
            // Still nothing: say so and offer "Try again" instead of a black screen.
            try? await Task.sleep(for: step)
            guard !Task.isCancelled, let self, self.isLive, self.cameraState == .ok, self.awaitingFirstFrame else { return }
            RevealLog.add("camera: gave up waiting for frames")
            self.stalled = true; self.cameraState = .interrupted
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
        if stalled { stalled = false; cameraState = .ok }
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
        cancelLoading()          // a photo still on its way must not replace the picture just taken
        lensOrigin = screenPoint; isFrozen = true
        backdrop = pixels.flatMap(Backdrop.make)
        RevealLog.add("freeze")
        pauseCamera()
        analyse()
    }
    /// Back to the live camera, from a frozen frame, an imported photo or a photo that didn't open. Without camera
    /// permission this lands on the screen that explains it, instead of staying stuck on the photo.
    func retake() {
        RevealLog.add("retake"); CaptureOverlay.shared.cancel("retake")
        cancelLoading()          // nor pull the person away from the camera they just went back to
        if source == .photo { source = .camera; image = nil; pixels = nil; result = nil; reading = nil; target = nil }
        loadError = false; backdrop = nil
        isFrozen = false; isCropping = false; crop = nil; inspected = nil; zoom = 1
        cameraState = authorization()
        startCamera()
    }

    // MARK: Photos

    func open(_ item: PhotosPickerItem) {
        open {
            guard let data = try? await item.loadTransferable(type: Data.self), !Task.isCancelled else { return nil }
            // Decoding and reading a big photo takes a while: never on the main thread.
            return await Task.detached(priority: .userInitiated) { PreparedPhoto(data: data) }.value
        }
    }
    func open(prepare: @escaping () async -> PreparedPhoto?) {
        loadTask?.cancel(); waitingPhoto = nil
        isLoading = true; loadError = false
        loadTask = Task {
            let photo = await prepare()
            guard !Task.isCancelled else { return }
            isLoading = false
            if isOnScreen { show(photo) } else { waitingPhoto = .some(photo) }
        }
    }
    func cancelLoading() {
        loadTask?.cancel(); loadTask = nil; waitingPhoto = nil; isLoading = false
        if source == .photo, image == nil { loadError = true }      // back to "Couldn't open", which has the way out
    }

    /// Shows a photo that is ready, or the "Couldn't open" screen for nil.
    func show(_ photo: PreparedPhoto?) {
        stopCamera()
        isCropping = false; crop = nil; cropDraft = nil; zoom = 1; target = nil; reading = nil; inspected = nil
        source = .photo; isFrozen = true; loadError = photo == nil
        image = photo?.image; pixels = photo?.pixels; result = photo?.result; backdrop = photo?.backdrop
        guard photo != nil else { return }
        mode = .scene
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
    /// One pixel in the direction seen on screen.
    func nudge(dx: CGFloat, dy: CGFloat) { guard let t = target else { return }; retarget(CGPoint(x: t.x + (isMirrored ? -dx : dx), y: t.y + dy)) }
    func readSpot() {
        guard let px = pixels, let t = target else { reading = nil; return }
        let c = CGPoint(x: min(CGFloat(px.width - 1), max(0, t.x)), y: min(CGFloat(px.height - 1), max(0, t.y)))
        target = c
        reading = Analyzer.sample(px, at: c, size: size).map(Naming.tone(measured:))
    }
    func analyse() {
        guard let px = pixels else { return }
        result = Analyzer.analyse(px, region: crop); inspected = nil      // the marked band belonged to the old result
        if mode == .spot { readSpot() }
    }

    // MARK: Crop
    func beginCrop() { guard image != nil else { return }; zoom = 1; isCropping = true; cropDraft = crop ?? image.map { CGRect(x: $0.size.width * 0.1, y: $0.size.height * 0.3, width: $0.size.width * 0.8, height: $0.size.height * 0.4) } }
    func applyCrop() { crop = cropDraft; isCropping = false; analyse() }
    func cancelCrop() { cropDraft = nil; isCropping = false }
    func resetCrop() { crop = nil; analyse() }
}

/// An imported photo with everything the scanner needs already worked out, so it can be made off the main thread.
struct PreparedPhoto: @unchecked Sendable {
    let image: UIImage, pixels: PixelBuffer, result: SceneResult, backdrop: UIImage?
    init?(data: Data) {
        guard let raw = UIImage(data: data), let img = PhotoNormalizer.normalize(raw) else { return nil }
        self.init(image: img)
    }
    init?(image: UIImage) {
        guard let px = PixelBuffer(image) else { return nil }
        self.image = image; pixels = px; result = Analyzer.analyse(px); backdrop = Backdrop.make(px)
    }
}
