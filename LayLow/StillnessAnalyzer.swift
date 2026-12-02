import Foundation

struct Stretch: Identifiable, Codable {
    var id: Date { start }
    let start: Date
    let end: Date
    let faceDown: Bool
    var seconds: Int { Int(end.timeIntervalSince(start)) }
}

/// Streams samples into fixed time bins (constant memory) and turns runs of still bins into stretches.
struct StillnessBinner {
    let bin: Double = 10          // seconds per bin
    let stillDev: Double = 0.03   // g; below this a bin counts as untouched
    let minSamples = 100          // ignore partial bins (50 Hz => 500 per bin)
    let allowedGapBins = 1        // tolerate one noisy bin (e.g. a vibration)
    let minStretch: Double = 180  // seconds

    private var cur: Int?
    private var n = 0.0, sx = 0.0, sy = 0.0, sz = 0.0, qx = 0.0, qy = 0.0, qz = 0.0
    private(set) var bins: [(idx: Int, still: Bool, z: Double)] = []

    mutating func add(_ t: Date, _ x: Double, _ y: Double, _ z: Double) {
        let i = Int(t.timeIntervalSince1970 / bin)
        if cur != i { flush(); cur = i }
        n += 1; sx += x; sy += y; sz += z; qx += x*x; qy += y*y; qz += z*z
    }

    private mutating func flush() {
        defer { n = 0; sx = 0; sy = 0; sz = 0; qx = 0; qy = 0; qz = 0 }
        guard let i = cur, n >= Double(minSamples) else { return }
        let vx = qx/n - (sx/n)*(sx/n), vy = qy/n - (sy/n)*(sy/n), vz = qz/n - (sz/n)*(sz/n)
        let dev = max(0, vx + vy + vz).squareRoot()
        bins.append((i, dev < stillDev, sz / n))
    }

    /// extendTo: recorder data lags by minutes; if the data ends while still untouched, assume it stayed still until this time.
    mutating func stretches(extendTo: Date? = nil) -> [Stretch] {
        flush(); cur = nil
        var out: [Stretch] = []
        var startIdx: Int?, lastStill = 0, gap = 0, zs = 0.0, zn = 0.0
        var extend: Date?
        func close(_ out: inout [Stretch]) {
            if let s = startIdx {
                let st = Date(timeIntervalSince1970: Double(s) * bin)
                var en = Date(timeIntervalSince1970: Double(lastStill + 1) * bin)
                if let e = extend, e > en { en = e }
                if en.timeIntervalSince(st) >= minStretch {
                    out.append(Stretch(start: st, end: en, faceDown: zn > 0 && zs / zn > 0.8))
                }
            }
            startIdx = nil; gap = 0; zs = 0; zn = 0
        }
        for b in bins {
            if let _ = startIdx, b.idx - lastStill > allowedGapBins + 1 { close(&out) }   // data hole
            if b.still {
                if startIdx == nil { startIdx = b.idx }
                lastStill = b.idx; gap = 0; zs += b.z; zn += 1
            } else if startIdx != nil {
                gap += 1
                if gap > allowedGapBins { close(&out) }
            }
        }
        if startIdx != nil, gap == 0 { extend = extendTo }
        close(&out)
        return out
    }
}
