import Foundation
import HealthKit
import HeatCore
import WatchKit

/// A guided mobility session on the watch, with ONE workout (heart rate), and the day of the training plan.
/// The state is a file on the watch, so everything works without the iPhone; WatchLink exchanges it later.
@MainActor
final class MobilityRecorder: NSObject, ObservableObject {
    static let shared = MobilityRecorder()
    @Published private(set) var log: WatchMobilityLog
    @Published private(set) var run: GuidedRun?
    @Published private(set) var heartRate = 0.0
    @Published private(set) var saving = false
    /// The finished session, for the last page.
    @Published var done: MobilitySession?
    @Published private(set) var note: String?
    /// The mobility part of the plan day whose strength part was finished now.
    @Published var after: MobilityRoutine?

    private let url: URL
    private let health = HKHealthStore()
    private var session: HKWorkoutSession?
    private var builder: HKLiveWorkoutBuilder?
    private var clock: Task<Void, Never>?

    override init() {
        let dir = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        url = dir.appendingPathComponent("mobility-watch.json")
        log = LogFile.read(url, empty: WatchMobilityLog())
        super.init()
    }

    var isOpen: Bool { run != nil }

    private func change(_ body: (inout WatchMobilityLog) -> Void) {
        let before = log
        body(&log)
        guard log != before else { return }
        let e = JSONEncoder(); e.dateEncodingStrategy = .iso8601; e.outputFormatting = .sortedKeys
        do { try e.encode(log).write(to: url, options: .atomic) } catch { note = "Could not save the log: \(error.localizedDescription)" }
        if log.pending != before.pending || log.begin != before.begin { WatchLink.shared.sendSoon() }
    }

    func take(_ training: WatchTraining) { change { $0.take(training) } }

    // MARK: Plan

    /// Starts the strength part of the plan day. The iPhone gets the start and goes to the next day when the session is saved.
    func startPlanStrength() async {
        guard let p = log.training.plan, !isOpen, !StrengthRecorder.shared.isOpen else { return }
        let r = StrengthRecorder.shared
        await r.start(title: "\(p.planName): \(p.day.name)", exercises: p.day.strength.map(\.ref)) { id in
            self.change { $0.begin = WatchBegin(planID: p.planID, day: p.index, strengthID: id, at: Date()) }
        }
    }
    func startPlanMobility() async {
        guard let p = log.training.plan else { return }
        // On a day with strength, the strength session is what finishes the day.
        if p.day.strength.isEmpty { change { $0.begin = WatchBegin(planID: p.planID, day: p.index, strengthID: nil, at: Date()) } }
        await start(p.routine)
    }
    /// Called when a strength session ends: offers the mobility part of the same day.
    func strengthEnded(_ id: UUID) {
        guard let p = log.training.plan, !p.day.mobility.isEmpty, log.begin?.strengthID == id || p.openStrengthID == id else { return }
        after = p.routine
    }

    // MARK: Session

    func start(_ routine: MobilityRoutine, draft: GuidedDraft? = nil) async {
        guard !isOpen, !saving, !StrengthRecorder.shared.isOpen, GameRecorder.shared.phase == .idle else { return }
        done = nil; note = nil; after = nil
        let r = GuidedRun(routine, draft: draft, now: Date())
        guard !r.timeline.steps.isEmpty else { return }
        run = r
        keep(); tickOn()
        if r.finished != nil { await finish() } else { await begin() }
    }

    /// Heart rate and the workout. The session also works when this fails; the iPhone then saves the workout.
    private func begin() async {
        guard session == nil else { return }
        try? await health.requestAuthorization(toShare: [HKObjectType.workoutType(), HKSeriesType.workoutRoute()],
                                               read: [HKObjectType.workoutType(), HKQuantityType(.heartRate), HKQuantityType(.activeEnergyBurned)])
        guard isOpen, session == nil else { return }
        guard health.authorizationStatus(for: .workoutType()) == .sharingAuthorized else {
            note = "No heart rate: Heat may not save workouts. The moves are kept."
            return
        }
        let config = HKWorkoutConfiguration()
        config.activityType = .flexibility
        config.locationType = .indoor
        let now = Date()
        do {
            let s = try HKWorkoutSession(healthStore: health, configuration: config)
            adopt(s)
            s.startActivity(with: now)
            try await builder?.beginCollection(at: now)
            WKInterfaceDevice.current().play(.start)
        } catch {
            session = nil; builder = nil
            note = "No heart rate: \(error.localizedDescription). The moves are kept."
        }
    }

    private func adopt(_ s: HKWorkoutSession) {
        let b = s.associatedWorkoutBuilder()
        b.dataSource = HKLiveWorkoutDataSource(healthStore: health, workoutConfiguration: s.workoutConfiguration)
        s.delegate = self; b.delegate = self
        session = s; builder = b
    }

