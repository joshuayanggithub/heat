import CoreLocation
import Foundation
import HealthKit
import HeatCore

/// One workout from Apple Health that Heat can draw.
struct Game: Identifiable, Hashable {
    let workout: HKWorkout
    /// nil: plain Start that is not resolved yet, or indoors with no GPS and no answer from the user.
    var sport: Sport?
    var basis: SportBasis = .chosen
    /// Why Heat thinks this sport (for guesses), e.g. "you covered about 7 × 7 m".
    var reason: String?
    /// Started with plain Start: Health type "Other", sport guessed on the phone.
    var auto: Bool { basis != .chosen }
    var id: UUID { workout.uuid }
    var start: Date { workout.startDate }
    var end: Date { workout.endDate }
    var source: String { workout.sourceRevision.source.name }
    var sourceIsHeat: Bool { workout.sourceRevision.source.bundleIdentifier.hasPrefix("com.joshuayanggithub.heat") }
    /// Chosen on the watch at the start, if any.
    var format: GameFormat? {
        guard let sport, let f = (workout.metadata?[GameFormat.metadataKey] as? String).flatMap(GameFormat.init(rawValue:)),
              GameFormat.options(for: sport).contains(f) else { return nil }   // a changed sport drops the old format
        return f
    }
    /// "Pickleball" or "Pickleball · Doubles"
    var title: String { let t = sport?.title ?? "Game"; return format.map { "\(t) · \($0.title)" } ?? t }
    var symbol: String { sport?.symbol ?? "figure.mixed.cardio" }
}

/// Reads games, their GPS routes and heart rate from Apple Health. GPS and heart rate leave the phone only when
/// the user shares a file (RouteExport, ShareHeat).
@MainActor
final class GameStore: ObservableObject {
    @Published var games: [Game] = []
    @Published var status: String?
    /// A game started from this phone that has not shown up in Health yet (cleared when it does, or after 4 h).
    @Published var live: (sport: Sport, since: Date)?
    let health = HKHealthStore()

    init() {
        #if DEBUG
        if ProcessInfo.processInfo.arguments.contains("-reset-sports") { SportMemory.reset() }   // once per launch
        #endif
    }

    static func sport(of type: HKWorkoutActivityType) -> Sport? {
        switch type {
        case .pickleball: return .pickleball
        case .basketball: return .basketball
        case .soccer: return .soccer
        case .running: return .run
        default: return nil
        }
    }

    /// Opens Heat on the paired Apple Watch and starts recording this sport there.
    func startOnWatch(_ sport: Sport) async -> String {
        let config = HKWorkoutConfiguration()
        config.activityType = switch sport {
        case .pickleball: .pickleball
        case .basketball: .basketball
        case .soccer: .soccer
        case .run: .running
        }
        config.locationType = .outdoor
        let health = self.health
        // The first of "the watch answered" and "15 s passed" wins. (A task group would wait for both, so a
        // watch that never answers would leave the button spinning forever; seen on a loaded Mac, 19 Dec.)
        let once = ResumeOnce()
        return await withCheckedContinuation { (cont: CheckedContinuation<String, Never>) in
            health.startWatchApp(with: config) { ok, error in
                if ok { Task { @MainActor in self.live = (sport, Date()) } }
                once.resume(cont, ok
                    ? "Heat opened on the watch for \(sport.title). Check that the timer runs there. To end, swipe right on the watch and tap End."
                    : "Could not start on the watch: \(error?.localizedDescription ?? "unknown error"). "
                      + "Check that Heat is installed on the watch (Watch app › Heat › Install) and the watch is near.")
            }
            DispatchQueue.main.asyncAfter(deadline: .now() + 15) {
                once.resume(cont, "The watch did not answer in 15 s. Open Heat on the watch and start there; "
                    + "if Heat is not on the watch, install it in the iPhone's Watch app.")
            }
        }
    }

    /// What the app reads. The SwiftUI permission sheet (healthDataAccessRequest in GameList) asks for these.
    let readTypes: Set<HKObjectType> = [HKObjectType.workoutType(), HKSeriesType.workoutRoute(), HKQuantityType(.heartRate)]
    /// The iPhone writes one thing: a strength session as a workout (StrengthStore). Debug builds also write a
    /// route (the simulator test seeds a game).
    var shareTypes: Set<HKSampleType> {
        #if DEBUG
        if DebugSeed.requested { return [HKObjectType.workoutType(), HKSeriesType.workoutRoute()] }
        #endif
        return [HKObjectType.workoutType()]
    }

