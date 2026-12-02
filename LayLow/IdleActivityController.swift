import ActivityKit
import Foundation

/// Starts/ends the Lock Screen Live Activity. The timer is drawn by iOS, so the app does no work while locked.
enum IdleActivityController {
    static func start(since: Date) {
        guard ActivityAuthorizationInfo().areActivitiesEnabled else { return }
        endAll()
        let content = ActivityContent(state: IdleAttributes.ContentState(since: since), staleDate: nil)
        _ = try? Activity.request(attributes: IdleAttributes(), content: content, pushType: nil)
    }

    static func endAll() {
        for a in Activity<IdleAttributes>.activities {
            Task { await a.end(nil, dismissalPolicy: .immediate) }
        }
    }
}