    /// watchOS restarted the app during a session. `goOn` then takes the place from the file.
    func takeBack(_ s: HKWorkoutSession) {
        if log.draft == nil { s.end(); s.associatedWorkoutBuilder().discardWorkout() } else { adopt(s) }
    }

    /// At launch, after the search for a running workout. A session that was left hours ago is closed at its last step.
    func goOn() async {
        guard let d = log.draft, !isOpen else { return }
        if Date().timeIntervalSince(d.savedAt) > 3600 {
            run = GuidedRun(d.routine, draft: d, now: d.savedAt)
            await finish(at: d.savedAt)
        } else { await start(d.routine, draft: d) }
    }

    /// The clock of the session. The workout keeps the app running with the screen off.
    private func tickOn() {
        clock?.cancel()
        clock = Task { [weak self] in
            while !Task.isCancelled {
                try? await Task.sleep(for: .milliseconds(250))
                guard !Task.isCancelled, let self, var r = self.run else { return }
                let ended = r.tick(Date())
                self.run = r
                if ended { await self.moved() }
            }
        }
    }

    /// After a step: the signal on the wrist, the file, and the end of the session.
    private func moved() async {
        keep()
        guard let r = run else { return }
        if r.finished != nil { await finish() }
        else { WKInterfaceDevice.current().play(r.step?.kind == .work ? .start : .notification) }
    }
    private func keep() { let d = run?.draft(Date()); change { $0.draft = d } }

    func complete(_ load: MoveLoad?) { run?.complete(load, now: Date()); Task { await moved() } }
    func go(_ by: Int) { guard let r = run else { return }; run?.go(r.index + by, now: Date()); Task { await moved() } }
    func setPaused(_ on: Bool) { run?.setPaused(on, now: Date()) }

    func finish(at time: Date = Date()) async {
        guard !saving, var r = run else { return }
        saving = true; clock?.cancel()
        r.end(time); run = r
        let s = session, b = builder
        session = nil; builder = nil; heartRate = 0
        s?.end()
        guard var kept = r.session(time) else {
            b?.discardWorkout()
            run = nil; saving = false
            change { $0.draft = nil }
            return
        }
        change { $0.pending.append(kept); $0.draft = nil }           // the moves are safe before Health is asked
        if let b {
            do {
                try await b.addMetadata(["HeatMobilitySession": kept.id.uuidString])
                try await b.endCollection(at: max(kept.end, b.startDate?.addingTimeInterval(1) ?? kept.end))
                if let w = try await b.finishWorkout() { kept.workoutID = w.uuid; update(kept) }
            } catch { note = "The iPhone will save the workout: \(error.localizedDescription)" }
        }
        WKInterfaceDevice.current().play(.success)
        run = nil; saving = false; done = kept
        WatchLink.shared.send()
    }

    func discard() {
        clock?.cancel()
        session?.end(); builder?.discardWorkout()
        session = nil; builder = nil; heartRate = 0; run = nil
        change { $0.draft = nil; if $0.begin?.strengthID == nil { $0.begin = nil } }
    }

    func setPain(_ pain: Int) {
        guard var s = done else { return }
        s.kneePain = pain; done = s; update(s)
        WatchLink.shared.sendSoon()
    }

    /// If the iPhone confirmed the session in the meantime, it is sent again with the new value.
    private func update(_ s: MobilitySession) {
        change { log in
            if let i = log.pending.firstIndex(where: { $0.id == s.id }) { log.pending[i] = s } else { log.pending.append(s) }
        }
    }
}

extension MobilityRecorder: HKWorkoutSessionDelegate, HKLiveWorkoutBuilderDelegate {
    nonisolated func workoutSession(_ s: HKWorkoutSession, didChangeTo to: HKWorkoutSessionState, from: HKWorkoutSessionState, date: Date) {}
    nonisolated func workoutSession(_ s: HKWorkoutSession, didFailWithError error: Error) {
        Task { @MainActor in self.note = "Heart rate stopped: \(error.localizedDescription). The moves are kept." }
    }
    nonisolated func workoutBuilderDidCollectEvent(_ b: HKLiveWorkoutBuilder) {}
    nonisolated func workoutBuilder(_ b: HKLiveWorkoutBuilder, didCollectDataOf types: Set<HKSampleType>) {
        guard let v = b.statistics(for: HKQuantityType(.heartRate))?.mostRecentQuantity()?
            .doubleValue(for: HKUnit.count().unitDivided(by: .minute())) else { return }
        Task { @MainActor in self.heartRate = v }
    }
}
