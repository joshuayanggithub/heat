import Foundation
import HealthKit
import HeatCore

/// Keeps the mobility log in one file on the phone and saves each session to Apple Health as one flexibility workout.
@MainActor
final class MobilityStore: ObservableObject {
    @Published private(set) var log: MobilityLog
    @Published var note: String?
    private let url: URL
    private let health = HKHealthStore()
    private var saving: Set<UUID> = []
    static let sessionKey = "HeatMobilitySession"

    init() {
        let dir = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        var name = "mobility.json"
        #if DEBUG
        let args = ProcessInfo.processInfo.arguments
        if args.contains("-mobility-test") {
            name = "mobility-test.json"
            if args.contains("-mobility-reset") { try? FileManager.default.removeItem(at: dir.appendingPathComponent(name)) }
        }
        #endif
        url = dir.appendingPathComponent(name)
        log = MobilityLog.read(url)
    }

    func change(_ body: (inout MobilityLog) -> Void) {
        let before = log
        body(&log)
        guard log != before else { return }
        do { try log.write(url) } catch { note = "Could not save the mobility log: \(error.localizedDescription)" }
        // A step of the open session is not news for the watch.
        if log.sessions != before.sessions || log.routines != before.routines || log.exchanged != before.exchanged { PhoneLink.shared.send() }
    }

    /// Sessions from the watch. The watch normally made the workout; if not, the iPhone saves it.
    func take(_ list: [MobilitySession]) async {
        var new: [MobilitySession] = []
        change { new = $0.takeFromWatch(list) }
        for s in new where s.workoutID == nil { await saveToHealth(s, ask: false) }
    }

    func add(_ s: MobilitySession) async {
        change { $0.add(s) }
        await saveToHealth(s, ask: true)
    }

    func delete(_ s: MobilitySession) async {
        change { $0.deleteSession(s.id) }
        guard let id = s.workoutID, HKHealthStore.isHealthDataAvailable() else { return }
        let p = NSCompoundPredicate(andPredicateWithSubpredicates: [
            HKQuery.predicateForObject(with: id), HKQuery.predicateForObjects(withMetadataKey: Self.sessionKey)])
        if let w = try? await HKSampleQueryDescriptor(predicates: [.workout(p)], sortDescriptors: [], limit: 1).result(for: health).first {
            try? await health.delete(w)
        }
    }

    /// Sessions of the last two weeks that did not reach Apple Health. Shows no permission sheet.
    func saveMissing() async {
        for s in log.sessions where s.workoutID == nil && s.start > Date().addingTimeInterval(-14 * 86_400) { await saveToHealth(s, ask: false) }
    }

    private func saveToHealth(_ s: MobilitySession, ask: Bool) async {
        guard HKHealthStore.isHealthDataAvailable(), !saving.contains(s.id), s.duration >= 1 else { return }
        saving.insert(s.id); defer { saving.remove(s.id) }
        if ask, health.authorizationStatus(for: .workoutType()) == .notDetermined {
            try? await health.requestAuthorization(toShare: [HKObjectType.workoutType()], read: [HKObjectType.workoutType()])
        }
        guard health.authorizationStatus(for: .workoutType()) == .sharingAuthorized else {
            if ask { note = "Not saved to Apple Health: Heat is not allowed to write workouts." }
            return
        }
        let mine = HKQuery.predicateForObjects(withMetadataKey: Self.sessionKey, allowedValues: [s.id.uuidString])
        if let w = try? await HKSampleQueryDescriptor(predicates: [.workout(mine)], sortDescriptors: [], limit: 1).result(for: health).first {
            change { $0.setWorkout(w.uuid, for: s.id) }
            return
        }
        let config = HKWorkoutConfiguration()
        config.activityType = .flexibility
        config.locationType = .indoor
        do {
            let b = HKWorkoutBuilder(healthStore: health, configuration: config, device: .local())
            try await b.beginCollection(at: s.start)
            try await b.addMetadata([Self.sessionKey: s.id.uuidString])
            try await b.endCollection(at: s.end)
            if let w = try await b.finishWorkout() { change { $0.setWorkout(w.uuid, for: s.id) }; note = nil }
        } catch { note = "Not saved to Apple Health: \(error.localizedDescription)" }
    }
}
