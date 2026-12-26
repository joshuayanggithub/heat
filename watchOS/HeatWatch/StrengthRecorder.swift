import Foundation
import HealthKit
import HeatCore
import WatchConnectivity
import WatchKit

/// A strength session on the watch: the set log (same rules as on the iPhone) and ONE workout with heart rate.
/// The log is a file on the watch, so everything works without the iPhone; WatchLink exchanges it later.
@MainActor
final class StrengthRecorder: NSObject, ObservableObject {
    static let shared = StrengthRecorder()
    @Published private(set) var log: StrengthLog
    @Published private(set) var rest = RestTimer()
    @Published private(set) var heartRate = 0.0
    @Published private(set) var saving = false
    /// The text after a finished session.
    @Published var done: String?
    @Published private(set) var note: String?

    private let url: URL
    private let health = HKHealthStore()
    private var session: HKWorkoutSession?
    private var builder: HKLiveWorkoutBuilder?
    private var restTask: Task<Void, Never>?

    override init() {
        let dir = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        url = dir.appendingPathComponent("strength-watch.json")
        log = StrengthLog.read(url)
        super.init()
    }

    var isOpen: Bool { log.draft != nil }

    func change(_ body: (inout StrengthLog) -> Void) {
        let before = log
        body(&log)
        guard log != before else { return }          // no answer to a message with nothing new (else the two devices never stop)
        do { try log.write(url) } catch { note = "Could not save the log: \(error.localizedDescription)" }
        WatchLink.shared.sendSoon()
    }

    // MARK: Session

    /// `exercises` and `opened` are for a day of the plan. If a session is open on the iPhone, this joins it and adds nothing.
    func start(title: String = "Strength", exercises: [String] = [], opened: (UUID) -> Void = { _ in }) async {
        guard !isOpen else { return }
        done = nil; note = nil
        let now = Date(), joins = log.other.map { !$0.isStale(now: now) } ?? false
        change { $0.start(now: now, title: title); if !joins { for e in exercises { $0.addExercise(e) } } }
        if !joins, let id = log.draft?.id { opened(id) }
        await begin(at: now)
    }

    /// Heart rate and the workout. The set log also works when this fails; the iPhone then saves the workout.
    private func begin(at now: Date) async {
        guard session == nil else { return }
        try? await health.requestAuthorization(toShare: [HKObjectType.workoutType(), HKSeriesType.workoutRoute()],
                                               read: [HKObjectType.workoutType(), HKQuantityType(.heartRate), HKQuantityType(.activeEnergyBurned)])
        guard isOpen, session == nil else { return }
        guard health.authorizationStatus(for: .workoutType()) == .sharingAuthorized else {
            note = "No heart rate: Heat may not save workouts. The sets are kept."
            return
        }
        let config = HKWorkoutConfiguration()
        config.activityType = .traditionalStrengthTraining
        config.locationType = .indoor
        do {
            let s = try HKWorkoutSession(healthStore: health, configuration: config)
            adopt(s)
            s.startActivity(with: now)
            try await builder?.beginCollection(at: now)
            WKInterfaceDevice.current().play(.start)
        } catch {
            session = nil; builder = nil
            note = "No heart rate: \(error.localizedDescription). The sets are kept."
        }
    }

    private func adopt(_ s: HKWorkoutSession) {
        let b = s.associatedWorkoutBuilder()
        b.dataSource = HKLiveWorkoutDataSource(healthStore: health, workoutConfiguration: s.workoutConfiguration)
        s.delegate = self; b.delegate = self
        session = s; builder = b
    }

    /// watchOS restarted the app during a session.
    func takeBack(_ s: HKWorkoutSession) {
        adopt(s)
        if !isOpen { change { $0.start(now: s.startDate ?? Date()) } }
    }

    /// At launch, after the search for a running workout: an open session without one gets a new one, so that heart
    /// rate and the rest signal work again. The set log keeps its own start time.
    /// A session that was forgotten hours ago is closed at the time of its last set.
    func goOn() async {
        guard let d = log.draft else { return }
        if d.isStale(now: Date()) { await finish() } else if session == nil { await begin(at: Date()) }
    }

    /// The state of the iPhone. If the user ended the shared session there, it ends here too.
    func take(_ phone: StrengthLog) async {
        var end: Date?
        change { end = $0.takeFromPhone(phone) }
        if let end { await finish(at: end) }
    }

    func finish(at time: Date = Date()) async {
        guard isOpen, !saving else { return }
        saving = true; defer { saving = false }
        stopRest()
        // Not before the start of the recording (this can happen when the iPhone ended the session).
        let end = max(time, builder?.startDate?.addingTimeInterval(1) ?? time)
        var kept: StrengthSession?
        change { kept = $0.finish(now: end, onWatch: true) }            // the sets are safe before Health is asked
        let s = session, b = builder
        session = nil; builder = nil; heartRate = 0
        s?.end()
        if let kept { MobilityRecorder.shared.strengthEnded(kept.id) }
        guard let kept else {
            b?.discardWorkout()
            done = "No sets, so nothing was saved."
            return
        }
        done = "\(kept.items.count) exercise\(kept.items.count == 1 ? "" : "s"), \(kept.workSetCount) working set\(kept.workSetCount == 1 ? "" : "s")"
        if let b {
            do {
                try await b.addMetadata(["HeatStrengthSession": kept.id.uuidString])
                try await b.endCollection(at: max(kept.end ?? end, b.startDate?.addingTimeInterval(1) ?? end))
                if let w = try await b.finishWorkout() { change { $0.setWorkout(w.uuid, for: kept.id) } }
            } catch { note = "The iPhone will save the workout: \(error.localizedDescription)" }
        }
        WKInterfaceDevice.current().play(.success)
        saving = false
        WatchLink.shared.send()
    }

