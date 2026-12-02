import ActivityKit
import Foundation

/// Starts/ends the Lock Screen Live Activity. The timer is drawn by iOS, so the app does no work while locked.
enum IdleActivityController {
    /// Returns a short status for display/debugging.
    @discardableResult
    static func start(since: Date) -> String {
        let info = ActivityAuthorizationInfo()
        guard info.areActivitiesEnabled else {
            return "Live Activities are OFF. Enable in Settings → LayLow → Live Activities."
        }
        endAll()
        let content = ActivityContent(state: IdleAttributes.ContentState(since: since), staleDate: nil)
        do {
            let a = try Activity.request(attributes: IdleAttributes(), content: content, pushType: nil)
            return "Started (\(a.id.prefix(4))) at \(Date().formatted(date: .omitted, time: .standard))"
        } catch {
            return "Failed: \(error.localizedDescription)"
        }
    }

    static func endAll() {
        let all = Activity<IdleAttributes>.activities
        Task { for a in all { await a.end(nil, dismissalPolicy: .immediate) } }
    }
}
