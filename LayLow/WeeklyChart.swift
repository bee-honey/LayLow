import Charts
import SwiftUI

/// Idle time for each day of the calendar week containing `selected`. Tap a bar to pick that day.
struct WeeklyChart: View {
    @Binding var selected: Date
    let now: Date
    let seconds: (Date) -> Int

    private struct Day: Identifiable {
        let id: Date
        let seconds: Int
    }

    private var days: [Day] {
        let cal = Calendar.current
        let start = cal.dateInterval(of: .weekOfYear, for: selected)!.start
        return (0..<7).map {
            let d = cal.date(byAdding: .day, value: $0, to: start)!
            return Day(id: d, seconds: seconds(d))
        }
    }

    var body: some View {
        let week = days
        let total = week.reduce(0) { $0 + $1.seconds }
        let recorded = week.filter { $0.seconds > 0 }.count
        let inHours = week.contains { $0.seconds >= 2 * 3600 }
        let unit = inHours ? 3600.0 : 60.0

        let end = Calendar.current.date(byAdding: .day, value: 1, to: week[6].id)!

        VStack(alignment: .leading, spacing: 8) {
            Text(title(week)).font(.footnote).foregroundStyle(.secondary)
            Text(duration(total)).font(.title3.bold())
            if recorded > 0 {
                Text("\(duration(total / recorded)) average per recorded day")
                    .font(.caption).foregroundStyle(.secondary)
            }
            Chart(week) { d in
                BarMark(x: .value("Day", d.id, unit: .day),
                        y: .value(inHours ? "Hours" : "Minutes", Double(d.seconds) / unit))
                    .foregroundStyle(Calendar.current.isDate(d.id, inSameDayAs: selected) ? Color.green : Color.green.opacity(0.4))
                    .cornerRadius(4)
                    .accessibilityLabel(d.id.formatted(date: .complete, time: .omitted))
                    .accessibilityValue(duration(d.seconds))
            }
            .chartXScale(domain: week[0].id...end)
            .chartXAxis {
                AxisMarks(values: week.map(\.id) + [end]) { _ in
                    AxisValueLabel(format: .dateTime.weekday(.narrow), centered: true)
                }
            }
            .chartYAxis {
                AxisMarks { v in
                    AxisGridLine()
                    AxisValueLabel {
                        if let n = v.as(Double.self) { Text("\(n.formatted())\(inHours ? "h" : "m")") }
                    }
                }
            }
            .chartYScale(domain: .automatic(includesZero: true))
            .chartOverlay { proxy in
                GeometryReader { geo in
                    Color.clear.contentShape(Rectangle())
                        .onTapGesture { point in
                            guard let frame = proxy.plotFrame,
                                  let date: Date = proxy.value(atX: point.x - geo[frame].origin.x),
                                  date <= now else { return }
                            selected = date
                        }
                }
            }
            .frame(height: 160)
        }
        .padding()
        .background(.quaternary, in: RoundedRectangle(cornerRadius: 12))
    }

    private func title(_ week: [Day]) -> String {
        if Calendar.current.isDate(now, equalTo: selected, toGranularity: .weekOfYear) { return "This week" }
        let f = Date.FormatStyle.dateTime.month(.abbreviated).day()
        return "\(week[0].id.formatted(f)) – \(week[6].id.formatted(f))"
    }

    private func duration(_ s: Int) -> String {
        s >= 3600 ? "\(s/3600)h \(s%3600/60)m" : s >= 60 ? "\(s/60)m" : "\(s)s"
    }
}