    func discard() {
        stopRest()
        session?.end(); builder?.discardWorkout()
        session = nil; builder = nil; heartRate = 0
        change { $0.discardDraft() }
    }

    // MARK: Sets

    func logSet(_ set: SetEntry, to itemID: UUID, exercise: Exercise) {
        change { $0.addSet(set, to: itemID) }
        WKInterfaceDevice.current().play(.click)
        let planned = MobilityRecorder.shared.log.planned(exercise.id, session: log.draft?.id)?.item.rest
        startRest(log.restSeconds[exercise.id] ?? planned ?? log.rest(for: exercise))
    }

    func startRest(_ seconds: Double) {
        rest.start(seconds: seconds, now: Date())
        restTask?.cancel()
        restTask = Task { [weak self] in
            try? await Task.sleep(for: .seconds(seconds))
            guard !Task.isCancelled else { return }
            WKInterfaceDevice.current().play(.notification)      // the workout session keeps the app running
            self?.rest.stop()
        }
    }

    func stopRest() { restTask?.cancel(); restTask = nil; rest.stop() }
}

extension StrengthRecorder: HKWorkoutSessionDelegate, HKLiveWorkoutBuilderDelegate {
    nonisolated func workoutSession(_ s: HKWorkoutSession, didChangeTo to: HKWorkoutSessionState, from: HKWorkoutSessionState, date: Date) {}
    nonisolated func workoutSession(_ s: HKWorkoutSession, didFailWithError error: Error) {
        Task { @MainActor in self.note = "Heart rate stopped: \(error.localizedDescription). The sets are kept." }
    }
    nonisolated func workoutBuilderDidCollectEvent(_ b: HKLiveWorkoutBuilder) {}
    nonisolated func workoutBuilder(_ b: HKLiveWorkoutBuilder, didCollectDataOf types: Set<HKSampleType>) {
        guard let v = b.statistics(for: HKQuantityType(.heartRate))?.mostRecentQuantity()?
            .doubleValue(for: HKUnit.count().unitDivided(by: .minute())) else { return }
        Task { @MainActor in self.heartRate = v }
    }
}

/// The watch side of the exchange (see WatchExchange.swift).
final class WatchLink: NSObject, WCSessionDelegate {
    static let shared = WatchLink()

    func activate() {
        guard WCSession.isSupported() else { return }
        WCSession.default.delegate = self
        WCSession.default.activate()
    }

    @MainActor private var waiting: Task<Void, Never>?

    /// One second after the last change (a set makes several changes).
    @MainActor func sendSoon() {
        waiting?.cancel()
        waiting = Task { @MainActor in
            try? await Task.sleep(for: .seconds(1))
            if !Task.isCancelled { self.send() }
        }
    }

    @MainActor func send() {
        // During a save the session has no workout id yet: the iPhone would make a second workout.
        guard WCSession.default.activationState == .activated, !StrengthRecorder.shared.saving,
              !MobilityRecorder.shared.saving else { return }
        let e = JSONEncoder(); e.dateEncodingStrategy = .iso8601; e.outputFormatting = .sortedKeys
        let log = StrengthRecorder.shared.log
        guard let data = try? e.encode(log.unconfirmed) else { return }
        var message = ["sessions": data]
        if let d = log.draft, let open = try? e.encode(d) { message["open"] = open }
        let mine = MobilityRecorder.shared.log
        if let m = try? e.encode(mine.pending) { message["mobility"] = m }
        if let b = mine.begin, let begin = try? e.encode(b) { message["begin"] = begin }
        do { try WCSession.default.updateApplicationContext(message) } catch { print("LINK watch: \(error)") }
    }

    private func take(_ context: [String: Any]) {
        guard let data = context["log"] as? Data else { return }
        let d = JSONDecoder(); d.dateDecodingStrategy = .iso8601
        guard let phone = try? d.decode(StrengthLog.self, from: data) else { return }
        let training = (context["training"] as? Data).flatMap { try? d.decode(WatchTraining.self, from: $0) }
        Task { @MainActor in
            if let training { MobilityRecorder.shared.take(training) }
            await StrengthRecorder.shared.take(phone)
        }
    }

    func session(_ s: WCSession, activationDidCompleteWith state: WCSessionActivationState, error: Error?) {
        take(s.receivedApplicationContext)
        Task { @MainActor in self.send() }
    }
    func session(_ s: WCSession, didReceiveApplicationContext context: [String: Any]) { take(context) }
    /// The end of a hold in a guided mobility session on the iPhone (only while Heat is open on the watch).
    func session(_ s: WCSession, didReceiveMessage message: [String: Any]) {
        if message["tap"] != nil { DispatchQueue.main.async { WKInterfaceDevice.current().play(.notification) } }
    }
}
