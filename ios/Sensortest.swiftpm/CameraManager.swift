import AVFoundation
import Vision
import SwiftUI

/// Beide Kameras gleichzeitig: Frontkamera für das Gesicht, Rückkamera (mit Licht) für den Finger.
/// Bilder werden nur im Speicher ausgewertet und nie gesichert.
final class CameraManager: NSObject, ObservableObject {

    struct Channel {
        var bpm: Double?
        var quality: Double = 0
        var calm: Double = 0
        var signal: Double = 0
        var curve: [Double] = []
        var beats: Int = 0
        var rmssd: Double?
    }

    @Published var face = Channel()
    @Published var finger = Channel()
    @Published var running = false
    @Published var faceFound = false
    @Published var message = "Bereit."
    @Published var csvURL: URL?

    let session = AVCaptureMultiCamSession()
    let previewLayer: AVCaptureVideoPreviewLayer

    private let frontOut = AVCaptureVideoDataOutput()
    private let backOut = AVCaptureVideoDataOutput()
    private var backDevice: AVCaptureDevice?
    private let sessionQueue = DispatchQueue(label: "session")
    private let frontQueue = DispatchQueue(label: "front")
    private let backQueue = DispatchQueue(label: "back")

    private let faceProc = PulseProcessor(usePOS: true)
    private let fingerProc = PulseProcessor(usePOS: false)
    private var faceRect: CGRect?
    private var frontFrames = 0
    private var configured = false
    private var t0: Double = 0
    private var lastUI: Double = 0

    override init() {
        previewLayer = AVCaptureVideoPreviewLayer(sessionWithNoConnection: session)
        previewLayer.videoGravity = .resizeAspectFill
        super.init()
    }

    // MARK: Start / Stopp

    func start() {
        guard AVCaptureMultiCamSession.isMultiCamSupported else {
            message = "Dieses iPhone kann nicht beide Kameras gleichzeitig nutzen (ab iPhone XS/XR möglich)."
            return
        }
        AVCaptureDevice.requestAccess(for: .video) { ok in
            guard ok else {
                DispatchQueue.main.async { self.message = "Kein Kamerazugriff. Bitte in Einstellungen › Sensortest erlauben." }
                return
            }
            self.sessionQueue.async {
                if !self.configured {
                    self.configured = self.configure()
                    guard self.configured else { return }
                }
                self.faceProc.reset(); self.fingerProc.reset()
                self.t0 = CACurrentMediaTime()
                self.session.startRunning()
                self.setTorch(true)
                DispatchQueue.main.async {
                    self.running = true
                    self.csvURL = nil
                    self.message = "Messung läuft."
                }
            }
        }
    }

    func stop() {
        sessionQueue.async {
            self.setTorch(false)
            self.session.stopRunning()
            let url = self.writeCSV()
            DispatchQueue.main.async {
                self.running = false
                self.csvURL = url
                self.message = "Gestoppt. Die Kurven können Sie als CSV teilen."
            }
        }
    }

    // MARK: Einrichtung

    private func configure() -> Bool {
        session.beginConfiguration()
        defer { session.commitConfiguration() }

        guard
            let front = AVCaptureDevice.default(.builtInWideAngleCamera, for: .video, position: .front),
            let back = AVCaptureDevice.default(.builtInWideAngleCamera, for: .video, position: .back),
            let fIn = try? AVCaptureDeviceInput(device: front),
            let bIn = try? AVCaptureDeviceInput(device: back),
            session.canAddInput(fIn), session.canAddInput(bIn)
        else { fail("Kameras konnten nicht geöffnet werden."); return false }

        session.addInputWithNoConnections(fIn)
        session.addInputWithNoConnections(bIn)
        backDevice = back

        for out in [frontOut, backOut] {
            out.videoSettings = [kCVPixelBufferPixelFormatTypeKey as String: kCVPixelFormatType_32BGRA]
            out.alwaysDiscardsLateVideoFrames = true
            guard session.canAddOutput(out) else { fail("Ausgabe nicht möglich."); return false }
            session.addOutputWithNoConnections(out)
        }
        frontOut.setSampleBufferDelegate(self, queue: frontQueue)
        backOut.setSampleBufferDelegate(self, queue: backQueue)

        guard
            let fPort = fIn.ports(for: .video, sourceDeviceType: front.deviceType, sourceDevicePosition: .front).first,
            let bPort = bIn.ports(for: .video, sourceDeviceType: back.deviceType, sourceDevicePosition: .back).first
        else { fail("Kamera-Anschlüsse fehlen."); return false }

        let fConn = AVCaptureConnection(inputPorts: [fPort], output: frontOut)
        let bConn = AVCaptureConnection(inputPorts: [bPort], output: backOut)
        let pConn = AVCaptureConnection(inputPort: fPort, videoPreviewLayer: previewLayer)
        for c in [fConn, bConn, pConn] {
            guard session.canAddConnection(c) else { fail("Verbindung nicht möglich."); return false }
            session.addConnection(c)
        }
        if fConn.isVideoOrientationSupported { fConn.videoOrientation = .portrait }
        if pConn.isVideoOrientationSupported { pConn.videoOrientation = .portrait }
        if pConn.isVideoMirroringSupported {
            pConn.automaticallyAdjustsVideoMirroring = false
            pConn.isVideoMirrored = true
        }

        pickFormat(front)
        pickFormat(back)

        if session.hardwareCost > 1.0 {
            fail("Die Kameras überfordern dieses iPhone (Hardware-Last \(String(format: "%.2f", session.hardwareCost))).")
            return false
        }
        return true
    }

