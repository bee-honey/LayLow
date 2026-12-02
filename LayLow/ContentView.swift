import SwiftUI
import UIKit

struct ContentView: View {
    @StateObject private var store = StillnessStore()
    @StateObject private var live = LiveMotion()
    @Environment(\.scenePhase) private var phase
    @AppStorage("keepAwake") private var keepAwake = true
    @State private var now = Date()
    @State private var day = Date()
    @AppStorage("activityStatus") private var activityStatus = "not started yet"
    private let tick = Timer.publish(every: 1, on: .main, in: .common).autoconnect()

    var body: some View {
        TabView {
            nowTab.tabItem { Label("Now", systemImage: "timer") }
            activityTab.tabItem { Label("Activity", systemImage: "calendar") }
        }
        .onReceive(tick) { now = $0 }
        .onAppear { live.onRunEnded = { store.addRun(start: $0, end: $1) }; activate() }
        .onChange(of: phase) { old, new in
            if new == .active { activate() }
            else if old == .active { deactivate() }      // only when leaving the foreground, not on unlock
            else if old == .background { IdleActivityController.endAll() }   // unlocking: background -> inactive
        }
        .onChange(of: keepAwake) { _, _ in UIApplication.shared.isIdleTimerDisabled = keepAwake && phase == .active }
    }

    private func activate() {
        IdleActivityController.endAll()
        live.start(); store.refresh()
        UIApplication.shared.isIdleTimerDisabled = keepAwake
    }
    private func deactivate() {
        // Hand the clock to the Lock Screen: iOS keeps it ticking while we're suspended.
        if now.timeIntervalSince(live.lastMotion) >= 10 { activityStatus = IdleActivityController.start(since: live.lastMotion) }
        live.stop(); UIApplication.shared.isIdleTimerDisabled = false
    }

    private var liveInterval: DateInterval? {
        now > live.lastMotion ? DateInterval(start: live.lastMotion, end: now) : nil
    }

    // MARK: Now
    private var nowTab: some View {
        let session = max(0, Int(now.timeIntervalSince(live.lastMotion)))
        let today = store.idleSeconds(on: now, live: liveInterval)
        return ScrollView {
            VStack(spacing: 20) {
                Text("LayLow").font(.largeTitle.bold())
                if !store.available { Text("Needs a real iPhone.").foregroundStyle(.red) }
                VStack(spacing: 4) {
                    Text(clock(session)).font(.system(size: 64, weight: .light, design: .monospaced))
                    Text("idle this session").foregroundStyle(.secondary)
                    Text("resets when you move or touch the phone").font(.caption).foregroundStyle(.tertiary)
                }
                .frame(maxWidth: .infinity).padding()
                .background(.green.opacity(0.15), in: RoundedRectangle(cornerRadius: 14))

                card("Idle today", dur(today))
                if let l = store.lastStretch {
                    card("Previous stretch", "\(dur(l.seconds)) · \(time(l.start)) – \(time(l.end))")
                }
                if store.motionDenied {
                    Text("Motion access is off, so idle time can't be recovered while LayLow is closed.")
                        .font(.footnote).foregroundStyle(.orange)
                    Button("Open Settings to allow Motion & Fitness") { openSettings() }.font(.caption)
                }
                if activityStatus.contains("OFF") {
                    Button("Open Settings to turn Live Activities on") { openSettings() }.font(.caption)
                }
                #if DEBUG
                Button("Show on Lock Screen now") { activityStatus = IdleActivityController.start(since: live.lastMotion) }
                    .buttonStyle(.bordered)
                Text("Lock Screen: \(activityStatus)").font(.caption).foregroundStyle(.secondary)
                #endif
                Toggle("Keep screen on", isOn: $keepAwake)
                Text("With the screen on the clock keeps counting live. If the screen locks, idle time is recovered from motion history the next time you open the app (it can lag a few minutes).")
                    .font(.caption).foregroundStyle(.secondary)
            }.padding()
        }
    }

    // MARK: Activity
    private var activityTab: some View {
        let isToday = Calendar.current.isDateInToday(day)
        let list = store.stretches(on: day)
        let total = store.idleSeconds(on: day, live: isToday ? liveInterval : nil)
        return ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                HStack {
                    Button { day = Calendar.current.date(byAdding: .day, value: -1, to: day)! } label: { Image(systemName: "chevron.left") }
                    Spacer()
                    Text(isToday ? "Today" : day.formatted(date: .abbreviated, time: .omitted)).font(.headline)
                    Spacer()
                    Button { day = Calendar.current.date(byAdding: .day, value: 1, to: day)! } label: { Image(systemName: "chevron.right") }
                        .disabled(isToday)
                }
                WeeklyChart(selected: $day, now: now) {
                    store.idleSeconds(on: $0, live: liveInterval)
                }
                card("Total idle", dur(total))
                Text("Idle stretches (30 s or longer)").font(.headline)
                if isToday, now.timeIntervalSince(live.lastMotion) >= 30 {
                    row("\(time(live.lastMotion)) – now", dur(Int(now.timeIntervalSince(live.lastMotion))), note: "in progress")
                }
                if list.isEmpty && !(isToday && now.timeIntervalSince(live.lastMotion) >= 30) {
                    Text("Nothing recorded for this day.").font(.footnote).foregroundStyle(.secondary)
                }
                ForEach(list) { s in
                    row("\(time(s.start)) – \(time(s.end))", dur(s.seconds), note: s.faceDown ? "face down" : nil)
                }
            }.padding()
        }
        .refreshable { store.refresh() }
    }

    // MARK: Helpers
    private func openSettings() {
        if let u = URL(string: UIApplication.openSettingsURLString) { UIApplication.shared.open(u) }
    }
    private func card(_ t: String, _ v: String) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(t).font(.footnote).foregroundStyle(.secondary)
            Text(v).font(.title3.bold())
        }.frame(maxWidth: .infinity, alignment: .leading).padding()
         .background(.quaternary, in: RoundedRectangle(cornerRadius: 12))
    }
    private func row(_ title: String, _ d: String, note: String?) -> some View {
        VStack(spacing: 0) {
            HStack {
                VStack(alignment: .leading) {
                    Text(title)
                    if let note { Text(note).font(.footnote).foregroundStyle(.secondary) }
                }
                Spacer(); Text(d).font(.headline)
            }.padding(.vertical, 8)
            Divider()
        }
    }
    private func time(_ d: Date) -> String { d.formatted(date: .omitted, time: .shortened) }
    private func clock(_ s: Int) -> String {
        s >= 3600 ? String(format: "%d:%02d:%02d", s/3600, s%3600/60, s%60) : String(format: "%02d:%02d", s/60, s%60)
    }
    private func dur(_ s: Int) -> String {
        s >= 3600 ? "\(s/3600)h \(s%3600/60)m" : s >= 60 ? "\(s/60)m \(s%60)s" : "\(s)s"
    }
}
