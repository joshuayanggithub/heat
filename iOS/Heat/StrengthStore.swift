import Foundation
import HealthKit
import HeatCore
import UIKit

/// Keeps the strength log in one file on the phone and saves each finished session to Apple Health as ONE workout.
/// The rules are in HeatCore (`StrengthLog`); this class only stores and talks to Health.
@MainActor
final class StrengthStore: ObservableObject {
    @Published private(set) var log: StrengthLog
    @Published private(set) var rest = RestTimer()
    /// Why the last session is not in Apple Health, if it is not.
    @Published var healthNote: String?
    @Published var saveError: String?

    private let url: URL
    private let health = HKHealthStore()
    static let sessionKey = "HeatStrengthSession"
    private var saving: Set<UUID> = []
    private var restEnd: Task<Void, Never>?

    init() {
        let dir = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        var name = "strength.json"
        #if DEBUG
        // UI tests use their own file, so that they never touch the user's log.
        let args = ProcessInfo.processInfo.arguments
        if args.contains("-strength-test") {
            name = "strength-test.json"
            if args.contains("-strength-reset") { try? FileManager.default.removeItem(at: dir.appendingPathComponent(name)) }
        }
        #endif
        url = dir.appendingPathComponent(name)
        log = StrengthLog.read(url)
        #if DEBUG
        if args.contains("-strength-test"), args.contains("-strength-seed") { log = Self.seeded(); try? log.write(url) }
        #endif
    }

    #if DEBUG
    /// Made-up sessions for the UI test of the graphs: 8 weeks of squats that get heavier, and pull-ups.
    static func seeded() -> StrengthLog {
        var log = StrengthLog()
        let now = Date()
        for k in 0..<8 {
            let start = now.addingTimeInterval(-Double(7 * (7 - k) + 1) * 86_400)
            let kg = WeightUnit.lb.toKg(Double(185 + 10 * k))
            let squat = LoggedExercise(exerciseID: "back-squat", sets: [
                SetEntry(reps: 5, weightKg: WeightUnit.lb.toKg(135), warmup: true, at: start),
                SetEntry(reps: 5, weightKg: kg, at: start), SetEntry(reps: 5, weightKg: kg, at: start), SetEntry(reps: 5, weightKg: kg, at: start)])
            let pull = LoggedExercise(exerciseID: "pull-up", sets: [SetEntry(reps: 6 + k / 2, at: start), SetEntry(reps: 5 + k / 2, at: start)])
            log.sessions.append(StrengthSession(start: start, end: start.addingTimeInterval(2700), items: [squat, pull]))
        }
        // The made-up sessions must never reach Apple Health.
        for k in log.sessions.indices { log.sessions[k].workoutID = UUID() }
        // A session in progress this week, and one more squat day this week for the muscle graph.
        let today = now.addingTimeInterval(-1500)
        log.start(now: today)
        if let id = log.addExercise("back-squat") {
            log.addSet(SetEntry(reps: 5, weightKg: WeightUnit.lb.toKg(135), warmup: true, at: today), to: id)
            log.addSet(SetEntry(reps: 5, weightKg: WeightUnit.lb.toKg(265), at: today), to: id)
            log.addSet(SetEntry(reps: 5, weightKg: WeightUnit.lb.toKg(265), at: today), to: id)
        }
        _ = log.addExercise("lat-pulldown")
        return log
    }
    #endif

    /// Every change goes through here and is written to the file immediately.
    func change(_ body: (inout StrengthLog) -> Void) {
        let before = log
        body(&log)
        guard log != before else { return }          // no answer to a message with nothing new (else the two devices never stop)
        do { try log.write(url); saveError = nil }
        catch { saveError = "Could not save the strength log: \(error.localizedDescription)" }
        PhoneLink.shared.send()
    }

    /// Sessions from the watch, and the one that is open there. The watch normally made the workout; if not, the iPhone saves it.
    func take(_ list: [StrengthSession], open: StrengthSession?) async {
        var new: [StrengthSession] = [], replaced: [UUID: UUID] = [:]
        let hadDraft = log.draft != nil
        change { new = $0.takeFromWatch(list, open: open, replaced: &replaced) }
        if hadDraft, log.draft == nil { stopRest() }
        // The workout of the watch has the heart rate, so the one that the iPhone made for the same session goes.
        for (session, workout) in replaced { await deleteWorkout(workout, of: [session]) }
        for s in new where s.workoutID == nil { await saveToHealth(s) }
    }

