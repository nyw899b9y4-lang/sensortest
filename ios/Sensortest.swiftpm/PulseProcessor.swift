import Foundation

/// Biquad-Filter (RBJ-Kochbuch), für eine Abtastrate von 30 Hz ausgelegt.
struct Biquad {
    private var b0 = 0.0, b1 = 0.0, b2 = 0.0, a1 = 0.0, a2 = 0.0
    private var x1 = 0.0, x2 = 0.0, y1 = 0.0, y2 = 0.0

    init(highpass: Bool, f0: Double, q: Double = 0.707, fs: Double = 30) {
        let w = 2 * Double.pi * f0 / fs
        let c = cos(w), s = sin(w), al = s / (2 * q)
        let a0 = 1 + al
        if highpass {
            b0 = (1 + c) / 2; b1 = -(1 + c); b2 = (1 + c) / 2
        } else {
            b0 = (1 - c) / 2; b1 = 1 - c; b2 = (1 - c) / 2
        }
        b0 /= a0; b1 /= a0; b2 /= a0
        a1 = (-2 * c) / a0; a2 = (1 - al) / a0
    }

    mutating func run(_ x: Double) -> Double {
        let y = b0 * x + b1 * x1 + b2 * x2 - a1 * y1 - a2 * y2
        x2 = x1; x1 = x; y2 = y1; y1 = y
        return y
    }
}

/// Aus Farbmittelwerten eine Pulskurve machen.
/// Gesicht: POS-Verfahren (Wang et al., IEEE TBME 2017). Finger: invertierter Rotkanal.
final class PulseProcessor {
    struct Point { let t: Double; let y: Double }

    let usePOS: Bool
    private let L = 48                       // 1,6 s POS-Fenster bei 30 fps
    private var rgb: [SIMD3<Double>] = []
    private var times: [Double] = []
    private var h: [Double] = []
    private var chain: [Biquad] = []
    private var prevMean: SIMD3<Double>?

    private(set) var filt: [Point] = []
    private(set) var peaks: [Double] = []
    private(set) var bpm: Double?
    private(set) var snr: Double = -99
    private(set) var motion: Double = 0
    private(set) var csv: [String] = []
    var quality: Double = 0

    init(usePOS: Bool) {
        self.usePOS = usePOS
        reset()
    }

    func reset() {
        rgb = []; times = []; h = []; filt = []; peaks = []; csv = []
        bpm = nil; snr = -99; motion = 0; prevMean = nil
        chain = [Biquad(highpass: true, f0: 0.7), Biquad(highpass: true, f0: 0.7),
                 Biquad(highpass: false, f0: 3.5), Biquad(highpass: false, f0: 3.5)]
    }

    /// t: Zeit in Sekunden (monoton), epochMs: Uhrzeit für den CSV-Abgleich
    func push(t: Double, epochMs: Double, mean m: SIMD3<Double>?) {
        guard let m else { return }
        if let p = prevMean {
            let d = abs(m.x - p.x) + abs(m.y - p.y) + abs(m.z - p.z)
            motion = motion * 0.85 + d * 0.15
        }
        prevMean = m
        rgb.append(m); times.append(t)

        var out: Double?
        var outT = t
        if usePOS {
            h.append(0)
            let n = rgb.count - 1
            if n >= L - 1 {
                var mean = SIMD3<Double>(0, 0, 0)
                for i in (n - L + 1)...n { mean += rgb[i] }
                mean /= Double(L)
                var s1 = [Double](), s2 = [Double]()
                s1.reserveCapacity(L); s2.reserveCapacity(L)
                for i in (n - L + 1)...n {
                    let r = rgb[i].x / mean.x, g = rgb[i].y / mean.y, b = rgb[i].z / mean.z
                    s1.append(g - b); s2.append(g + b - 2 * r)
                }
                let alpha = Self.std(s1) / max(Self.std(s2), 1e-9)
                var hw = [Double](repeating: 0, count: L)
                for i in 0..<L { hw[i] = s1[i] + alpha * s2[i] }
                let hm = hw.reduce(0, +) / Double(L)
                let base = h.count - L
                for i in 0..<L { h[base + i] += hw[i] - hm }
                out = h[base]
                outT = times[n - L + 1]
            }
            if rgb.count > L * 3 { rgb.removeFirst(rgb.count - L * 3); times.removeFirst(times.count - L * 3) }
            if h.count > L * 3 { h.removeFirst(h.count - L * 3) }
        } else {
            out = -m.x
            if rgb.count > 4 { rgb.removeFirst(); times.removeFirst() }
        }

        guard let o = out else { return }
        var y = o
        for i in chain.indices { y = chain[i].run(y) }
        filt.append(Point(t: outT, y: y))
        if filt.count > 30 * 20 { filt.removeFirst() }
        detectPeak()
        if filt.count % 15 == 0 { estimate() }
        let b = bpm.map { String(format: "%.1f", $0) } ?? ""
        csv.append(String(format: "%.0f,%.6f,%.6f,", epochMs, o, y) + b + String(format: ",%.2f", quality))
    }

    private func detectPeak() {
        let k = filt.count - 3
        guard k > 90 else { return }
        let a = filt[k - 1].y, b = filt[k].y, c = filt[k + 1].y
        guard b > a, b >= c else { return }
        let win = filt.suffix(120).map { $0.y }
        let sd = sqrt(win.reduce(0) { $0 + $1 * $1 } / Double(win.count))
        guard b > 0.4 * sd else { return }
        let t = filt[k].t
        if let last = peaks.last, t - last < 0.33 { return }
        peaks.append(t)
        if peaks.count > 400 { peaks.removeFirst() }
    }

    private func estimate() {
        let n = min(filt.count, 300)
        guard n >= 150 else { bpm = nil; return }
        let pts = filt.suffix(n)
        let x = pts.map { $0.y }
        let span = pts.last!.t - pts.first!.t
        let fs = span > 0 ? Double(n - 1) / span : 30
        var best = 0.0, bf = 0.0, tot = 0.0
        var spec: [(Double, Double)] = []
        var f = 0.7
        while f <= 3.5 {
            var re = 0.0, im = 0.0
            for i in 0..<n {
                let w = 2 * Double.pi * f * Double(i) / fs
                re += x[i] * cos(w); im += x[i] * sin(w)
            }
            let p = re * re + im * im
            spec.append((f, p)); tot += p
            if p > best { best = p; bf = f }
            f += 0.01
        }
        var sig = 0.0
        for (fr, p) in spec where abs(fr - bf) <= 0.1 || abs(fr - 2 * bf) <= 0.15 { sig += p }
        snr = 10 * log10(sig / max(tot - sig, 1e-12))
        bpm = bf * 60
    }

    /// RMSSD der letzten 60 s, nur als technischer Vergleichswert
    func rmssd(now: Double) -> Double? {
        let pk = peaks.filter { $0 > now - 60 }
        guard pk.count > 2 else { return nil }
        var rr: [Double] = []
        for i in 1..<pk.count {
            let d = (pk[i] - pk[i - 1]) * 1000
            if d > 300 && d < 2000 { rr.append(d) }
        }
        guard rr.count > 6 else { return nil }
        var s = 0.0
        for i in 1..<rr.count { s += pow(rr[i] - rr[i - 1], 2) }
        return sqrt(s / Double(rr.count - 1))
    }

    static func std(_ a: [Double]) -> Double {
        let m = a.reduce(0, +) / Double(a.count)
        return sqrt(a.reduce(0) { $0 + ($1 - m) * ($1 - m) } / Double(a.count))
    }
}
