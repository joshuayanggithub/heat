import Foundation

// Strength training: what is logged (sessions, exercises, sets) and the numbers made from it
// (volume, estimated one-repetition maximum, records, trend, weekly sets per muscle).
// Weights are stored in kilograms; the unit is only for entry and display.

/// Unit for entry and display. Pounds by default.
public enum WeightUnit: String, Codable, Sendable, CaseIterable, Identifiable {
    case lb, kg
    public static let kgPerLb = 0.45359237
    public var id: String { rawValue }
    public func fromKg(_ kg: Double) -> Double { self == .kg ? kg : kg / Self.kgPerLb }
    public func toKg(_ value: Double) -> Double { self == .kg ? value : value * Self.kgPerLb }
    /// "135", "137.5", "61.2": one decimal at most, no ".0".
    public func number(kg: Double) -> String {
        let v = (fromKg(kg) * 10).rounded() / 10
        return v == v.rounded() ? String(Int(v)) : String(format: "%.1f", v)
    }
    /// "135 lb", "61.2 kg"
    public func text(kg: Double) -> String { "\(number(kg: kg)) \(rawValue)" }
}

public enum Muscle: String, Codable, Sendable, CaseIterable, Identifiable {
    case chest, lats, upperBack, lowerBack, frontDelts, sideDelts, rearDelts, biceps, triceps, forearms
    case abs, obliques, glutes, quads, hamstrings, adductors, abductors, calves, shins
    case traps, rotatorCuff, subscapularis
    public var id: String { rawValue }
    public var title: String {
        switch self {
        case .chest: return "Chest"
        case .lats: return "Lats"
        case .upperBack: return "Upper back"
        case .lowerBack: return "Lower back"
        case .frontDelts: return "Front shoulders"
        case .sideDelts: return "Side shoulders"
        case .rearDelts: return "Rear shoulders"
        case .biceps: return "Biceps"
        case .triceps: return "Triceps"
        case .forearms: return "Forearms and grip"
        case .abs: return "Abs"
        case .obliques: return "Obliques"
        case .glutes: return "Glutes"
        case .quads: return "Quadriceps"
        case .hamstrings: return "Hamstrings"
        case .adductors: return "Inner thigh"
        case .abductors: return "Outer hip"
        case .calves: return "Calves"
        case .shins: return "Shins"
        case .traps: return "Traps"
        case .rotatorCuff: return "Back rotator cuff"
        case .subscapularis: return "Front rotator cuff"
        }
    }
}

/// The sections of the exercise library.
public enum ExerciseGroup: String, Codable, Sendable, CaseIterable, Identifiable {
    case chest, back, shoulders, arms, quadsGlutes, hamstringsHips, calvesShins, core, power
    public var id: String { rawValue }
    public var title: String {
        switch self {
        case .chest: return "Chest"
        case .back: return "Back"
        case .shoulders: return "Shoulders"
        case .arms: return "Arms"
        case .quadsGlutes: return "Quadriceps and glutes"
        case .hamstringsHips: return "Hamstrings, glutes and hips"
        case .calvesShins: return "Calves and shins"
        case .core: return "Core"
        case .power: return "Power"
        }
    }
}

public enum Equipment: String, Codable, Sendable, CaseIterable, Identifiable {
    case barbell, dumbbell, kettlebell, machine, cable, smithMachine, bodyweight, medicineBall
    public var id: String { rawValue }
    public var title: String {
        switch self {
        case .barbell: return "Barbell"
        case .dumbbell: return "Dumbbell"
        case .kettlebell: return "Kettlebell"
        case .machine: return "Machine"
        case .cable: return "Cable"
        case .smithMachine: return "Smith machine"
        case .bodyweight: return "Body weight"
        case .medicineBall: return "Medicine ball"
        }
    }
}

