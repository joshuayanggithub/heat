import CoreLocation
import Foundation
import HealthKit
import HeatCore
import WatchKit

/// Records one game: a HealthKit workout session (keeps the app running with the screen off, measures heart
/// rate), GPS at full accuracy, and a workout route. On Stop the workout, its heart rate and its route are saved
/// to Apple Health; the iPhone app reads them from there.
@MainActor
final class GameRecorder: NSObject, ObservableObject {
    static let shared = GameRecorder()
    enum Phase: Equatable { case idle, starting, running, paused, saving, saved(String), failed(String) }

    @Published var phase: Phase = .idle
    /// nil: plain Start; the iPhone guesses the sport after the game.
    @Published var sport: Sport?
    @Published var startDate: Date?
    @Published var heartRate: Double = 0
    @Published var fixes = 0
    @Published var lastAccuracy: Double = -1
    @Published var distance: Double = 0
    @Published var locationStatus: CLAuthorizationStatus = .notDetermined
    @Published var locationError: String?
    /// Paused time is not game time: no GPS goes into the route and the clock stops.
    @Published var pausedTotal: TimeInterval = 0
    @Published var pausedAt: Date?

    private let store = HKHealthStore()
    private var session: HKWorkoutSession?
    private var builder: HKLiveWorkoutBuilder?
    private var routeBuilder: HKWorkoutRouteBuilder?
    private let location = CLLocationManager()
    private var lastKept: CLLocation?
    private var lastSpeed: (Date, Double)?
    private var startAttempt = 0
    private var replaying = false
    @Published var format: GameFormat?

    /// Fixes worse than this do not go into the route (metres). The iPhone app filters again.
    static let maxAccuracy: CLLocationAccuracy = 50

    override init() {
        super.init()
        location.delegate = self
        location.desiredAccuracy = kCLLocationAccuracyBest
        location.distanceFilter = kCLDistanceFilterNone
        location.activityType = .fitness
        locationStatus = location.authorizationStatus
    }

    /// Shown when Apple Health does not let Heat save workouts.
    static let healthHelp = "Heat may not save workouts yet.\n\nOn the iPhone: Health app › your picture (top right) › Apps › Heat › Turn On All.\n\nOn the watch: Settings › Health › Apps › Heat › turn on Workouts and Workout Routes.\n\nThen tap New game and Start again."

    static func activityType(_ sport: Sport) -> HKWorkoutActivityType {
        switch sport {
        case .pickleball: return .pickleball
        case .basketball: return .basketball
        case .soccer: return .soccer
        case .run: return .running
        }
    }

    func requestPermissions() async {
        let share: Set<HKSampleType> = [HKObjectType.workoutType(), HKSeriesType.workoutRoute()]
        let read: Set<HKObjectType> = [HKObjectType.workoutType(), HKSeriesType.workoutRoute(),
                                       HKQuantityType(.heartRate), HKQuantityType(.activeEnergyBurned),
                                       HKQuantityType(.distanceWalkingRunning)]
        try? await store.requestAuthorization(toShare: share, read: read)
        if location.authorizationStatus == .notDetermined { location.requestWhenInUseAuthorization() }
    }

    /// The last format chosen for each sport (the watch remembers it for the next game).
    static func savedFormat(_ sport: Sport) -> GameFormat? {
        let options = GameFormat.options(for: sport)
        let raw = UserDefaults.standard.string(forKey: "format.\(sport.rawValue)")
        return raw.flatMap(GameFormat.init(rawValue:)).flatMap { options.contains($0) ? $0 : nil } ?? options.first
    }

