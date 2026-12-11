import SwiftUI
import AVFoundation

private let okColor = Color(red: 0.50, green: 0.82, blue: 0.73)
private let warnColor = Color(red: 1.00, green: 0.81, blue: 0.43)
private let badColor = Color(red: 1.00, green: 0.54, blue: 0.54)
private let faceColor = Color(red: 0.56, green: 0.72, blue: 1.00)
private let fingerColor = Color(red: 1.00, green: 0.62, blue: 0.69)
private let bg = Color(red: 0.06, green: 0.09, blue: 0.19)
private let card = Color(red: 0.09, green: 0.13, blue: 0.25)

struct ContentView: View {
    @StateObject private var cam = CameraManager()
    @State private var smallPreview = false

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 12) {
                header
                preview
                Text("Ihr Bild bleibt auf diesem iPhone. Es wird weder gespeichert noch übertragen. Ausgewertet werden nur Farbmittelwerte.")
                    .font(.caption).foregroundStyle(.secondary)
                ChannelCard(title: "Gesicht · Frontkamera", color: faceColor, ch: cam.face,
                            contactText: faceText)
                ChannelCard(title: "Finger · Rückkamera", color: fingerColor, ch: cam.finger,
                            contactText: fingerText)
                controls
                Text(cam.message).font(.footnote).foregroundStyle(.secondary)
                Text("Technische Erprobung. Kein Medizinprodukt, keine Diagnose.")
                    .font(.caption2).foregroundStyle(.secondary)
            }
            .padding()
        }
        .background(bg.ignoresSafeArea())
    }

    private var header: some View {
        VStack(alignment: .leading, spacing: 2) {
            Text("Lazarus Technologies · Sensortest").font(.headline)
            Text("Gesicht und Finger gleichzeitig").font(.subheadline).foregroundStyle(.secondary)
        }
    }

    private var preview: some View {
        ZStack(alignment: .bottom) {
            CameraPreview(layer: cam.previewLayer)
            GuideOverlay(found: cam.faceFound, quality: cam.face.quality)
            Text(hint)
                .font(.callout).padding(.horizontal, 10).padding(.vertical, 6)
                .background(.black.opacity(0.45), in: Capsule())
                .padding(.bottom, 10)
                .opacity(cam.running && !hint.isEmpty ? 1 : 0)
        }
        .aspectRatio(3/4, contentMode: .fit)
        .frame(maxWidth: smallPreview ? 150 : .infinity)
        .frame(maxWidth: .infinity, alignment: .trailing)
        .clipShape(RoundedRectangle(cornerRadius: 14))
        .background(RoundedRectangle(cornerRadius: 14).fill(.black))
        .onTapGesture { withAnimation { smallPreview.toggle() } }
    }

    private var controls: some View {
        HStack {
            Button(cam.running ? "Stoppen" : "Messung starten") {
                cam.running ? cam.stop() : cam.start()
            }
            .buttonStyle(.borderedProminent)
            if let url = cam.csvURL {
                ShareLink(item: url) { Label("Kurven als CSV", systemImage: "square.and.arrow.up") }
                    .buttonStyle(.bordered)
            }
        }
    }

    private var faceText: String {
        !cam.faceFound ? "nicht erkannt" : cam.face.quality > 0.6 ? "im Rahmen" : "ausrichten"
    }
    private var fingerText: String {
        cam.finger.quality > 0.6 ? "Kontakt" : cam.finger.quality > 0.3 ? "ganz auflegen" : "kein Kontakt"
    }
    private var hint: String {
        if !cam.faceFound { return "Gesicht ins Oval, Augen auf die Linie." }
        if cam.finger.quality < 0.3 { return "Zeigefinger ganz auf die Rückkamera legen." }
        if cam.face.calm < 0.4 || cam.finger.calm < 0.4 { return "Bitte ruhig halten." }
        if cam.face.bpm == nil || cam.finger.bpm == nil { return "Gut so. Puls wird gesammelt …" }
        return ""
    }
}

// MARK: - Vorschau der Frontkamera

struct CameraPreview: UIViewRepresentable {
    let layer: AVCaptureVideoPreviewLayer
    func makeUIView(context: Context) -> PreviewView {
        let v = PreviewView(); v.previewLayer = layer; v.layer.addSublayer(layer); return v
    }
    func updateUIView(_ uiView: PreviewView, context: Context) {}