    func exercise(_ id: String) -> Exercise? { ExerciseCatalog.exercise(id) }

    /// Logs a set and starts the rest clock.
    func logSet(_ set: SetEntry, to itemID: UUID, exercise: Exercise, rest planned: Double? = nil) {
        change { $0.addSet(set, to: itemID) }
        var seconds = planned ?? log.rest(for: exercise)
        #if DEBUG
        if ProcessInfo.processInfo.arguments.contains("-notify") { seconds = 12 }      // UI test of the signal
        #endif
        rest.start(seconds: seconds, now: Date()); planRest()
    }

    func addRest(_ seconds: Double) { rest.add(seconds, now: Date()); planRest() }
    func stopRest() { rest.stop(); planRest() }

    /// The signal at the end of the rest.
    private func planRest() {
        restEnd?.cancel()
        let left = rest.remaining(now: Date())
        guard left > 0, let end = rest.endsAt else { Signal.cancel("rest"); return }
        Signal.plan("rest", [(left, "Rest is over", "Time for the next set.")])
        restEnd = Task { [weak self] in
            try? await Task.sleep(for: .seconds(left))
            guard !Task.isCancelled, let self else { return }
            // Later than 2 s: the app was in the background, and the notification gave the signal.
            if Date().timeIntervalSince(end) < 2, UIApplication.shared.applicationState == .active { Signal.now() }
            self.rest.stop()
        }
    }

    /// Closes the open session. Returns it if it had sets.
    func finish() async -> StrengthSession? {
        var done: StrengthSession?
        change { done = $0.finish(now: Date()) }
        stopRest()
        if let done { await saveToHealth(done) }
        return done
    }

    func delete(_ session: StrengthSession) async {
        change { $0.delete(session.id) }
        // A workout that another session also uses stays.
        guard let id = session.workoutID, !log.sessions.contains(where: { $0.workoutID == id }) else { return }
        await deleteWorkout(id, of: [session.id] + (session.mergedIDs ?? []))
    }

    /// Removes a workout only if Heat made it for one of these sessions.
    private func deleteWorkout(_ id: UUID, of sessions: [UUID]) async {
        guard HKHealthStore.isHealthDataAvailable() else { return }
        let p = NSCompoundPredicate(andPredicateWithSubpredicates: [HKQuery.predicateForObject(with: id),
            HKQuery.predicateForObjects(withMetadataKey: Self.sessionKey, allowedValues: sessions.map(\.uuidString))])
        let found = try? await HKSampleQueryDescriptor(predicates: [.workout(p)], sortDescriptors: [], limit: 1).result(for: health)
        if let w = found?.first { try? await health.delete(w) }
    }

    /// Tries again for a session that is not in Apple Health yet.
    func saveAgain(_ id: UUID) async {
        if let s = log.sessions.first(where: { $0.id == id }) { await saveToHealth(s) }
    }

    /// When the app opens: saves recent sessions that did not reach Apple Health (the app was closed during a save,
    /// for example). Never shows the permission sheet by itself.
    func saveMissing(now: Date = Date()) async {
        guard HKHealthStore.isHealthDataAvailable(),
              health.authorizationStatus(for: .workoutType()) == .sharingAuthorized else { return }
        for s in log.sessions where s.workoutID == nil && s.end != nil && s.start > now.addingTimeInterval(-14 * 86_400) {
            await saveToHealth(s)
        }
        await removeDoubles(now: now)
    }