    /// `sport` nil: plain Start. Apple Health gets type "Other" and the tag SportGuess.metadataKey; the iPhone
    /// guesses the sport from the GPS track and the user can change it there.
    func start(_ sport: Sport?, format: GameFormat? = nil) async {
        guard phase == .idle || isFinished else { return }
        self.sport = sport
        if let sport, let format { UserDefaults.standard.set(format.rawValue, forKey: "format.\(sport.rawValue)") }
        self.format = sport.flatMap(Self.savedFormat)
        phase = .starting
        // never hang on the sport list: if this start has not finished in 20 s, say why (only this attempt)
        startAttempt += 1
        let attempt = startAttempt
        Task { @MainActor [weak self] in
            try? await Task.sleep(for: .seconds(20))
            if let self, self.startAttempt == attempt, self.phase == .starting {
                self.startAttempt += 1            // a late finish of this attempt must not overwrite the message
                self.phase = .failed("The game did not start. Allow Heat in the Health and location prompts, then try again.")
            }
        }
        await requestPermissions()
        guard startAttempt == attempt else { return }
        // Health said no (or the answer was never given): say where to turn it on, not just "not authorized"
        let denied = [HKObjectType.workoutType(), HKSeriesType.workoutRoute()].contains {
            store.authorizationStatus(for: $0) != .sharingAuthorized
        }
        if denied {
            startAttempt += 1
            phase = .failed(Self.healthHelp)
            return
        }
        let config = HKWorkoutConfiguration()
        config.activityType = sport.map(Self.activityType) ?? .other
        config.locationType = .outdoor
        do {
            let session = try HKWorkoutSession(healthStore: store, configuration: config)
            let builder = session.associatedWorkoutBuilder()
            builder.dataSource = HKLiveWorkoutDataSource(healthStore: store, workoutConfiguration: config)
            session.delegate = self
            builder.delegate = self
            self.session = session
            self.builder = builder
            routeBuilder = HKWorkoutRouteBuilder(healthStore: store, device: nil)
            fixes = 0; distance = 0; heartRate = 0; lastKept = nil; lastSpeed = nil; lastAccuracy = -1; locationError = nil
            pausedTotal = 0; pausedAt = nil
            let now = Date()
            session.startActivity(with: now)
            try await builder.beginCollection(at: now)
            startDate = now
            RouteJournal.begin(start: now)
            location.allowsBackgroundLocationUpdates = true
            location.startUpdatingLocation()
            phase = .running
            WKInterfaceDevice.current().play(.start)
        } catch {
            let code = (error as? HKError)?.code
            phase = .failed(code == .errorAuthorizationDenied || code == .errorAuthorizationNotDetermined
                            ? Self.healthHelp : "Could not start: \(error.localizedDescription)")
        }
    }

    var isFinished: Bool {
        if case .saved = phase { return true }
        if case .failed = phase { return true }
        return false
    }

    /// Game time so far: wall time minus pauses.
    func elapsed(at now: Date) -> TimeInterval {
        guard let startDate else { return 0 }
        return max(0, now.timeIntervalSince(startDate) - pausedTotal - (pausedAt.map { now.timeIntervalSince($0) } ?? 0))
    }

    func pause() {
        guard phase == .running else { return }
        session?.pause()
        pausedAt = Date(); lastSpeed = nil
        phase = .paused
        WKInterfaceDevice.current().play(.stop)
    }

    func resume() {
        guard phase == .paused else { return }
        session?.resume()
        if let p = pausedAt { pausedTotal += Date().timeIntervalSince(p) }
        pausedAt = nil
        phase = .running
        WKInterfaceDevice.current().play(.start)
    }

