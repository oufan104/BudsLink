import Foundation
import ActivityKit

@MainActor
enum LiveActivityManager {
    static var isActive: Bool {
        !Activity<BudsActivityAttributes>.activities.isEmpty
    }

    static func startOrUpdate(with state: BudsState) {
        guard ActivityAuthorizationInfo().areActivitiesEnabled else { return }
        let contentState = BudsActivityAttributes.ContentState(from: state)
        if let existing = Activity<BudsActivityAttributes>.activities.first {
            Task {
                await existing.update(ActivityContent(state: contentState, staleDate: nil))
            }
        } else {
            let attributes = BudsActivityAttributes(deviceName: state.deviceName)
            _ = try? Activity<BudsActivityAttributes>.request(
                attributes: attributes,
                content: ActivityContent(state: contentState, staleDate: nil),
                pushType: nil
            )
        }
    }

    static func stopAll() {
        for activity in Activity<BudsActivityAttributes>.activities {
            Task {
                await activity.end(nil, dismissalPolicy: .immediate)
            }
        }
    }
}
