import AVFoundation
import UIKit
import simd

/// Statistics of one camera frame, measured on the centre 40 % of the picture.
struct FrameStats: Sendable {
    /// Mean linear-light RGB (0…1) of the centre crop.
    var mean: SIMD3<Double>
    /// How uneven the crop is: std-dev / mean of the luminance of a 4 × 4 grid of cells. A held-up object close to the
    /// lens is out of focus and smooth (low); a room seen through an uncovered camera has structure (high).
    var unevenness: Double
    /// Share of sampled pixels with a clipped channel.
    var clipped: Double
    /// Exposure of the frame: duration (s) × ISO / 100. Signal ∝ light × exposure, so mean / exposure is comparable
    /// between readings taken at different exposures.
    var exposure: Double
    var time: CFTimeInterval

    var luminance: Double { 0.2126 * mean.x + 0.7152 * mean.y + 0.0722 * mean.z }
    /// Light per unit exposure.
    var normalized: SIMD3<Double> { mean / max(exposure, 1e-9) }

    static func average(_ s: [FrameStats]) -> FrameStats? {
        guard let first = s.first else { return nil }
        let n = Double(s.count)
        return FrameStats(mean: s.map(\.mean).reduce(.zero, +) / n,
                          unevenness: s.map(\.unevenness).reduce(0, +) / n,
                          clipped: s.map(\.clipped).reduce(0, +) / n,
                          exposure: s.map(\.exposure).reduce(0, +) / n,
                          time: first.time)
    }
}

/// Front camera used as a light meter for "Hold it up". It never records or keeps frames: each frame is reduced to a
/// few numbers on the capture queue and dropped.
final class FrontLightMeter: NSObject, AVCaptureVideoDataOutputSampleBufferDelegate, @unchecked Sendable {
    static var isAvailable: Bool { AVCaptureDevice.default(.builtInWideAngleCamera, for: .video, position: .front) != nil }

    private let session = AVCaptureSession()
    private let queue = DispatchQueue(label: "front-light-meter")
    private var device: AVCaptureDevice?
    private var configured = false

    private let lock = NSLock()
    private var _latest: FrameStats?
    private var _count = 0
    /// Latest frame statistics and a counter that increases with every frame.
    var latest: (FrameStats?, Int) { lock.lock(); defer { lock.unlock() }; return (_latest, _count) }

    // sRGB-encoded byte → linear light
    private static let lut: [Double] = (0..<256).map { i in
        let c = Double(i) / 255; return c <= 0.04045 ? c / 12.92 : pow((c + 0.055) / 1.055, 2.4)
    }

    // MARK: Session

    func start() {
        queue.async { [self] in
            if !configured { configure() }
            if configured && !session.isRunning { session.startRunning() }
        }
    }
    func stop() {
        queue.async { [self] in if session.isRunning { session.stopRunning() } }
    }

    private func configure() {
        guard let dev = AVCaptureDevice.default(.builtInWideAngleCamera, for: .video, position: .front),
              let input = try? AVCaptureDeviceInput(device: dev) else { return }
        session.beginConfiguration()
        session.sessionPreset = session.canSetSessionPreset(.vga640x480) ? .vga640x480 : .medium
        guard session.canAddInput(input) else { session.commitConfiguration(); return }
        session.addInput(input)
        let out = AVCaptureVideoDataOutput()
        out.videoSettings = [kCVPixelBufferPixelFormatTypeKey as String: kCVPixelFormatType_32BGRA]
        out.alwaysDiscardsLateVideoFrames = true
        out.setSampleBufferDelegate(self, queue: queue)
        guard session.canAddOutput(out) else { session.commitConfiguration(); return }
        session.addOutput(out)
        session.commitConfiguration()
        device = dev
        if (try? dev.lockForConfiguration()) != nil {
            if dev.activeFormat.isVideoHDRSupported { dev.automaticallyAdjustsVideoHDREnabled = false; dev.isVideoHDREnabled = false }
            if dev.isLowLightBoostSupported { dev.automaticallyEnablesLowLightBoostWhenAvailable = false }
            dev.activeVideoMinFrameDuration = CMTime(value: 1, timescale: 30)
            dev.unlockForConfiguration()
        }
        configured = true
    }

    // MARK: Exposure and white balance

    /// Auto exposure on, white balance fixed to the screen's own white (D65) so the object's colour is not "corrected" away.
    func prepareForReading() {
        queue.async { [self] in
            guard let dev = device, (try? dev.lockForConfiguration()) != nil else { return }
            if dev.isExposureModeSupported(.continuousAutoExposure) { dev.exposureMode = .continuousAutoExposure }
            if dev.isWhiteBalanceModeSupported(.locked) {
                var g = dev.deviceWhiteBalanceGains(for: AVCaptureDevice.WhiteBalanceTemperatureAndTintValues(temperature: 6500, tint: 0))
                let mx = dev.maxWhiteBalanceGain
                g.redGain = min(mx, max(1, g.redGain)); g.greenGain = min(mx, max(1, g.greenGain)); g.blueGain = min(mx, max(1, g.blueGain))
                dev.setWhiteBalanceModeLocked(with: g, completionHandler: nil)
            }
            dev.unlockForConfiguration()
        }
    }
    var isAdjustingExposure: Bool { device?.isAdjustingExposure ?? false }