    /// Kleines, mehrkamerafähiges Format mit 30 Bildern pro Sekunde
    private func pickFormat(_ d: AVCaptureDevice) {
        let candidates = d.formats.filter { f in
            f.isMultiCamSupported &&
            f.videoSupportedFrameRateRanges.contains { $0.maxFrameRate >= 30 && $0.minFrameRate <= 30 }
        }
        let best = candidates.min { a, b in
            let wa = CMVideoFormatDescriptionGetDimensions(a.formatDescription).width
            let wb = CMVideoFormatDescriptionGetDimensions(b.formatDescription).width
            return abs(Int(wa) - 640) < abs(Int(wb) - 640)
        }
        guard let best, (try? d.lockForConfiguration()) != nil else { return }
        d.activeFormat = best
        d.activeVideoMinFrameDuration = CMTime(value: 1, timescale: 30)
        d.activeVideoMaxFrameDuration = CMTime(value: 1, timescale: 30)
        d.unlockForConfiguration()
    }

    private func setTorch(_ on: Bool) {
        guard let d = backDevice, d.hasTorch, (try? d.lockForConfiguration()) != nil else { return }
        if on { try? d.setTorchModeOn(level: 0.6) } else { d.torchMode = .off }
        d.unlockForConfiguration()
    }

    private func fail(_ text: String) {
        DispatchQueue.main.async { self.message = text }
    }

    // MARK: CSV

    private func writeCSV() -> URL? {
        let stamp = ISO8601DateFormatter().string(from: Date()).replacingOccurrences(of: ":", with: "-")
        let url = FileManager.default.temporaryDirectory.appendingPathComponent("sensortest_iphone_\(stamp).csv")
        var text = "kanal,zeit_ms_epoch,rohsignal,gefiltert,bpm_schaetzung,kontakt\n"
        text += faceProc.csv.map { "gesicht," + $0 }.joined(separator: "\n")
        text += "\n"
        text += fingerProc.csv.map { "finger," + $0 }.joined(separator: "\n")
        do { try text.write(to: url, atomically: true, encoding: .utf8); return url } catch { return nil }
    }

    // MARK: UI-Aktualisierung (ca. 10-mal pro Sekunde)

    private func publish() {
        let now = CACurrentMediaTime()
        guard now - lastUI > 0.1 else { return }
        lastUI = now
        func channel(_ p: PulseProcessor) -> Channel {
            var c = Channel()
            c.bpm = p.bpm
            c.quality = p.quality
            c.calm = max(0, min(1, 1 - (p.motion - 0.4) / 3))
            c.signal = p.bpm == nil ? 0 : max(0, min(1, (p.snr + 4) / 10))
            c.curve = p.filt.suffix(240).map { $0.y }
            c.beats = p.peaks.count
            c.rmssd = p.rmssd(now: now)
            return c
        }
        let f = channel(faceProc), g = channel(fingerProc), found = faceRect != nil
        DispatchQueue.main.async {
            self.face = f; self.finger = g; self.faceFound = found
        }
    }
}

// MARK: - Bildauswertung

extension CameraManager: AVCaptureVideoDataOutputSampleBufferDelegate {

