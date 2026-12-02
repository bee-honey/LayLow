import Foundation
import CoreMotion

/// Live foreground tracking: how long since the phone last moved.
@MainActor
final class LiveMotion: ObservableObject {
    @Published var lastMotion = Date()
    private let mm = CMMotionManager()
    private var prev: (Double, Double, Double)?
    let threshold = 0.02   // g change between 10 Hz samples that counts as touched

    func start() {
        guard mm.isAccelerometerAvailable, !mm.isAccelerometerActive else { return }
        lastMotion = Date(); prev = nil
        mm.accelerometerUpdateInterval = 0.1
        mm.startAccelerometerUpdates(to: .main) { [weak self] d, _ in
            guard let self, let a = d?.acceleration else { return }
            if let p = self.prev {
                let dev = ((a.x-p.0)*(a.x-p.0) + (a.y-p.1)*(a.y-p.1) + (a.z-p.2)*(a.z-p.2)).squareRoot()
                if dev > self.threshold { self.lastMotion = Date() }
            }
            self.prev = (a.x, a.y, a.z)
        }
    }
    func stop() { mm.stopAccelerometerUpdates() }
}

@MainActor
final class StillnessStore: ObservableObject {
    @Published var stretches: [Stretch] = []
    @Published var busy = false

    private let recorder = CMSensorRecorder.isAccelerometerRecordingAvailable() ? CMSensorRecorder() : nil
    private let key = "stretches.v1"
    static let window: TimeInterval = 12 * 3600      // CMSensorRecorder keeps ~12 h

    init() {
        if let d = UserDefaults.standard.data(forKey: key),
           let s = try? JSONDecoder().decode([Stretch].self, from: d) { stretches = s }
    }

    var available: Bool { recorder != nil }
    var lastStretch: Stretch? { stretches.max { $0.end < $1.end } }

    func stretches(on day: Date) -> [Stretch] {
        let r = Self.dayRange(day)
        return stretches.filter { $0.end > r.start && $0.start < r.end }.sorted { $0.start > $1.start }
    }

    /// Idle seconds on a day: union of stored stretches and the live run, so nothing is counted twice.
    func idleSeconds(on day: Date, live: DateInterval?) -> Int {
        let r = Self.dayRange(day)
        var iv = stretches.map { DateInterval(start: $0.start, end: $0.end) }
        if let live { iv.append(live) }
        let clipped = iv.compactMap { i -> (Date, Date)? in
            let s = max(i.start, r.start), e = min(i.end, r.end)
            return e > s ? (s, e) : nil
        }.sorted { $0.0 < $1.0 }
        var total = 0.0
        var cur: (Date, Date)?
        for c in clipped {
            if let x = cur, c.0 <= x.1 { cur = (x.0, max(x.1, c.1)) }
            else { if let x = cur { total += x.1.timeIntervalSince(x.0) }; cur = c }
        }
        if let x = cur { total += x.1.timeIntervalSince(x.0) }
        return Int(total)
    }

    static func dayRange(_ d: Date) -> DateInterval {
        let s = Calendar.current.startOfDay(for: d)
        return DateInterval(start: s, end: Calendar.current.date(byAdding: .day, value: 1, to: s)!)
    }

    /// Re-arm recording (the system does the work) and analyze the last 12 h.
    func refresh() {
        guard let recorder, !busy else { return }
        recorder.recordAccelerometer(forDuration: Self.window)
        busy = true
        let to = Date(), from = to.addingTimeInterval(-Self.window)
        Task.detached {
            var binner = StillnessBinner()
            if let list = recorder.accelerometerData(from: from, to: to) {
                var it = NSFastEnumerationIterator(list)
                while let obj = it.next() {
                    guard let d = obj as? CMRecordedAccelerometerData else { continue }
                    binner.add(d.startDate, d.acceleration.x, d.acceleration.y, d.acceleration.z)
                }
            }
            let fresh = binner.stretches(extendTo: to)
            await MainActor.run {
                // keep older stored days, replace everything inside the analyzed window
                let keep = self.stretches.filter { $0.end <= from }
                let cutoff = Date().addingTimeInterval(-30 * 86400)
                self.stretches = (keep + fresh).filter { $0.end > cutoff }.sorted { $0.start < $1.start }
                if let d = try? JSONEncoder().encode(self.stretches) { UserDefaults.standard.set(d, forKey: self.key) }
                self.busy = false
            }
        }
    }
}
