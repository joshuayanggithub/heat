import Foundation
import HealthKit
import HeatCore

/// A workout from Apple Health that is not a game with a field: a walk, a ride, strength, stretching and so on.
struct OtherWorkout: Identifiable, Hashable {
    let workout: HKWorkout
    var id: UUID { workout.uuid }
    var start: Date { workout.startDate }
    var end: Date { workout.endDate }
    var name: String { ActivityNames.name(workout.workoutActivityType) }
    var symbol: String { ActivityNames.symbol(workout.workoutActivityType) }
    var source: String { workout.sourceRevision.source.name }
    var kind: TrainingKind { ActivityNames.kind(workout.workoutActivityType) }
    /// The strength session of Heat that this workout stands for.
    var strengthSession: UUID? { (workout.metadata?[StrengthStore.sessionKey] as? String).flatMap(UUID.init(uuidString:)) }
    var meters: Double? {
        [HKQuantityTypeIdentifier.distanceWalkingRunning, .distanceCycling, .distanceSwimming]
            .compactMap { workout.statistics(for: HKQuantityType($0))?.sumQuantity()?.doubleValue(for: .meter()) }
            .first { $0 > 0 }
    }
    var kcal: Double? { workout.statistics(for: HKQuantityType(.activeEnergyBurned))?.sumQuantity()?.doubleValue(for: .kilocalorie()) }
}

enum ActivityNames {
    static func kind(_ t: HKWorkoutActivityType) -> TrainingKind {
        switch t {
        case .traditionalStrengthTraining, .functionalStrengthTraining, .coreTraining: return .strength
        case .flexibility, .yoga, .pilates, .taiChi, .mindAndBody, .cooldown, .preparationAndRecovery: return .mobility
        default: return .aerobic
        }
    }
    /// For a workout without heart rate only.
    static func usuallyHard(_ t: HKWorkoutActivityType) -> Bool {
        switch t {
        case .running, .soccer, .basketball, .highIntensityIntervalTraining, .rowing, .stairClimbing, .stairs, .jumpRope,
             .boxing, .kickboxing, .martialArts, .squash, .racquetball, .handball, .hockey, .rugby, .lacrosse, .americanFootball: return true
        default: return false
        }
    }
    static func name(_ t: HKWorkoutActivityType) -> String { info(t).0 }
    static func symbol(_ t: HKWorkoutActivityType) -> String { info(t).1 }
    private static func info(_ t: HKWorkoutActivityType) -> (String, String) {
        switch t {
        case .running: return ("Run", "figure.run")
        case .walking: return ("Walk", "figure.walk")
        case .hiking: return ("Hike", "figure.hiking")
        case .cycling: return ("Cycling", "figure.outdoor.cycle")
        case .swimming: return ("Swim", "figure.pool.swim")
        case .rowing: return ("Rowing", "figure.rower")
        case .elliptical: return ("Elliptical", "figure.elliptical")
        case .stairClimbing, .stairs: return ("Stairs", "figure.stair.stepper")
        case .highIntensityIntervalTraining: return ("Interval training", "figure.highintensity.intervaltraining")
        case .mixedCardio: return ("Mixed cardio", "figure.mixed.cardio")
        case .jumpRope: return ("Jump rope", "figure.jumprope")
        case .tennis: return ("Tennis", "figure.tennis")
        case .tableTennis: return ("Table tennis", "figure.table.tennis")
        case .badminton: return ("Badminton", "figure.badminton")
        case .squash: return ("Squash", "figure.squash")
        case .racquetball: return ("Racquetball", "figure.racquetball")
        case .volleyball: return ("Volleyball", "figure.volleyball")
        case .baseball: return ("Baseball", "figure.baseball")
        case .golf: return ("Golf", "figure.golf")
        case .traditionalStrengthTraining: return ("Strength", "figure.strengthtraining.traditional")
        case .functionalStrengthTraining: return ("Functional strength", "figure.strengthtraining.functional")
        case .coreTraining: return ("Core", "figure.core.training")
        case .flexibility: return ("Stretching", "figure.flexibility")
        case .yoga: return ("Yoga", "figure.yoga")
        case .pilates: return ("Pilates", "figure.pilates")
        case .taiChi: return ("Tai chi", "figure.taichi")
        case .cooldown: return ("Cooldown", "figure.cooldown")
        case .dance, .cardioDance, .socialDance: return ("Dance", "figure.dance")
        case .climbing: return ("Climbing", "figure.climbing")
        case .martialArts, .boxing, .kickboxing: return ("Martial arts", "figure.martial.arts")
        case .downhillSkiing, .crossCountrySkiing, .snowSports: return ("Skiing", "figure.skiing.downhill")
        default: return ("Workout", "figure.mixed.cardio")
        }
    }
}

/// The other workouts of the Activities list, and the numbers of the Week tab. All of it comes from Apple Health
/// and from Heat's own logs on this phone.
@MainActor
final class ActivityStore: ObservableObject {
    @Published var others: [OtherWorkout] = []
    @Published var week: WeekSummary?
    @Published var history: [(start: Date, summary: WeekSummary)] = []
    @Published var error: String?
    /// 0 = this week, −1 = the week before.
    @Published var weekOffset = 0
    @Published var targets: WeekTargets { didSet { UserDefaults.standard.set(try? JSONEncoder().encode(targets), forKey: "weekTargets") } }
    /// The user's own value; nil = estimated from the age in Apple Health.
    @Published var ownMaxHeart: Double? { didSet { UserDefaults.standard.set(ownMaxHeart, forKey: "maxHeartRate") } }
    let health = HKHealthStore()