    func load() async {
        guard HKHealthStore.isHealthDataAvailable() else { status = "Apple Health is not available."; return }
        #if DEBUG
        if DebugSeed.requested {
            do { try await DebugSeed.seed(health) } catch { status = "Seed failed: \(error.localizedDescription)" }
            if ProcessInfo.processInfo.arguments.contains("-seed-walk") { try? await DebugSeed.seedWalk(health) }
            if DebugSeed.autoRequested {
                do { try await DebugSeed.seedAuto(health) } catch { status = "Seed failed: \(error.localizedDescription)" }
            }
        }
        #endif
        let types: [HKWorkoutActivityType] = [.pickleball, .basketball, .soccer, .running]
        // plain-Start games: type "Other" with Heat's tag (other apps' "Other" workouts stay out)
        let auto = NSCompoundPredicate(andPredicateWithSubpredicates: [
            HKQuery.predicateForWorkouts(with: .other), HKQuery.predicateForObjects(withMetadataKey: SportGuess.metadataKey)])
        let predicate = NSCompoundPredicate(orPredicateWithSubpredicates: types.map { HKQuery.predicateForWorkouts(with: $0) } + [auto])
        let descriptor = HKSampleQueryDescriptor(predicates: [.workout(predicate)],
                                                 sortDescriptors: [SortDescriptor(\.startDate, order: .reverse)],
                                                 limit: 500)
        do {
            let workouts = try await descriptor.result(for: health)
            games = workouts.compactMap { w in
                var g: Game
                if let s = Self.sport(of: w.workoutActivityType) {
                    g = Game(workout: w, sport: s)
                } else if w.workoutActivityType == .other {
                    g = Game(workout: w, sport: nil, basis: .guessed)
                } else { return nil }
                // the user's correction wins over both the watch choice and the guess
                if let e = SportMemory.entry(w.uuid), e.basis == .corrected || g.basis != .chosen {
                    g.sport = e.sport; g.basis = e.basis; g.reason = e.reason
                }
                return g
            }
            status = nil
            if let l = live, games.contains(where: { $0.start >= l.since.addingTimeInterval(-120) })
                || Date().timeIntervalSince(l.since) > 4 * 3600 { live = nil }
            await resolveAutoGames()
        } catch {
            status = "Could not read workouts: \(error.localizedDescription)"
        }
    }

    /// Plain-Start games not yet resolved: read each route once and guess (a confirmed place first).
    func resolveAutoGames() async {
        for g in games where g.auto && SportMemory.entry(g.id) == nil {
            guard let fixes = try? await fixes(for: g) else { continue }
            let e = SportMemory.resolve(g.id, fixes: fixes)
            if let i = games.firstIndex(where: { $0.id == g.id }) {
                games[i].sport = e.sport; games[i].basis = e.basis; games[i].reason = e.reason
            }
        }
    }

    /// The user chose the sport on the game page.
    func setSport(_ sport: Sport, for game: Game, place: (lat: Double, lon: Double)?) {
        SportMemory.correct(game.id, sport: sport, at: place)
        if let i = games.firstIndex(where: { $0.id == game.id }) {
            games[i].sport = sport; games[i].basis = .corrected; games[i].reason = place == nil ? nil : "place"
        }
    }

    /// All GPS fixes of the workout's routes (a workout can have more than one route).
    func fixes(for game: Game) async throws -> [Fix] {
        try await routes(of: game.workout).joined().map {
            Fix(t: $0.timestamp.timeIntervalSince1970, lat: $0.coordinate.latitude, lon: $0.coordinate.longitude,
                accuracy: $0.horizontalAccuracy, speed: $0.speed)
        }.sorted { $0.t < $1.t }
    }

    /// The workout's routes as Apple Health has them.
    func routes(of workout: HKWorkout) async throws -> [[CLLocation]] {
        let query = HKAnchoredObjectQueryDescriptor(predicates: [.workoutRoute(HKQuery.predicateForObjects(from: workout))], anchor: nil)
        var out: [[CLLocation]] = []
        for route in try await query.result(for: health).addedSamples { out.append(try await locations(of: route)) }
        return out
    }

    private func locations(of route: HKWorkoutRoute) async throws -> [CLLocation] {
        try await withCheckedThrowingContinuation { cont in
            var all: [CLLocation] = []
            let q = HKWorkoutRouteQuery(route: route) { _, batch, done, error in
                if let error { cont.resume(throwing: error); return }
                all += batch ?? []
                if done { cont.resume(returning: all) }
            }
            health.execute(q)
        }
    }

    /// Heart rate in the game, from every source (the watch, and the strap if its app writes to Apple Health).
    func heart(for game: Game) async throws -> [HeartSample] {
        let p = HKQuery.predicateForSamples(withStart: game.start, end: game.end)
        let d = HKSampleQueryDescriptor(predicates: [.quantitySample(type: HKQuantityType(.heartRate), predicate: p)],
                                        sortDescriptors: [SortDescriptor(\.startDate)])
        let unit = HKUnit.count().unitDivided(by: .minute())
        return try await d.result(for: health).map {
            HeartSample(t: $0.startDate.timeIntervalSince1970, bpm: $0.quantity.doubleValue(for: unit))
        }
    }
}


/// Resumes a continuation only the first time; later calls do nothing.
final class ResumeOnce: @unchecked Sendable {
    private let lock = NSLock()
    private var done = false
    func resume(_ c: CheckedContinuation<String, Never>, _ value: String) {
        lock.lock(); defer { lock.unlock() }
        guard !done else { return }
        done = true
        c.resume(returning: value)
    }
}
