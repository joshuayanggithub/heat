import UIKit
import UserNotifications

/// The signal at the end of a rest or a hold. In the app: a vibration (and a tap on the watch if Heat is open there).
/// With the phone locked or in another app: a local notification. iOS shows notifications only when Heat is not in front.
@MainActor
enum Signal {
    private static var turn: [String: Int] = [:]
    private static let center = UNUserNotificationCenter.current()

    /// UI tests do not get the permission sheet, except the test of the signal itself.
    private static var off: Bool {
        #if DEBUG
        let a = ProcessInfo.processInfo.arguments
        return (a.contains("-strength-test") || a.contains("-mobility-test")) && !a.contains("-notify")
        #else
        return false
        #endif
    }

    /// Asks at the first use, never at launch.
    static func ask() async { if !off { _ = try? await center.requestAuthorization(options: [.alert, .sound]) } }

    /// Replaces all planned notifications of this group.
    static func plan(_ group: String, _ items: [(seconds: Double, title: String, body: String)]) {
        cancel(group)
        guard !off else { return }
        let mine = turn[group]
        let start = Date()
        Task {
            await ask()
            for (n, i) in items.enumerated() {
                let left = i.seconds - Date().timeIntervalSince(start)
                guard turn[group] == mine else { return }        // cancelled during the permission sheet
                guard left > 0.5 else { continue }
                let c = UNMutableNotificationContent()
                c.title = i.title; c.body = i.body; c.sound = .default
                try? await center.add(UNNotificationRequest(identifier: "\(group)-\(n)", content: c,
                    trigger: UNTimeIntervalNotificationTrigger(timeInterval: left, repeats: false)))
            }
            if turn[group] != mine { remove(group) }
        }
    }

    static func cancel(_ group: String) { turn[group, default: 0] += 1; remove(group) }

    private static func remove(_ group: String) {
        let ids = (0..<60).map { "\(group)-\($0)" }
        center.removePendingNotificationRequests(withIdentifiers: ids)
        center.removeDeliveredNotifications(withIdentifiers: ids)
    }

    static func now() {
        UINotificationFeedbackGenerator().notificationOccurred(.success)
        PhoneLink.shared.tapWatch()
    }
}