/// What one set of an exercise records.
public enum SetMeasure: String, Codable, Sendable {
    /// Weight and repetitions. For dumbbells the weight is that of one dumbbell.
    case weightReps
    /// Repetitions; weight is optional added load (a belt or a vest).
    case bodyweightReps
    /// Repetitions; weight is the help from the machine, so less is better.
    case assistedReps
    /// Seconds held or carried; weight is optional.
    case timed
}

public struct Exercise: Identifiable, Hashable, Codable, Sendable {
    public var id: String
    public var name: String
    public var group: ExerciseGroup
    public var equipment: Equipment
    public var primary: [Muscle]
    public var secondary: [Muscle]
    public var measure: SetMeasure
    /// One side at a time: a set is logged once and is done on each side.
    public var unilateral: Bool

    public init(id: String, name: String, group: ExerciseGroup, equipment: Equipment, primary: [Muscle],
                secondary: [Muscle] = [], measure: SetMeasure = .weightReps, unilateral: Bool = false) {
        self.id = id; self.name = name; self.group = group; self.equipment = equipment
        self.primary = primary; self.secondary = secondary; self.measure = measure; self.unilateral = unilateral
    }
}

public struct SetEntry: Identifiable, Hashable, Codable, Sendable {
    public var id: UUID
    public var reps: Int
    public var weightKg: Double?
    public var seconds: Double?
    /// Effort, 1 to 10 (10 = no more repetitions possible). Optional.
    public var effort: Double?
    /// Warm-up sets are kept but do not count in volume, records or weekly sets.
    public var warmup: Bool
    public var at: Date?

    public init(id: UUID = UUID(), reps: Int = 0, weightKg: Double? = nil, seconds: Double? = nil,
                effort: Double? = nil, warmup: Bool = false, at: Date? = nil) {
        self.id = id; self.reps = reps; self.weightKg = weightKg; self.seconds = seconds
        self.effort = effort; self.warmup = warmup; self.at = at
    }
}

public struct LoggedExercise: Identifiable, Hashable, Codable, Sendable {
    public var id: UUID
    public var exerciseID: String
    public var sets: [SetEntry]
    public var note: String?
    public init(id: UUID = UUID(), exerciseID: String, sets: [SetEntry] = [], note: String? = nil) {
        self.id = id; self.exerciseID = exerciseID; self.sets = sets; self.note = note
    }
    public var workSets: [SetEntry] { sets.filter { !$0.warmup } }
}

public struct StrengthSession: Identifiable, Hashable, Codable, Sendable {
    public var id: UUID
    public var title: String
    public var start: Date
    /// nil while the session is in progress.
    public var end: Date?
    public var items: [LoggedExercise]
    /// The Apple Health workout of this session (made by the watch, or by the iPhone when there is no watch).
    /// One session has one workout, so that Apple Health does not count it twice.
    public var workoutID: UUID?
    public var note: String?
    /// Sets and exercises that the user removed. The other device can still have them, so they must not come back in a merge.
    public var removed: [UUID]?
    /// Ids of sessions of the other device that were joined into this one.
    public var mergedIDs: [UUID]?

    public init(id: UUID = UUID(), title: String = "Strength", start: Date, end: Date? = nil,
                items: [LoggedExercise] = [], workoutID: UUID? = nil, note: String? = nil) {
        self.id = id; self.title = title; self.start = start; self.end = end
        self.items = items; self.workoutID = workoutID; self.note = note
    }
    public var minutes: Double { ((end ?? start).timeIntervalSince(start) / 60).rounded() }
    public var workSetCount: Int { items.reduce(0) { $0 + $1.workSets.count } }
    /// The time of the last set, or the start.
    public var lastActivity: Date { max(start, items.flatMap(\.sets).compactMap(\.at).max() ?? start) }
    public func isStale(now: Date) -> Bool { now.timeIntervalSince(lastActivity) > 3 * 3600 }

