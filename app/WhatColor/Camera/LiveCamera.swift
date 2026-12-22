import AVFoundation
import CoreImage
import SwiftUI
import UIKit

/// Camera for "Point at it": a live preview layer plus upright, unmirrored sRGB frames a few times a second for
/// analysis. Frames live in memory only and are never written anywhere.
final class LiveCamera: NSObject, AVCaptureVideoDataOutputSampleBufferDelegate, @unchecked Sendable {
    static var isAvailable: Bool { AVCaptureDevice.default(for: .video) != nil }

    let session = AVCaptureSession()
    private let queue = DispatchQueue(label: "live-camera")
    private let output = AVCaptureVideoDataOutput()
    private var input: AVCaptureDeviceInput?
    private let ci = CIContext(options: [.workingColorSpace: CGColorSpace(name: CGColorSpace.sRGB)!])
    private var lastFrame: CFTimeInterval = 0
    private var paused = false                       // capture queue only
    private var observers: [NSObjectProtocol] = []

    /// Called on the capture queue with an upright frame (at most ~7 per second).
    var onFrame: (@Sendable (CGImage) -> Void)?
    var onInterrupted: (@Sendable (Bool) -> Void)?
    var onRuntimeError: (@Sendable (String) -> Void)?

    override init() {
        super.init()
        let nc = NotificationCenter.default
        observers.append(nc.addObserver(forName: AVCaptureSession.wasInterruptedNotification, object: session, queue: nil) { [weak self] _ in self?.onInterrupted?(true) })
        observers.append(nc.addObserver(forName: AVCaptureSession.interruptionEndedNotification, object: session, queue: nil) { [weak self] _ in self?.onInterrupted?(false) })
        observers.append(nc.addObserver(forName: AVCaptureSession.runtimeErrorNotification, object: session, queue: nil) { [weak self] n in
            let e = n.userInfo?[AVCaptureSessionErrorKey] as? NSError
            self?.onRuntimeError?(e.map { "\($0.domain) \($0.code)" } ?? "unknown")
        })
    }
    deinit { for o in observers { NotificationCenter.default.removeObserver(o) } }

    func start(front: Bool) {
        queue.async { [self] in
            paused = false
            configure(front: front)
            if !session.isRunning { session.startRunning() }
        }
    }
    /// Frozen frame: the session keeps running so Retake is instant, but no frame is read.
    func pause() { queue.async { [self] in paused = true } }
    func stop() { queue.async { [self] in if session.isRunning { session.stopRunning() } } }
    /// Full stop and start, for a session that is "running" but delivers no frames.
    func restart(front: Bool) {
        queue.async { [self] in
            paused = false
            if session.isRunning { session.stopRunning() }
            configure(front: front)
            session.startRunning()
        }
    }

    private func configure(front: Bool) {
        let position: AVCaptureDevice.Position = front ? .front : .back
        if let current = input, current.device.position == position { return }
        guard let dev = AVCaptureDevice.default(.builtInWideAngleCamera, for: .video, position: position),
              let newInput = try? AVCaptureDeviceInput(device: dev) else { return }
        session.beginConfiguration()
        if session.canSetSessionPreset(.hd1280x720) { session.sessionPreset = .hd1280x720 }
        if let current = input { session.removeInput(current) }
        if session.canAddInput(newInput) { session.addInput(newInput); input = newInput }
        if !session.outputs.contains(output) {
            output.videoSettings = [kCVPixelBufferPixelFormatTypeKey as String: kCVPixelFormatType_32BGRA]
            output.alwaysDiscardsLateVideoFrames = true
            output.setSampleBufferDelegate(self, queue: queue)
            if session.canAddOutput(output) { session.addOutput(output) }
        }
        if let c = output.connection(with: .video) {
            if c.isVideoRotationAngleSupported(90) { c.videoRotationAngle = 90 }
            if c.isVideoMirroringSupported { c.automaticallyAdjustsVideoMirroring = false; c.isVideoMirrored = false }   // pixels stay unmirrored
        }
        session.commitConfiguration()
    }

    var hasTorch: Bool { input?.device.hasTorch ?? false }
    func setTorch(_ on: Bool) {
        queue.async { [self] in
            guard let dev = input?.device, dev.hasTorch, (try? dev.lockForConfiguration()) != nil else { return }
            dev.torchMode = on ? .on : .off
            dev.unlockForConfiguration()
        }
    }

    func captureOutput(_ output: AVCaptureOutput, didOutput sampleBuffer: CMSampleBuffer, from connection: AVCaptureConnection) {
        let now = CACurrentMediaTime()
        guard !paused, now - lastFrame > 0.14, let pb = CMSampleBufferGetImageBuffer(sampleBuffer) else { return }
        lastFrame = now
        let image = CIImage(cvPixelBuffer: pb)
        guard let cg = ci.createCGImage(image, from: image.extent, format: .RGBA8, colorSpace: CGColorSpace(name: CGColorSpace.sRGB)!) else { return }
        onFrame?(cg)
    }
}

/// The live preview. Aspect-fill, so it lines up with the "cover" geometry used to map touches to frame pixels.
struct CameraPreview: UIViewRepresentable {
    let session: AVCaptureSession
    func makeUIView(context: Context) -> PreviewView {
        let v = PreviewView()
        v.layer.backgroundColor = UIColor.black.cgColor
        v.previewLayer.session = session
        v.previewLayer.videoGravity = .resizeAspectFill
        return v
    }
    func updateUIView(_ v: PreviewView, context: Context) {
        if let c = v.previewLayer.connection, c.isVideoRotationAngleSupported(90) { c.videoRotationAngle = 90 }
    }
    final class PreviewView: UIView {
        override class var layerClass: AnyClass { AVCaptureVideoPreviewLayer.self }
        var previewLayer: AVCaptureVideoPreviewLayer { layer as! AVCaptureVideoPreviewLayer }
    }
}

/// Imported photos are redrawn once into 8-bit sRGB, upright, at most 2400 px on the long side, so every reading
/// (and every copied HEX) uses the same colour space as the analysis.
enum PhotoNormalizer {
    static func normalize(_ image: UIImage, maxSide: CGFloat = 2400) -> UIImage? {
        let px = CGSize(width: image.size.width * image.scale, height: image.size.height * image.scale)
        guard px.width > 0, px.height > 0 else { return nil }
        let k = min(1, maxSide / max(px.width, px.height))
        let size = CGSize(width: (px.width * k).rounded(), height: (px.height * k).rounded())
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1
        format.preferredRange = .standard
        format.opaque = false
        return UIGraphicsImageRenderer(size: size, format: format).image { _ in image.draw(in: CGRect(origin: .zero, size: size)) }
    }
}
