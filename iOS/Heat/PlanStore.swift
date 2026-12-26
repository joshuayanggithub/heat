import Foundation
import HeatCore

/// Keeps the user's plans and the place in the active plan in one file.
@MainActor
final class PlanStore: ObservableObject {
    @Published private(set) var log: PlanLog
    @Published var saveError: String?
    private let url: URL

    init() {
        let dir = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        var name = "plans.json"
        #if DEBUG
        let args = ProcessInfo.processInfo.arguments
        if args.contains("-plan-test") {
            name = "plans-test.json"
            if args.contains("-plan-reset") { try? FileManager.default.removeItem(at: dir.appendingPathComponent(name)) }
        }
        #endif
        url = dir.appendingPathComponent(name)
        log = PlanLog.read(url)
    }

    func change(_ body: (inout PlanLog) -> Void) {
        let before = log
        body(&log)
        guard log != before else { return }
        do { try log.write(url); saveError = nil } catch { saveError = "Could not save the plans: \(error.localizedDescription)" }
        PhoneLink.shared.send()
    }

    /// Goes to the next day when the session of the open day is saved.
    func check(_ strength: StrengthLog, _ mobility: MobilityLog) {
        guard log.open != nil else { return }
        change { $0.check(strength: strength, mobility: mobility) }
    }
}