    func captureOutput(_ output: AVCaptureOutput, didOutput sampleBuffer: CMSampleBuffer, from connection: AVCaptureConnection) {
        guard let pb = CMSampleBufferGetImageBuffer(sampleBuffer) else { return }
        let t = CMSampleBufferGetPresentationTimeStamp(sampleBuffer).seconds
        let epoch = Date().timeIntervalSince1970 * 1000

        if output === frontOut {
            frontFrames += 1
            if frontFrames % 3 == 0 { detectFace(pb) }
            let (mean, skin) = faceMeans(pb)
            faceProc.quality = faceRect == nil ? 0 : skin
            faceProc.push(t: t, epochMs: epoch, mean: mean)
        } else {
            let (mean, q) = fingerMeans(pb)
            fingerProc.quality = q
            fingerProc.push(t: t, epochMs: epoch, mean: mean)
        }
        publish()
    }

    private func detectFace(_ pb: CVPixelBuffer) {
        let req = VNDetectFaceRectanglesRequest()
        let handler = VNImageRequestHandler(cvPixelBuffer: pb, orientation: .up, options: [:])
        try? handler.perform([req])
        guard let obs = (req.results)?.max(by: { $0.boundingBox.width < $1.boundingBox.width }) else {
            faceRect = nil; return
        }
        let w = Double(CVPixelBufferGetWidth(pb)), h = Double(CVPixelBufferGetHeight(pb))
        let b = obs.boundingBox
        faceRect = CGRect(x: b.minX * w, y: (1 - b.maxY) * h, width: b.width * w, height: b.height * h)
    }

    /// Stirn und beide Wangen, nur hautfarbene Pixel
    private func faceMeans(_ pb: CVPixelBuffer) -> (SIMD3<Double>?, Double) {
        guard let r = faceRect else { return (nil, 0) }
        let rois = [
            CGRect(x: r.minX + r.width * 0.30, y: r.minY + r.height * 0.04, width: r.width * 0.40, height: r.height * 0.14),
            CGRect(x: r.minX + r.width * 0.14, y: r.minY + r.height * 0.55, width: r.width * 0.22, height: r.height * 0.18),
            CGRect(x: r.minX + r.width * 0.64, y: r.minY + r.height * 0.55, width: r.width * 0.22, height: r.height * 0.18)
        ]
        return means(pb, rois: rois, skinOnly: true)
    }

    /// Bildmitte; Qualität = Rotdominanz bei ausreichender Helligkeit
    private func fingerMeans(_ pb: CVPixelBuffer) -> (SIMD3<Double>?, Double) {
        let w = Double(CVPixelBufferGetWidth(pb)), h = Double(CVPixelBufferGetHeight(pb))
        let (m, _) = means(pb, rois: [CGRect(x: w * 0.2, y: h * 0.2, width: w * 0.6, height: h * 0.6)], skinOnly: false)
        guard let m else { return (nil, 0) }
        let redDom = max(0, min(1, (m.x / (m.y + m.z + 1) - 0.8) / 1.2))
        let bright = max(0, min(1, (m.x - 40) / 60))
        return (m, min(redDom, bright))
    }

    private func means(_ pb: CVPixelBuffer, rois: [CGRect], skinOnly: Bool) -> (SIMD3<Double>?, Double) {
        CVPixelBufferLockBaseAddress(pb, .readOnly)
        defer { CVPixelBufferUnlockBaseAddress(pb, .readOnly) }
        guard let base = CVPixelBufferGetBaseAddress(pb) else { return (nil, 0) }
        let w = CVPixelBufferGetWidth(pb), h = CVPixelBufferGetHeight(pb)
        let row = CVPixelBufferGetBytesPerRow(pb)
        let p = base.assumingMemoryBound(to: UInt8.self)
        var sr = 0.0, sg = 0.0, sb = 0.0, n = 0.0, total = 0.0
        for roi in rois {
            let x0 = max(0, Int(roi.minX)), x1 = min(w, Int(roi.maxX))
            let y0 = max(0, Int(roi.minY)), y1 = min(h, Int(roi.maxY))
            guard x1 > x0, y1 > y0 else { continue }
            var y = y0
            while y < y1 {
                var x = x0
                while x < x1 {
                    let i = y * row + x * 4          // BGRA
                    let b = Double(p[i]), g = Double(p[i + 1]), r = Double(p[i + 2])
                    total += 1
                    if !skinOnly || (r > 95 && g > 40 && b > 20 && r > g && r > b && r - g > 12 && r < 252) {
                        sr += r; sg += g; sb += b; n += 1
                    }
                    x += 2
                }
                y += 2
            }
        }
        guard n > 0 else { return (nil, 0) }
        return (SIMD3(sr / n, sg / n, sb / n), total > 0 ? n / total : 0)
    }
}
