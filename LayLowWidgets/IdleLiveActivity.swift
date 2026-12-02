import ActivityKit
import AppIntents
import SwiftUI
import WidgetKit

@main
struct LayLowWidgets: WidgetBundle {
    var body: some Widget { IdleLiveActivity() }
}

struct IdleLiveActivity: Widget {
    var body: some WidgetConfiguration {
        ActivityConfiguration(for: IdleAttributes.self) { ctx in
            HStack {
                VStack(alignment: .leading, spacing: 2) {
                    Text("Idle since \(ctx.state.since.formatted(date: .omitted, time: .shortened))")
                        .font(.footnote).foregroundStyle(.secondary)
                    Text(timerInterval: ctx.state.since...Date.distantFuture, countsDown: false)
                        .font(.system(size: 36, weight: .light, design: .monospaced))
                        .monotonicDigits()
                }
                Spacer()
                Button(intent: ResetIdleIntent()) { Image(systemName: "xmark.circle.fill") }
                    .buttonStyle(.plain).foregroundStyle(.secondary)
            }
            .padding()
            .activityBackgroundTint(.black.opacity(0.4))
        } dynamicIsland: { ctx in
            DynamicIsland {
                DynamicIslandExpandedRegion(.leading) {
                    Text("Idle since \(ctx.state.since.formatted(date: .omitted, time: .shortened))").font(.caption)
                }
                DynamicIslandExpandedRegion(.trailing) {
                    Text(timerInterval: ctx.state.since...Date.distantFuture, countsDown: false)
                        .monospacedDigit().frame(width: 80)
                }
            } compactLeading: {
                Image(systemName: "iphone.slash")
            } compactTrailing: {
                Text(timerInterval: ctx.state.since...Date.distantFuture, countsDown: false)
                    .monospacedDigit().frame(width: 50)
            } minimal: {
                Image(systemName: "iphone.slash")
            }
        }
    }
}

private extension View {
    func monotonicDigits() -> some View { self.monospacedDigit() }
}
