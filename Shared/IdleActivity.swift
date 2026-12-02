import ActivityKit
import AppIntents
import Foundation

struct IdleAttributes: ActivityAttributes {
    struct ContentState: Codable, Hashable {
        var since: Date      // when the phone was last touched
    }
}

/// Button on the Lock Screen card: dismisses the card without opening the app.
struct ResetIdleIntent: LiveActivityIntent {
    static var title: LocalizedStringResource = "Reset idle clock"
    func perform() async throws -> some IntentResult {
        for a in Activity<IdleAttributes>.activities {
            await a.end(nil, dismissalPolicy: .immediate)
        }
        return .result()
    }
}
