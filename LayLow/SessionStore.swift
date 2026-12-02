import Foundation
import CoreMotion

@MainActor
final class StillnessStore: ObservableObject {
    @Published var stretches: [Stretch] = []
    @Published var busy = false
    @Published var lastRefresh: Date?
    @Published var sampleCount = 0
    @Published var oldestSample: Date?

    private let recorder = CMSensorRecorder.isAccelerometerRecordingAvailable() ? CMSensorRecorder() : nil
    static let window: TimeInterval = 12 * 3600      // CMSensorRecorder keeps ~12 h

    var available: Bool { recorder != nil }
    var totalPoints: Int { stretches.reduce(0) { $0 + $1.points } }
    var totalSeconds: Int { stretches.reduce(0) { $0 + $1.seconds } }
    var longest: Stretch? { stretches.max { $0.seconds < $1.seconds } }
    var lastStretch: Stretch? { stretches.max { $0.end < $1.end } }

    /// Re-arm recording (cheap, done by the system) and analyze history.
    func refresh() {
        guard let recorder, !busy else { return }
        recorder.recordAccelerometer(forDuration: Self.window)
        busy = true
        let to = Date(), from = to.addingTimeInterval(-Self.window)
        Task.detached {
            var binner = StillnessBinner()
            var count = 0
            var oldest: Date?
            if let list = recorder.accelerometerData(from: from, to: to) {
                var it = NSFastEnumerationIterator(list)
                while let obj = it.next() {
                    guard let d = obj as? CMRecordedAccelerometerData else { continue }
                    if oldest == nil { oldest = d.startDate }
                    binner.add(d.startDate, d.acceleration.x, d.acceleration.y, d.acceleration.z)
                    count += 1
                }
            }
            let result = binner.stretches().sorted { $0.start > $1.start }
            await MainActor.run {
                self.stretches = result; self.sampleCount = count; self.oldestSample = oldest
                self.lastRefresh = Date(); self.busy = false
            }
        }
    }
}