    /// The app was stopped by watchOS during a game: take the running workout back and go on recording.
    /// `quiet`: called at every app launch, where "no workout to take back" is the normal case.
    func recover(quiet: Bool = false) async {
        guard phase == .idle else { return }
        do {
            guard let session = try await store.recoverActiveWorkoutSession() else {
                if !quiet { print("recover: no active workout") }
                return
            }
            if session.workoutConfiguration.activityType == .traditionalStrengthTraining {
                StrengthRecorder.shared.takeBack(session)
                return
            }
            if session.workoutConfiguration.activityType == .flexibility {
                MobilityRecorder.shared.takeBack(session)
                return
            }
            let builder = session.associatedWorkoutBuilder()
            builder.dataSource = HKLiveWorkoutDataSource(healthStore: store, workoutConfiguration: session.workoutConfiguration)
            session.delegate = self
            builder.delegate = self
            self.session = session
            self.builder = builder
            // the route goes on; points from before the stop come back from the journal file
            routeBuilder = HKWorkoutRouteBuilder(healthStore: store, device: nil)
            sport = GameStoreSport.sport(of: session.workoutConfiguration.activityType)
            format = sport.flatMap(Self.savedFormat)
            startDate = session.startDate ?? Date()
            pausedTotal = 0; pausedAt = nil; fixes = 0; lastKept = nil; lastSpeed = nil
            location.allowsBackgroundLocationUpdates = true
            location.startUpdatingLocation()
            let saved = RouteJournal.load(start: startDate ?? Date())
            if !saved.isEmpty {
                phase = .running; replaying = true
                add(saved)
                replaying = false
                print("recover: \(saved.count) GPS points back from the journal")
            }
            phase = session.state == .paused ? .paused : .running
            if phase == .paused { pausedAt = Date() }
        } catch {
            if !quiet { phase = .failed("Could not take back the game after a restart: \(error.localizedDescription)") }
        }
    }

    func stop() async {
        if phase == .paused { resume() }
        guard phase == .running, let session, let builder else { return }
        phase = .saving
        location.stopUpdatingLocation()
        let end = Date()
        session.end()
        do {
            if let format { try? await builder.addMetadata([GameFormat.metadataKey: format.rawValue]) }
            if sport == nil { try? await builder.addMetadata([SportGuess.metadataKey: true]) }
            try await builder.endCollection(at: end)
            guard let workout = try await builder.finishWorkout() else {
                phase = .failed("Apple Health did not save the workout.")
                return
            }
            if fixes > 0, let routeBuilder {
                _ = try await routeBuilder.finishRoute(with: workout, metadata: nil)
            }
            let t = Int(elapsed(at: end))
            let time = t < 60 ? "\(t) s" : t < 3600 ? "\(t / 60) min" : "\(t / 3600) h \(t / 60 % 60) min"
            let title = sport?.title ?? "Game"
            let name = format.map { "\(title) · \($0.title)" } ?? title
            phase = .saved("\(name), \(time), \(fixes) GPS points")
            RouteJournal.clear()
            WKInterfaceDevice.current().play(.success)
        } catch {
            phase = .failed("Saving failed: \(error.localizedDescription)")
        }
        self.session = nil
        self.builder = nil
        routeBuilder = nil
    }

    func reset() { phase = .idle; startDate = nil }

    fileprivate func add(_ locations: [CLLocation]) {
        let good = locations.filter { $0.horizontalAccuracy >= 0 && $0.horizontalAccuracy <= Self.maxAccuracy }
        if let last = locations.last { lastAccuracy = last.horizontalAccuracy }
        guard !good.isEmpty, phase == .running else { return }
        for l in good {
            // live distance from the chip's Doppler speed: standing still with GPS wander adds nothing
            if l.speed >= 0 {
                if let (t, v) = lastSpeed {
                    let dt = l.timestamp.timeIntervalSince(t), mean = (v + l.speed) / 2
                    if dt > 0, dt <= 10, mean >= 0.4 { distance += mean * dt }
                }
                lastSpeed = (l.timestamp, l.speed)
            } else if let prev = lastKept, l.distance(from: prev) > max(3, l.horizontalAccuracy) {
                distance += l.distance(from: prev)
            }
            if lastKept == nil || l.speed < 0 || l.distance(from: lastKept!) > max(3, l.horizontalAccuracy) || l.speed >= 0 { lastKept = l }
        }
        fixes += good.count
        routeBuilder?.insertRouteData(good) { _, _ in }
        if !replaying { RouteJournal.append(good) }
    }
}