    /// Freeze exposure at its current value: the lit, dark and lit-again frames must share one exposure.
    func lockExposure() async {
        await withCheckedContinuation { (c: CheckedContinuation<Void, Never>) in
            queue.async { [self] in
                guard let dev = device, (try? dev.lockForConfiguration()) != nil else { c.resume(); return }
                if dev.isExposureModeSupported(.custom) {
                    let d = dev.exposureDuration, iso = min(max(dev.iso, dev.activeFormat.minISO), dev.activeFormat.maxISO)
                    dev.setExposureModeCustom(duration: d, iso: iso) { _ in c.resume() }
                } else {
                    if dev.isExposureModeSupported(.locked) { dev.exposureMode = .locked }
                    c.resume()
                }
                dev.unlockForConfiguration()
            }
        }
    }
    func releaseExposure() {
        queue.async { [self] in
            guard let dev = device, (try? dev.lockForConfiguration()) != nil else { return }
            if dev.isExposureModeSupported(.continuousAutoExposure) { dev.exposureMode = .continuousAutoExposure }
            if dev.isWhiteBalanceModeSupported(.continuousAutoWhiteBalance) { dev.whiteBalanceMode = .continuousAutoWhiteBalance }
            dev.unlockForConfiguration()
        }
    }

    // MARK: Frames

    /// Waits for `count` frames that started after now + `settle` seconds and returns their average.
    func capture(count: Int = 4, settle: Double = 0.12, timeout: Double = 1.5) async -> FrameStats? {
        let from = CACurrentMediaTime() + settle
        let deadline = CACurrentMediaTime() + settle + timeout
        var got: [FrameStats] = []; var seen = latest.1
        while got.count < count && CACurrentMediaTime() < deadline {
            try? await Task.sleep(for: .milliseconds(15))
            let (s, n) = latest
            if n != seen, let s { seen = n; if s.time >= from { got.append(s) } }
        }
        return FrameStats.average(got)
    }

    func captureOutput(_ output: AVCaptureOutput, didOutput sampleBuffer: CMSampleBuffer, from connection: AVCaptureConnection) {
        guard let pb = CMSampleBufferGetImageBuffer(sampleBuffer) else { return }
        let exposure: Double = {
            guard let d = device else { return 1 }
            return CMTimeGetSeconds(d.exposureDuration) * Double(d.iso) / 100
        }()
        guard let s = Self.stats(pb, exposure: exposure) else { return }
        lock.lock(); _latest = s; _count += 1; lock.unlock()
    }

    static func stats(_ pb: CVPixelBuffer, exposure: Double) -> FrameStats? {
        CVPixelBufferLockBaseAddress(pb, .readOnly); defer { CVPixelBufferUnlockBaseAddress(pb, .readOnly) }
        guard let base = CVPixelBufferGetBaseAddress(pb) else { return nil }
        let w = CVPixelBufferGetWidth(pb), h = CVPixelBufferGetHeight(pb), row = CVPixelBufferGetBytesPerRow(pb)
        let p = base.assumingMemoryBound(to: UInt8.self)
        let x0 = Int(Double(w) * 0.3), x1 = Int(Double(w) * 0.7), y0 = Int(Double(h) * 0.3), y1 = Int(Double(h) * 0.7)
        var sum = SIMD3<Double>.zero, n = 0.0, clipped = 0.0
        var cells = [Double](repeating: 0, count: 16), cellN = [Double](repeating: 0, count: 16)
        let lut = Self.lut
        var y = y0
        while y < y1 {
            var x = x0
            let cy = min(3, (y - y0) * 4 / max(1, y1 - y0))
            while x < x1 {
                let k = y * row + x * 4
                let b = p[k], g = p[k + 1], r = p[k + 2]
                if r >= 250 || g >= 250 || b >= 250 { clipped += 1 }
                let v = SIMD3(lut[Int(r)], lut[Int(g)], lut[Int(b)])
                sum += v; n += 1
                let cx = min(3, (x - x0) * 4 / max(1, x1 - x0))
                cells[cy * 4 + cx] += 0.2126 * v.x + 0.7152 * v.y + 0.0722 * v.z; cellN[cy * 4 + cx] += 1
                x += 4
            }
            y += 4
        }
        guard n > 0 else { return nil }
        let lum = zip(cells, cellN).map { $1 > 0 ? $0 / $1 : 0 }
        let m = lum.reduce(0, +) / 16
        let sd = sqrt(lum.map { ($0 - m) * ($0 - m) }.reduce(0, +) / 16)
        return FrameStats(mean: sum / n, unevenness: m > 1e-4 ? sd / m : 0, clipped: clipped / n, exposure: exposure, time: CACurrentMediaTime())
    }
}

/// The screen-white reference: camera response (per unit exposure) to a white sheet of paper lit by the white screen.
/// Recorded once in Settings › Calibrate, or on first use.
struct ScreenWhite: Codable, Equatable {
    var normalized: SIMD3<Double>
    var date: Date

    private static let key = "screenWhite.v1"
    static var saved: ScreenWhite? {
        get { UserDefaults.standard.data(forKey: key).flatMap { try? JSONDecoder().decode(ScreenWhite.self, from: $0) } }
        set { UserDefaults.standard.set(newValue.flatMap { try? JSONEncoder().encode($0) }, forKey: key) }
    }
    /// Office paper reflects about 90 % of the light; it is the stand-in for a perfect white.
    static let paperReflectance = 0.9
}