    final class PreviewView: UIView {
        var previewLayer: AVCaptureVideoPreviewLayer?
        override func layoutSubviews() { super.layoutSubviews(); previewLayer?.frame = bounds }
    }
}

/// Oval und Augenlinie über dem echten Bild
struct GuideOverlay: View {
    let found: Bool
    let quality: Double
    var body: some View {
        GeometryReader { g in
            let w = g.size.width, h = g.size.height
            let rx = w * 0.30, ry = h * 0.29, cx = w / 2, cy = h * 0.46
            let col = !found ? badColor : quality > 0.6 ? okColor : warnColor
            ZStack {
                Ellipse().stroke(col, lineWidth: 3)
                    .frame(width: rx * 2, height: ry * 2).position(x: cx, y: cy)
                Path { p in
                    p.move(to: CGPoint(x: cx - rx * 0.85, y: cy - ry * 0.12))
                    p.addLine(to: CGPoint(x: cx + rx * 0.85, y: cy - ry * 0.12))
                }
                .stroke(.white.opacity(0.7), style: StrokeStyle(lineWidth: 2, dash: [8, 6]))
            }
        }
        .allowsHitTesting(false)
    }
}

// MARK: - Kanal-Karte

struct ChannelCard: View {
    let title: String
    let color: Color
    let ch: CameraManager.Channel
    let contactText: String

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(alignment: .firstTextBaseline) {
                Text(title).font(.subheadline.weight(.semibold))
                Spacer()
                Text(ch.bpm != nil && ch.signal > 0.33 && ch.quality > 0.3 ? "\(Int(ch.bpm!.rounded()))" : "--")
                    .font(.system(size: 34, weight: .semibold, design: .rounded)).monospacedDigit()
                Text("/min").foregroundStyle(.secondary)
            }
            StatusRow(label: "Kontakt", value: ch.quality, text: contactText)
            StatusRow(label: "Ruhe", value: ch.calm,
                      text: ch.calm > 0.66 ? "ruhig" : ch.calm > 0.33 ? "etwas ruhiger" : "Bewegung")
            StatusRow(label: "Signal", value: ch.signal,
                      text: ch.bpm == nil ? "sammeln …" : ch.signal > 0.66 ? "klar" : ch.signal > 0.33 ? "schwach" : "unklar")
            Curve(values: ch.curve, color: color).frame(height: 90)
            HStack(spacing: 14) {
                Text("Schläge \(ch.beats)")
                Text("RMSSD " + (ch.rmssd.map { "\(Int($0)) ms" } ?? "–"))
            }
            .font(.caption).foregroundStyle(.secondary)
        }
        .padding(12)
        .background(card, in: RoundedRectangle(cornerRadius: 14))
    }
}

struct StatusRow: View {
    let label: String
    let value: Double
    let text: String
    var body: some View {
        let col = value > 0.66 ? okColor : value > 0.33 ? warnColor : badColor
        HStack(spacing: 8) {
            Text(label).font(.caption).frame(width: 58, alignment: .leading)
            Circle().fill(col).frame(width: 10, height: 10)
            GeometryReader { g in
                ZStack(alignment: .leading) {
                    Capsule().fill(Color.white.opacity(0.12))
                    Capsule().fill(col).frame(width: g.size.width * max(0, min(1, value)))
                }
            }
            .frame(height: 6)
            Text(text).font(.caption).frame(width: 96, alignment: .leading)
        }
    }
}

struct Curve: View {
    let values: [Double]
    let color: Color
    var body: some View {
        Canvas { ctx, size in
            guard values.count > 2 else { return }
            let mx = max(values.map { abs($0) }.max() ?? 1, 1e-9)
            var p = Path()
            for (i, v) in values.enumerated() {
                let x = size.width * Double(i) / Double(max(values.count - 1, 1))
                let y = size.height / 2 - v / mx * size.height * 0.42
                i == 0 ? p.move(to: CGPoint(x: x, y: y)) : p.addLine(to: CGPoint(x: x, y: y))
            }
            ctx.stroke(p, with: .color(color), lineWidth: 2)
        }
        .background(Color.black.opacity(0.35), in: RoundedRectangle(cornerRadius: 8))
    }
}
