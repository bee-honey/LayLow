import Foundation
import CoreMotion

/// Live foreground tracking: how long since the phone last moved.
@MainActor
final class LiveMotion: ObservableObject {
    @Published var lastMotion = Date()
    private let mm = CMMotionManager()
    private var prev: (Double, Double, Double)?
    let threshold = 0.02   // g change between 10 Hz samples that counts as touched
    let minRun: TimeInterval = 30
    /// Called when a touch ends an idle run of at least `minRun` seconds.
    var onRunEnded: ((Date, Date) -> Void)?

    func start() {
        guard mm.isAccelerometerAvailable, !mm.isAccelerometerActive else { return }
        lastMotion = Date(); prev = nil
        mm.accelerometerUpdateInterval = 0.1
        mm.startAccelerometerUpdates(to: .main) { [weak self] d, _ in
            guard let self, let a = d?.acceleration else { return }
            if let p = self.prev {
                let dev = ((a.x-p.0)*(a.x-p.0) + (a.y-p.1)*(a.y-p.1) + (a.z-p.2)*(a.z-p.2)).squareRoot()
                if dev > self.threshold {
                    let t = Date()
                    if t.timeIntervalSince(self.lastMotion) >= self.minRun { self.onRunEnded?(self.lastMotion, t) }
                    self.lastMotion = t
                }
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
    var motionDenied: Bool {
        let s = CMSensorRecorder.authorizationStatus()
        return s == .denied || s == .restricted
    }
    var lastStretch: Stretch? { stretches.max { $0.end < $1.end } }

    /// Save a finished live idle run so it counts toward the day's total.
    func addRun(start: Date, end: Date) {
        stretches.append(Stretch(start: start, end: end, faceDown: false))
        stretches.sort { $0.start < $1.start }
        save()
    }

    private func save() {
        if let d = try? JSONEncoder().encode(stretches) { UserDefaults.standard.set(d, forKey: key) }
    }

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

    /// Synchronous because NSFastEnumerationIterator can't be used from an async context.
    private nonisolated static func bin(_ recorder: CMSensorRecorder, from: Date, to: Date) -> StillnessBinner {
        var binner = StillnessBinner()
        if let list = recorder.accelerometerData(from: from, to: to) {
            var it = NSFastEnumerationIterator(list)
            while let obj = it.next() {
                guard let d = obj as? CMRecordedAccelerometerData else { continue }
                binner.add(d.startDate, d.acceleration.x, d.acceleration.y, d.acceleration.z)
            }
        }
        return binner
    }

    /// Re-arm recording (the system does the work) and analyze the last 12 h.
    func refresh() {
        guard let recorder, !busy else { return }
        recorder.recordAccelerometer(forDuration: Self.window)
        busy = true
        let to = Date(), from = to.addingTimeInterval(-Self.window)
        Task.detached {
            var binner = Self.bin(recorder, from: from, to: to)
            let fresh = binner.stretches(extendTo: to)
            await MainActor.run {
                // keep older days; inside the window prefer history, but keep live runs history hasn't caught up on
                let keep = self.stretches.filter { old in
                    old.end <= from || !fresh.contains { $0.start < old.end && old.start < $0.end }
                }
                let cutoff = Date().addingTimeInterval(-30 * 86400)
                self.stretches = (keep + fresh).filter { $0.end > cutoff }.sorted { $0.start < $1.start }
                self.save()
                self.busy = false
            }
        }
    }
}