extension GameRecorder: CLLocationManagerDelegate {
    nonisolated func locationManager(_ manager: CLLocationManager, didUpdateLocations locations: [CLLocation]) {
        Task { @MainActor in self.add(locations) }
    }

    nonisolated func locationManagerDidChangeAuthorization(_ manager: CLLocationManager) {
        let status = manager.authorizationStatus
        Task { @MainActor in
            self.locationStatus = status
            // Permission given during a game: start GPS now.
            if self.phase == .running, status == .authorizedWhenInUse || status == .authorizedAlways {
                self.location.startUpdatingLocation()
            }
        }
    }

    nonisolated func locationManager(_ manager: CLLocationManager, didFailWithError error: Error) {
        let text = (error as? CLError).map { "CLError \($0.code.rawValue)" } ?? error.localizedDescription
        Task { @MainActor in self.locationError = text }
    }
}

extension GameRecorder: HKWorkoutSessionDelegate, HKLiveWorkoutBuilderDelegate {
    nonisolated func workoutSession(_ workoutSession: HKWorkoutSession, didChangeTo toState: HKWorkoutSessionState,
                                    from fromState: HKWorkoutSessionState, date: Date) {}

    nonisolated func workoutSession(_ workoutSession: HKWorkoutSession, didFailWithError error: Error) {
        Task { @MainActor in self.phase = .failed("Workout stopped: \(error.localizedDescription)") }
    }

    nonisolated func workoutBuilderDidCollectEvent(_ workoutBuilder: HKLiveWorkoutBuilder) {}

    nonisolated func workoutBuilder(_ workoutBuilder: HKLiveWorkoutBuilder, didCollectDataOf collectedTypes: Set<HKSampleType>) {
        let hr = HKQuantityType(.heartRate)
        guard collectedTypes.contains(hr),
              let value = workoutBuilder.statistics(for: hr)?.mostRecentQuantity()?
                .doubleValue(for: HKUnit.count().unitDivided(by: .minute())) else { return }
        Task { @MainActor in self.heartRate = value }
    }
}


/// Each kept GPS point, written to a file as it arrives, so a restart of the app (crash, or watchOS ending it)
/// does not lose the route so far. First line: the workout start time. Deleted when the game is saved.
struct RouteJournal {
    static let url = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
        .appendingPathComponent("route-journal.csv")

    static func begin(start: Date) {
        try? FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        try? "\(start.timeIntervalSince1970)\n".write(to: url, atomically: true, encoding: .utf8)
    }

    static func append(_ ls: [CLLocation]) {
        guard let h = try? FileHandle(forWritingTo: url) else { return }
        defer { try? h.close() }
        let text = ls.map { l in
            "\(l.timestamp.timeIntervalSince1970),\(l.coordinate.latitude),\(l.coordinate.longitude),\(l.altitude),"
            + "\(l.horizontalAccuracy),\(l.verticalAccuracy),\(l.course),\(l.speed)\n"
        }.joined()
        _ = try? h.seekToEnd()
        try? h.write(contentsOf: Data(text.utf8))
    }

    /// The saved points, only if the file belongs to the workout that started at `start` (±2 s).
    static func load(start: Date) -> [CLLocation] {
        guard let text = try? String(contentsOf: url, encoding: .utf8) else { return [] }
        var lines = text.split(separator: "\n")
        guard let head = lines.first.flatMap({ Double($0) }), abs(head - start.timeIntervalSince1970) < 2 else { return [] }
        lines.removeFirst()
        return lines.compactMap { line in
            let v = line.split(separator: ",").compactMap { Double($0) }
            guard v.count == 8 else { return nil }      // a half-written last line is skipped
            return CLLocation(coordinate: .init(latitude: v[1], longitude: v[2]), altitude: v[3],
                              horizontalAccuracy: v[4], verticalAccuracy: v[5], course: v[6], speed: v[7],
                              timestamp: Date(timeIntervalSince1970: v[0]))
        }
    }

    static func clear() { try? FileManager.default.removeItem(at: url) }
}