    /// A session has one workout. If the watch gave a better one and the delete of the iPhone's own workout did not work
    /// (a locked phone, for example), it is deleted here. Only workouts that this iPhone app made can go.
    private func removeDoubles(now: Date) async {
        let p = NSCompoundPredicate(andPredicateWithSubpredicates: [HKQuery.predicateForObjects(withMetadataKey: Self.sessionKey),
            HKQuery.predicateForSamples(withStart: now.addingTimeInterval(-15 * 86_400), end: nil)])
        guard let all = try? await HKSampleQueryDescriptor(predicates: [.workout(p)], sortDescriptors: []).result(for: health) else { return }
        let ids = Set(all.map(\.uuid))
        for w in all where w.sourceRevision.source.bundleIdentifier == Bundle.main.bundleIdentifier {
            guard let key = w.metadata?[Self.sessionKey] as? String,
                  let linked = log.sessions.first(where: { $0.id.uuidString == key })?.workoutID,
                  linked != w.uuid, ids.contains(linked) else { continue }
            try? await health.delete(w)
        }
    }

    /// One workout in Apple Health for one session. If a strength workout from another recorder (the watch, for
    /// example) already covers the session, Heat links to it and writes nothing.
    private func saveToHealth(_ session: StrengthSession) async {
        // One save at a time for a session (a second tap must not make a second workout).
        guard !saving.contains(session.id),
              log.sessions.first(where: { $0.id == session.id })?.workoutID == nil else { return }
        saving.insert(session.id); defer { saving.remove(session.id) }
        healthNote = nil
        guard HKHealthStore.isHealthDataAvailable(), let end = session.end else { return }
        // A save that finished just before the app was closed: the workout is there, only the link is missing.
        let mine = HKQuery.predicateForObjects(withMetadataKey: Self.sessionKey, allowedValues: [session.id.uuidString])
        if let w = try? await HKSampleQueryDescriptor(predicates: [.workout(mine)], sortDescriptors: [], limit: 1)
            .result(for: health).first {
            change { $0.setWorkout(w.uuid, for: session.id) }
            return
        }
        let strength = NSCompoundPredicate(orPredicateWithSubpredicates: [
            HKQuery.predicateForWorkouts(with: .traditionalStrengthTraining),
            HKQuery.predicateForWorkouts(with: .functionalStrengthTraining)])
        let near = HKQuery.predicateForSamples(withStart: session.start.addingTimeInterval(-3600),
                                               end: end.addingTimeInterval(3600))
        let p = NSCompoundPredicate(andPredicateWithSubpredicates: [strength, near])
        let existing = (try? await HKSampleQueryDescriptor(predicates: [.workout(p)], sortDescriptors: [], limit: 20)
            .result(for: health)) ?? []
        let length = max(1, end.timeIntervalSince(session.start))
        if let same = existing.first(where: { w in
            let overlap = min(w.endDate, end).timeIntervalSince(max(w.startDate, session.start))
            return overlap > 0.5 * min(length, max(1, w.endDate.timeIntervalSince(w.startDate)))
        }) {
            change { $0.setWorkout(same.uuid, for: session.id) }
            return
        }
        // The first time, iOS shows its permission sheet here.
        if health.authorizationStatus(for: .workoutType()) == .notDetermined {
            try? await health.requestAuthorization(toShare: [HKObjectType.workoutType()], read: [HKObjectType.workoutType()])
        }
        guard health.authorizationStatus(for: .workoutType()) == .sharingAuthorized else {
            healthNote = "Not saved to Apple Health: Heat is not allowed to write workouts. "
                + "Change it in Settings › Health › Data Access & Devices › Heat."
            return
        }
        let config = HKWorkoutConfiguration()
        config.activityType = .traditionalStrengthTraining
        config.locationType = .indoor
        do {
            let builder = HKWorkoutBuilder(healthStore: health, configuration: config, device: .local())
            try await builder.beginCollection(at: session.start)
            try await builder.addMetadata([Self.sessionKey: session.id.uuidString])
            try await builder.endCollection(at: end)
            if let workout = try await builder.finishWorkout() {
                // The watch gave its workout during this save, or the session was deleted: this one is not needed.
                let now = log.sessions.first { $0.id == session.id }
                if now == nil || (now?.workoutID != nil && now?.workoutID != workout.uuid) {
                    await deleteWorkout(workout.uuid, of: [session.id])
                    return
                }
                change { $0.setWorkout(workout.uuid, for: session.id) }
            } else {
                healthNote = "Apple Health did not confirm the save. Heat tries again the next time you open it."
            }
        } catch {
            healthNote = "Not saved to Apple Health: \(error.localizedDescription)"
        }
    }
}