    /// Joins the sets of the same workout from the other device. The same set is not added two times.
    public mutating func merge(_ o: StrengthSession) {
        let gone = Set((removed ?? []) + (o.removed ?? []))
        for item in o.items {
            if let i = items.firstIndex(where: { $0.exerciseID == item.exerciseID }) {
                let have = Set(items[i].sets.map(\.id)), new = item.sets.filter { !have.contains($0.id) }
                if !new.isEmpty { items[i].sets = (items[i].sets + new).sorted { ($0.at ?? .distantPast) < ($1.at ?? .distantPast) } }
            } else if !item.sets.isEmpty || !gone.contains(item.id) { items.append(item) }
        }
        if !gone.isEmpty {
            for i in items.indices { items[i].sets.removeAll { gone.contains($0.id) } }
            items.removeAll { gone.contains($0.id) && $0.sets.isEmpty }       // a set that was logged later on the other device stays
            removed = Array(gone).sorted { $0.uuidString < $1.uuidString }
        }
        start = min(start, o.start)
        if let a = end, let b = o.end { end = max(a, b) }
    }
}

/// One exercise on one day: the numbers that the graphs and records use.
public struct ExerciseDay: Equatable, Sendable {
    public var date: Date
    public var sessionID: UUID
    public var workSets: Int
    /// Heaviest working set, kg.
    public var topWeightKg: Double?
    public var topWeightReps: Int?
    /// Best estimated one-repetition maximum of the day, kg.
    public var bestMaxKg: Double?
    /// The same estimate with repetitions above 12 counted as 12. Every weighted day has it, so days with many and with few
    /// repetitions can be compared in the trend.
    public var trendMaxKg: Double?
    /// Sum of weight × repetitions of the working sets, kg.
    public var volumeKg: Double
    public var mostReps: Int
    public var longestHold: Double?
    public var leastAssistKg: Double?
}

public enum RecordKind: String, Sendable, CaseIterable {
    case heaviestWeight, estimatedMax, dayVolume, mostReps, longestHold, leastAssistance
    public var title: String {
        switch self {
        case .heaviestWeight: return "Heaviest weight"
        case .estimatedMax: return "Best estimated maximum"
        case .dayVolume: return "Most volume in a session"
        case .mostReps: return "Most repetitions in a set"
        case .longestHold: return "Longest hold"
        case .leastAssistance: return "Least assistance"
        }
    }
    var lowerIsBetter: Bool { self == .leastAssistance }
}

public struct StrengthRecord: Equatable, Sendable {
    public var kind: RecordKind
    /// kg, repetitions or seconds, by kind.
    public var value: Double
    public var date: Date
}

public struct StrengthTrend: Equatable, Sendable {
    public enum Direction: String, Sendable { case up, flat, down, tooLittleData }
    public var direction: Direction
    /// Recent mean ÷ earlier mean − 1 (0.05 = 5% better). 0 when there is too little data.
    public var change: Double
    public var recentSessions: Int
    public var earlierSessions: Int
}

public enum StrengthMath {
    /// Estimated one-repetition maximum (Epley): weight × (1 + repetitions ÷ 30); one repetition is the weight itself.
    /// nil above 12 repetitions, where the estimate is not reliable, and for sets without weight.
    public static func estimatedMax(weightKg: Double, reps: Int) -> Double? {
        guard weightKg > 0, (1...12).contains(reps) else { return nil }
        return reps == 1 ? weightKg : weightKg * (1 + Double(reps) / 30)
    }

    /// Weight × repetitions of the working sets, kg.
    public static func volume(_ sets: [SetEntry]) -> Double {
        sets.filter { !$0.warmup }.reduce(0) { $0 + ($1.weightKg ?? 0) * Double($1.reps) }
    }