    /// Types with their own list (GameStore).
    static let gameTypes: Set<HKWorkoutActivityType> = [.pickleball, .basketball, .soccer, .running]
    static let readTypes: Set<HKObjectType> = [HKQuantityType(.stepCount), HKQuantityType(.distanceWalkingRunning),
        HKQuantityType(.distanceCycling), HKQuantityType(.distanceSwimming), HKQuantityType(.activeEnergyBurned),
        HKCharacteristicType(.dateOfBirth)]

    init() {
        targets = UserDefaults.standard.data(forKey: "weekTargets").flatMap { try? JSONDecoder().decode(WeekTargets.self, from: $0) } ?? WeekTargets()
        ownMaxHeart = UserDefaults.standard.object(forKey: "maxHeartRate") as? Double
    }

    /// (value, where it comes from)
    var maxHeart: (bpm: Double, basis: String) {
        if let m = ownMaxHeart { return (m, "set by you") }
        if let c = try? health.dateOfBirthComponents(), let born = Calendar.current.date(from: c) {
            let age = Date().timeIntervalSince(born) / (365.25 * 86_400)
            if age > 5, age < 110 { return (HeartZones.estimatedMax(age: age).rounded(), "estimated from your age") }
        }
        return (190, "a general value; set your own")
    }

    func weekInterval(_ offset: Int) -> DateInterval {
        let c = Calendar.current
        let day = c.date(byAdding: .weekOfYear, value: offset, to: Date())!
        return c.dateInterval(of: .weekOfYear, for: day)!
    }

    func loadOthers() async {
        guard HKHealthStore.isHealthDataAvailable() else { return }
        do {
            let all = try await HKSampleQueryDescriptor(predicates: [.workout()], sortDescriptors: [SortDescriptor(\.startDate, order: .reverse)],
                                                        limit: 1000).result(for: health)
            others = all.filter { w in
                !Self.gameTypes.contains(w.workoutActivityType)
                    && !(w.workoutActivityType == .other && w.metadata?[SportGuess.metadataKey] != nil)
            }.map(OtherWorkout.init)
            error = nil
        } catch { self.error = "Could not read workouts: \(error.localizedDescription)" }
    }

    /// `local`: sessions of Heat that are not in Apple Health. `strava`: activities that are only in Strava.
    func loadWeek(local: [WeekWorkout], strava: [StravaActivity]) async {
        guard HKHealthStore.isHealthDataAvailable() else { return }
        let offset = weekOffset
        let first = weekInterval(offset - 7).start, last = weekInterval(offset).end
        let span = HKQuery.predicateForSamples(withStart: first, end: last, options: .strictStartDate)
        do {
            let workouts = try await HKSampleQueryDescriptor(predicates: [.workout(span)], sortDescriptors: [SortDescriptor(\.startDate)])
                .result(for: health)
            let zones = HeartZones(maxBPM: maxHeart.bpm)
            var rows = local
            for w in workouts {
                let kind = ActivityNames.kind(w.workoutActivityType)
                var row = WeekWorkout(id: w.uuid.uuidString, start: w.startDate, end: w.endDate, kind: kind,
                                      usuallyHard: ActivityNames.usuallyHard(w.workoutActivityType))
                if kind == .aerobic {
                    let m = zones.aerobicMinutes(try await heart(w.startDate, w.endDate), end: w.endDate.timeIntervalSince1970)
                    if m.covered > 0.5 * row.minutes { row.easyMinutes = m.easy; row.hardMinutes = m.hard }
                }
                rows.append(row)
            }
            rows += strava.map { WeekWorkout(id: "strava-\($0.id)", start: $0.start, end: $0.end, kind: .aerobic, usuallyHard: $0.kind == .run) }
            let steps = (try? await steps(from: first, to: last)) ?? [:]
            guard offset == weekOffset else { return }           // the user chose another week in the meantime
            history = (0..<8).reversed().map { back in
                let i = weekInterval(offset - back)
                return (i.start, WeekMath.summary(rows, steps: steps, in: i))
            }
            week = history.last?.summary
            error = nil
        } catch { self.error = "Could not read Apple Health: \(error.localizedDescription)" }
    }

    func heart(_ start: Date, _ end: Date) async throws -> [HeartSample] {
        let unit = HKUnit.count().unitDivided(by: .minute())
        return try await HKSampleQueryDescriptor(
            predicates: [.quantitySample(type: HKQuantityType(.heartRate), predicate: HKQuery.predicateForSamples(withStart: start, end: end))],
            sortDescriptors: [SortDescriptor(\.startDate)]).result(for: health)
            .map { HeartSample(t: $0.startDate.timeIntervalSince1970, bpm: $0.quantity.doubleValue(for: unit)) }
    }

    /// Steps for each day. Apple Health removes double counting between the phone and the watch.
    private func steps(from: Date, to: Date) async throws -> [Date: Double] {
        let q = HKStatisticsCollectionQueryDescriptor(
            predicate: .quantitySample(type: HKQuantityType(.stepCount), predicate: HKQuery.predicateForSamples(withStart: from, end: to)),
            options: .cumulativeSum, anchorDate: Calendar.current.startOfDay(for: from), intervalComponents: DateComponents(day: 1))
        var out: [Date: Double] = [:]
        try await q.result(for: health).enumerateStatistics(from: from, to: min(to, Date())) { s, _ in
            if let v = s.sumQuantity()?.doubleValue(for: .count()) { out[s.startDate] = v }
        }
        return out
    }
}
