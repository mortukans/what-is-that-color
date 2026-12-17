import SwiftUI
import Observation

/// Where frames come from. The design pass uses `SimulatedCamera` (the café photo); production swaps in an
/// AVCaptureSession-backed feed that delivers sRGB CVPixelBuffers at ~12 Hz to the same API.
protocol CameraFeed {
    func currentFrame(facing: ScanSession.Facing) -> UIImage?
}
struct SimulatedCamera: CameraFeed {
    var scene: SampleImage = .cafe
    func currentFrame(facing: ScanSession.Facing) -> UIImage? {
        // Pixels are delivered unmirrored. The front-camera preview is mirrored in the view, and screen↔image mapping
        // applies the same mirror, so the same object is read before and after freezing or rotating.
        scene.image
    }
}

@Observable @MainActor
final class ScanSession {
    enum Source: Equatable { case camera, photo(SampleImage) }
    enum Facing { case back, front }
    enum CameraState: Equatable { case notDetermined, ok, denied, restricted, interrupted }
    enum SheetDetent { case collapsed, medium, large }

    var feed: any CameraFeed = SimulatedCamera()
    var cameraState: CameraState = .notDetermined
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
    var lensOrigin: CGPoint?        // screen point the freeze outline starts from

    var isLive: Bool { source == .camera && !isFrozen }
    var sourceKind: SourceKind { if case .photo = source { return .photo }; return .camera }

    // MARK: Camera
    func startCamera() {
        guard cameraState == .ok else { return }
        source = .camera; isFrozen = false; crop = nil; result = nil
        image = feed.currentFrame(facing: facing)
        pixels = image.flatMap(PixelBuffer.init)
        refresh()
    }
    func flip() { facing = facing == .back ? .front : .back; if isLive { startCamera() } }

    /// Shutter: stop the frame immediately, then analyse. The UI morphs the lens outline into the coverage strip.
    func freeze(from screenPoint: CGPoint?) {
        guard image != nil else { return }
        lensOrigin = screenPoint; isFrozen = true; analyse()
    }
    func retake() { isFrozen = false; isCropping = false; crop = nil; inspected = nil; zoom = 1; startCamera() }

    // MARK: Photos
    func open(_ sample: SampleImage) async {
        isLoading = true; loadError = false
        if sample.isInCloud { try? await Task.sleep(for: .seconds(1.2)) }   // simulated iCloud download
        isLoading = false
        guard let img = sample.image, let px = PixelBuffer(img) else { loadError = true; return }
        source = .photo(sample); image = img; pixels = px; isFrozen = true; crop = nil; zoom = 1; mode = .scene; target = nil
        analyse()
    }

    // MARK: Reading
    func refresh() {
        if mode == .spot { readSpot() } else if !isFrozen, let px = pixels { result = Analyzer.analyse(px, staged: stagedForSource) }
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
        reading = Analyzer.sample(px, at: t, size: size).map(Naming.tone(measured:))
    }
    func analyse() {
        guard let px = pixels else { return }
        result = Analyzer.analyse(px, region: crop, staged: stagedForSource)
    }
    private var stagedForSource: [SharedTone]? {
        switch source { case .camera: return facing == .back ? SampleImage.cafe.staged : nil; case .photo(let s): return s.staged }
    }

    // MARK: Crop
    func beginCrop() { isCropping = true; cropDraft = crop ?? image.map { CGRect(x: $0.size.width * 0.1, y: $0.size.height * 0.3, width: $0.size.width * 0.8, height: $0.size.height * 0.4) } }
    func applyCrop() { crop = cropDraft; isCropping = false; analyse() }
    func cancelCrop() { cropDraft = nil; isCropping = false }
    func resetCrop() { crop = nil; analyse() }
}