    /// The numbers of one logged exercise. nil when it has no working set.
    public static func day(_ item: LoggedExercise, in session: StrengthSession) -> ExerciseDay? {
        let work = item.workSets.filter { $0.reps > 0 || ($0.seconds ?? 0) > 0 }
        guard !work.isEmpty else { return nil }
        let weighted = work.filter { ($0.weightKg ?? 0) > 0 }
        // heaviest set; with the same weight, the one with more repetitions
        let top = weighted.max { ($0.weightKg!, $0.reps) < ($1.weightKg!, $1.reps) }
        return ExerciseDay(
            date: session.start, sessionID: session.id, workSets: work.count,
            topWeightKg: top?.weightKg, topWeightReps: top?.reps,
            bestMaxKg: weighted.compactMap { estimatedMax(weightKg: $0.weightKg!, reps: $0.reps) }.max(),
            trendMaxKg: weighted.compactMap { estimatedMax(weightKg: $0.weightKg!, reps: min(12, max(1, $0.reps))) }.max(),
            volumeKg: volume(work), mostReps: work.map(\.reps).max() ?? 0,
            longestHold: work.compactMap(\.seconds).max(),
            leastAssistKg: work.map { $0.weightKg ?? 0 }.min())
    }

    /// All days of one exercise, oldest first.
    public static func history(of exerciseID: String, in sessions: [StrengthSession]) -> [ExerciseDay] {
        sessions.sorted { $0.start < $1.start }.flatMap { s in
            s.items.filter { $0.exerciseID == exerciseID }.compactMap { day($0, in: s) }
        }
    }

    /// One working set with its place in time, for the weight and repetition graphs.
    public struct SetPoint: Identifiable, Equatable, Sendable {
        public var id: UUID
        public var date: Date
        public var sessionID: UUID
        /// 1 for the first working set of the exercise in that session.
        public var number: Int
        public var reps: Int
        public var weightKg: Double?
        public var seconds: Double?
        /// The heaviest working set of the session (with the same weight, the one with more repetitions).
        public var isTop: Bool
    }

    /// Every working set of one exercise, oldest session first, in the order of the session.
    public static func setPoints(of exerciseID: String, in sessions: [StrengthSession], measure: SetMeasure = .weightReps) -> [SetPoint] {
        let sign: Double = measure == .assistedReps ? -1 : 1          // with a machine that helps, the least help is the top set
        return sessions.sorted { $0.start < $1.start }.flatMap { s -> [SetPoint] in
            let work = s.items.filter { $0.exerciseID == exerciseID }.flatMap(\.workSets)
                .filter { $0.reps > 0 || ($0.seconds ?? 0) > 0 }
            let help = measure == .assistedReps                       // no weight = no help = the best set
            let top = work.filter { help || ($0.weightKg ?? 0) > 0 }.max { (sign * ($0.weightKg ?? 0), $0.reps) < (sign * ($1.weightKg ?? 0), $1.reps) }?.id
            return work.enumerated().map { n, set in
                SetPoint(id: set.id, date: s.start, sessionID: s.id, number: n + 1, reps: set.reps,
                         weightKg: help ? set.weightKg ?? 0 : set.weightKg, seconds: set.seconds, isTop: set.id == top)
            }
        }
    }

    /// The record kinds that make sense for a kind of set.
    public static func recordKinds(for measure: SetMeasure) -> [RecordKind] {
        switch measure {
        case .weightReps: return [.heaviestWeight, .estimatedMax, .dayVolume]
        case .bodyweightReps: return [.mostReps, .heaviestWeight]
        case .assistedReps: return [.mostReps, .leastAssistance]
        case .timed: return [.longestHold, .heaviestWeight]
        }
    }

    static func value(_ kind: RecordKind, of day: ExerciseDay) -> Double? {
        switch kind {
        case .heaviestWeight: return day.topWeightKg
        case .estimatedMax: return day.bestMaxKg
        case .dayVolume: return day.volumeKg > 0 ? day.volumeKg : nil
        case .mostReps: return day.mostReps > 0 ? Double(day.mostReps) : nil
        case .longestHold: return day.longestHold
        case .leastAssistance: return day.leastAssistKg
        }
    }

    /// Best value of each kind. The first day with that value keeps the record.
    public static func records(_ history: [ExerciseDay], measure: SetMeasure) -> [StrengthRecord] {
        recordKinds(for: measure).compactMap { kind in
            var best: StrengthRecord?
            for d in history {
                guard let v = value(kind, of: d) else { continue }
                if best == nil || (kind.lowerIsBetter ? v < best!.value : v > best!.value) {
                    best = StrengthRecord(kind: kind, value: v, date: d.date)
                }
            }
            return best
        }
    }

