import SwiftUI

struct ContentView: View {
    @StateObject private var store = StillnessStore()
    @Environment(\.scenePhase) private var phase
    @State private var now = Date()
    private let tick = Timer.publish(every: 1, on: .main, in: .common).autoconnect()

    var body: some View {
        ScrollView {
            VStack(spacing: 18) {
                Text("LayLow").font(.largeTitle.bold())
                if !store.available {
                    Text("Needs a real iPhone (motion recorder unavailable).").foregroundStyle(.red)
                } else if store.busy && store.stretches.isEmpty {
                    ProgressView("Reading motion history…").padding(.top, 40)
                } else {
                    summary
                    if let l = store.lastStretch { lastCard(l) }
                    stretchList
                    footer
                }
            }
            .padding()
        }
        .refreshable { store.refresh() }
        .onReceive(tick) { now = $0 }
        .onAppear { store.refresh() }
        .onChange(of: phase) { _, p in if p == .active { store.refresh() } }
    }

    private var summary: some View {
        VStack(spacing: 4) {
            Text("\(store.totalPoints)").font(.system(size: 64, weight: .bold, design: .rounded))
            Text("points · last 12 hours").foregroundStyle(.secondary)
            Text("\(dur(store.totalSeconds)) untouched").font(.headline).padding(.top, 2)
        }
        .frame(maxWidth: .infinity).padding()
        .background(.green.opacity(0.15), in: RoundedRectangle(cornerRadius: 14))
    }

    private func lastCard(_ l: Stretch) -> some View {
        let ago = Int(now.timeIntervalSince(l.end))
        return VStack(alignment: .leading, spacing: 4) {
            Text("Last time you put it down").font(.footnote).foregroundStyle(.secondary)
            Text("\(dur(l.seconds)) still, ended \(dur(ago)) ago").font(.headline)
        }
        .frame(maxWidth: .infinity, alignment: .leading).padding()
        .background(.quaternary, in: RoundedRectangle(cornerRadius: 12))
    }

    private var stretchList: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text("Untouched stretches").font(.headline).padding(.bottom, 8)
            if store.stretches.isEmpty {
                Text("None yet. Leave the phone alone for 3+ minutes and come back. The app records motion in the background from now on.")
                    .font(.footnote).foregroundStyle(.secondary)
            }
            ForEach(store.stretches) { s in
                HStack {
                    VStack(alignment: .leading) {
                        Text("\(time(s.start)) – \(time(s.end))")
                        Text(dur(s.seconds) + (s.faceDown ? " · face down" : ""))
                            .font(.footnote).foregroundStyle(.secondary)
                    }
                    Spacer()
                    Text("+\(s.points)").font(.title3.bold())
                }
                .padding(.vertical, 8)
                Divider()
            }
        }
    }

    private var footer: some View {
        Text("\(store.sampleCount) samples" + (store.oldestSample.map { " since \(time($0))" } ?? "") + " · pull to refresh")
            .font(.caption).foregroundStyle(.secondary)
    }

    private func time(_ d: Date) -> String { d.formatted(date: .omitted, time: .shortened) }
    private func dur(_ s: Int) -> String {
        s >= 3600 ? "\(s/3600)h \(s%3600/60)m" : s >= 60 ? "\(s/60)m \(s%60)s" : "\(s)s"
    }
}