    /// Records that `day` sets against the days before it. Empty for the first day of an exercise:
    /// a first session has nothing to beat.
    public static func newRecords(_ day: ExerciseDay, earlier: [ExerciseDay], measure: SetMeasure) -> [StrengthRecord] {
        guard !earlier.isEmpty else { return [] }
        let old = records(earlier, measure: measure)
        return recordKinds(for: measure).compactMap { kind in
            guard let v = value(kind, of: day) else { return nil }
            guard let before = old.first(where: { $0.kind == kind })?.value else {
                return StrengthRecord(kind: kind, value: v, date: day.date)
            }
            return (kind.lowerIsBetter ? v < before : v > before) ? StrengthRecord(kind: kind, value: v, date: day.date) : nil
        }
    }

    /// The number that shows progress for a kind of set.
    public static func progressValue(_ day: ExerciseDay, measure: SetMeasure) -> Double? {
        switch measure {
        case .weightReps: return day.trendMaxKg
        case .bodyweightReps, .assistedReps: return day.mostReps > 0 ? Double(day.mostReps) : nil
        case .timed: return day.longestHold
        }
    }

    /// Stronger or not: the mean of the last `windowDays` against the mean of the `windowDays` before.
    /// Needs 2 sessions in each window. A change under 2.5% is "flat": day-to-day strength varies by about that much.
    public static func trend(_ history: [ExerciseDay], measure: SetMeasure, now: Date, windowDays: Double = 28) -> StrengthTrend {
        let w = windowDays * 86_400
        func values(_ from: Double, _ to: Double) -> [Double] {
            history.filter { let age = now.timeIntervalSince($0.date); return age >= from && age < to }
                .compactMap { progressValue($0, measure: measure) }
        }
        let recent = values(0, w), earlier = values(w, 2 * w)
        guard recent.count >= 2, earlier.count >= 2 else {
            return StrengthTrend(direction: .tooLittleData, change: 0, recentSessions: recent.count, earlierSessions: earlier.count)
        }
        let a = recent.reduce(0, +) / Double(recent.count), b = earlier.reduce(0, +) / Double(earlier.count)
        let change = b > 0 ? a / b - 1 : 0
        return StrengthTrend(direction: change >= 0.025 ? .up : change <= -0.025 ? .down : .flat, change: change,
                             recentSessions: recent.count, earlierSessions: earlier.count)
    }

    /// Working sets per muscle in an interval: 1 for a primary muscle, 0.5 for a secondary one.
    public static func hardSets(in sessions: [StrengthSession], during interval: DateInterval,
                                exercise: (String) -> Exercise?) -> [Muscle: Double] {
        var out: [Muscle: Double] = [:]
        for s in sessions where interval.contains(s.start) {
            for item in s.items {
                guard let e = exercise(item.exerciseID) else { continue }
                let n = Double(item.workSets.filter { $0.reps > 0 || ($0.seconds ?? 0) > 0 }.count)
                guard n > 0 else { continue }
                for m in e.primary { out[m, default: 0] += n }
                for m in e.secondary where !e.primary.contains(m) { out[m, default: 0] += n / 2 }
            }
        }
        return out
    }

    /// What was done the last time: the newest logged entry of this exercise before `date`.
    public static func lastTime(_ exerciseID: String, in sessions: [StrengthSession], before date: Date) -> LoggedExercise? {
        sessions.filter { $0.start < date }.sorted { $0.start > $1.start }
            .lazy.compactMap { $0.items.first { $0.exerciseID == exerciseID && !$0.sets.isEmpty } }.first
    }

    /// Minutes of strength training in an interval (for the Week view).
    public static func minutes(in sessions: [StrengthSession], during interval: DateInterval) -> Double {
        sessions.filter { interval.contains($0.start) }.reduce(0) { $0 + $1.minutes }
    }
}
