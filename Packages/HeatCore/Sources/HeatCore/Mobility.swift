import Foundation

// Mobility: stretches, mobility drills, balance work and the moving warm-up for soccer.
// The data model, the user's log (sessions, own routines, rehab list, measurements) and the numbers
// made from it (the guided timeline, days each week, minutes for each body area, the knee pain trend).
// The app does not choose rehab exercises for an injury and does not diagnose. Rehab items come from the
// user's clinician and the user types them in.

/// The sections of the Mobility tab. Hip and ankle come first: field and court sports need them most.
public enum BodyArea: String, Codable, Sendable, CaseIterable, Identifiable {
    case hip, ankle, knee, hamstring, groin, calf, back, shoulder, wholeBody, balance
    public var id: String { rawValue }
    public var title: String {
        switch self {
        case .hip: return "Hip"
        case .ankle: return "Ankle"
        case .knee: return "Knee"
        case .hamstring: return "Hamstring"
        case .groin: return "Groin"
        case .calf: return "Calf"
        case .back: return "Back"
        case .shoulder: return "Shoulder and chest"
        case .wholeBody: return "Whole body"
        case .balance: return "Balance"
        }
    }
}

/// How a move is done and counted.
public enum MobilityKind: String, Codable, Sendable {
    /// One position, held still for a time (static stretch, balance hold).
    case hold
    /// Slow, controlled repetitions in place.
    case repetitions
    /// A moving drill, mostly with travel (high knees, skips). Counted in seconds or repetitions.
    case drill
}

/// When a move fits best.
public enum MobilityTiming: String, Codable, Sendable {
    /// Moving warm-up before a game or training. No long static holds.
    case beforeSport
    /// Slow stretches after the game, or later in the day.
    case afterSport
    case anytime
    public var title: String {
        switch self {
        case .beforeSport: return "Before sport"
        case .afterSport: return "After sport"
        case .anytime: return "Any time"
        }
    }
}

/// One stretch, mobility drill or balance exercise, with the text of its "How to do it" page.
public struct MobilityMove: Identifiable, Hashable, Codable, Sendable {
    public var id: String
    public var name: String
    /// The body areas, the main one first. The Mobility tab lists a move under each of them.
    public var areas: [BodyArea]
    /// The muscles that get longer.
    public var stretched: [Muscle]
    /// The muscles that work to make or control the movement.
    public var worked: [Muscle]
    public var kind: MobilityKind
    /// Seconds for each set (holds and timed drills). Nil if the set is counted in repetitions.
    public var seconds: Int?
    /// Repetitions for each set. Nil if the set is counted in seconds.
    public var reps: Int?
    public var sets: Int
    /// Done on the left side and then on the right side. The seconds or repetitions are for each side.
    public var perSide: Bool
    public var timing: MobilityTiming
    /// Seconds that one repetition takes, for the timeline and the total time.
    public var secondsPerRep: Double
    public var steps: [String]
    /// Each mistake with its correction.
    public var mistakes: [String]
    /// What to feel and think of.
    public var tips: [String]

    public init(id: String, name: String, areas: [BodyArea], stretched: [Muscle], worked: [Muscle] = [],
                kind: MobilityKind, seconds: Int? = nil, reps: Int? = nil, sets: Int = 1, perSide: Bool = false,
                timing: MobilityTiming, secondsPerRep: Double = 3,
                steps: [String], mistakes: [String], tips: [String]) {
        self.id = id; self.name = name; self.areas = areas; self.stretched = stretched; self.worked = worked
        self.kind = kind; self.seconds = seconds; self.reps = reps; self.sets = sets; self.perSide = perSide
        self.timing = timing; self.secondsPerRep = secondsPerRep
        self.steps = steps; self.mistakes = mistakes; self.tips = tips
    }

    /// "30 s each side × 2", "10 each side", "20 s × 2"
    public var doseText: String {
        let amount = seconds.map { "\($0) s" } ?? "\(reps ?? 0)"
        let side = perSide ? " each side" : ""
        return sets > 1 ? "\(amount)\(side) × \(sets)" : "\(amount)\(side)"
    }
}

/// One move in a routine. Nil values use the values of the move.
public struct RoutineStep: Hashable, Codable, Sendable {
    public var moveID: String
    public var seconds: Int?
    public var reps: Int?
    public var sets: Int?

    public init(_ moveID: String, seconds: Int? = nil, reps: Int? = nil, sets: Int? = nil) {
        self.moveID = moveID; self.seconds = seconds; self.reps = reps; self.sets = sets
    }
}

/// An ordered list of moves. The app has built-in routines; the user can make and change their own.
public struct MobilityRoutine: Identifiable, Hashable, Codable, Sendable {
    public var id: String
    public var name: String
    /// One or two sentences that say what the routine is for.
    public var summary: String
    public var steps: [RoutineStep]

    public init(id: String = UUID().uuidString, name: String, summary: String = "", steps: [RoutineStep]) {
        self.id = id; self.name = name; self.summary = summary; self.steps = steps
    }

    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = try c.decodeIfPresent(String.self, forKey: .id) ?? UUID().uuidString
        name = try c.decodeIfPresent(String.self, forKey: .name) ?? "Routine"
        summary = try c.decodeIfPresent(String.self, forKey: .summary) ?? ""
        steps = try c.decodeIfPresent([RoutineStep].self, forKey: .steps) ?? []
    }
}

/// One move that was done in a session.
public struct MobilityDoneItem: Hashable, Codable, Sendable {
    public var moveID: String
    public var sets: Int
    /// Seconds of work on this move (both sides together), without pauses.
    public var seconds: Double
    /// The band or the weight, for the moves that have one.
    public var load: MoveLoad?

    public init(moveID: String, sets: Int, seconds: Double, load: MoveLoad? = nil) {
        self.moveID = moveID; self.sets = sets; self.seconds = seconds; self.load = load
    }
}

public struct MobilitySession: Identifiable, Hashable, Codable, Sendable {
    public var id: UUID
    public var start: Date
    public var end: Date
    public var routineID: String?
    public var routineName: String?
    public var items: [MobilityDoneItem]
    /// Knee pain after the session, 0 (none) to 10 (worst). Optional.
    public var kneePain: Int?
    public var note: String?
    /// The flexibility workout in Apple Health that stands for this session.
    public var workoutID: UUID?

    public init(id: UUID = UUID(), start: Date, end: Date, routineID: String? = nil, routineName: String? = nil,
                items: [MobilityDoneItem] = [], kneePain: Int? = nil, note: String? = nil, workoutID: UUID? = nil) {
        self.id = id; self.start = start; self.end = end; self.routineID = routineID; self.routineName = routineName
        self.items = items; self.kneePain = kneePain.map { min(10, max(0, $0)) }; self.note = note
        self.workoutID = workoutID
    }

    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = try c.decodeIfPresent(UUID.self, forKey: .id) ?? UUID()
        start = try c.decode(Date.self, forKey: .start)
        end = try c.decodeIfPresent(Date.self, forKey: .end) ?? start
        routineID = try c.decodeIfPresent(String.self, forKey: .routineID)
        routineName = try c.decodeIfPresent(String.self, forKey: .routineName)
        items = try c.decodeIfPresent([MobilityDoneItem].self, forKey: .items) ?? []
        kneePain = try c.decodeIfPresent(Int.self, forKey: .kneePain).map { min(10, max(0, $0)) }
        note = try c.decodeIfPresent(String.self, forKey: .note)
        workoutID = try c.decodeIfPresent(UUID.self, forKey: .workoutID)
    }

    public var duration: TimeInterval { max(0, end.timeIntervalSince(start)) }
}

/// One exercise that the user's physiotherapist or doctor gave. The user types it in.
/// The app only keeps the list and the days done; it gives no advice about it.
public struct RehabItem: Identifiable, Hashable, Codable, Sendable {
    public var id: UUID
    public var name: String
    public var sets: Int
    public var reps: Int?
    public var holdSeconds: Int?
    public var timesPerWeek: Int
    public var note: String
    /// False when the clinician stopped the exercise. It stays in the history.
    public var active: Bool

    public init(id: UUID = UUID(), name: String, sets: Int = 1, reps: Int? = nil, holdSeconds: Int? = nil,
                timesPerWeek: Int = 3, note: String = "", active: Bool = true) {
        self.id = id; self.name = name; self.sets = sets; self.reps = reps; self.holdSeconds = holdSeconds
        self.timesPerWeek = timesPerWeek; self.note = note; self.active = active
    }

    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = try c.decodeIfPresent(UUID.self, forKey: .id) ?? UUID()
        name = try c.decodeIfPresent(String.self, forKey: .name) ?? ""
        sets = try c.decodeIfPresent(Int.self, forKey: .sets) ?? 1
        reps = try c.decodeIfPresent(Int.self, forKey: .reps)
        holdSeconds = try c.decodeIfPresent(Int.self, forKey: .holdSeconds)
        timesPerWeek = try c.decodeIfPresent(Int.self, forKey: .timesPerWeek) ?? 3
        note = try c.decodeIfPresent(String.self, forKey: .note) ?? ""
        active = try c.decodeIfPresent(Bool.self, forKey: .active) ?? true
    }
}

/// One time that a rehab item was done.
public struct RehabDone: Hashable, Codable, Sendable {
    public var itemID: UUID
    public var date: Date
    public init(itemID: UUID, date: Date) { self.itemID = itemID; self.date = date }
}

/// A simple test that the user can repeat to see a change.
public enum MeasureKind: String, Codable, Sendable, CaseIterable, Identifiable {
    /// Ankle: the longest distance from the big toe to the wall with the knee on the wall and the heel down.
    case kneeToWall
    /// Balance: seconds on one leg with the eyes closed, up to 60.
    case oneLegStandEyesClosed
    /// Hips and ankles: seconds in a deep squat with the heels down, up to 120.
    case deepSquatHold
    public var id: String { rawValue }
    public var title: String {
        switch self {
        case .kneeToWall: return "Knee-to-wall distance"
        case .oneLegStandEyesClosed: return "One-leg stand, eyes closed"
        case .deepSquatHold: return "Deep squat hold"
        }
    }
    public var unit: String { self == .kneeToWall ? "cm" : "s" }
    /// Measured for each leg.
    public var perSide: Bool { self != .deepSquatHold }
}

public enum MeasureSide: String, Codable, Sendable {
    case left, right, both
}

public struct MobilityMeasure: Identifiable, Hashable, Codable, Sendable {
    public var id: UUID
    public var kind: MeasureKind
    public var side: MeasureSide
    public var date: Date
    public var value: Double

    public init(id: UUID = UUID(), kind: MeasureKind, side: MeasureSide, date: Date, value: Double) {
        self.id = id; self.kind = kind; self.side = side; self.date = date; self.value = value
    }
}

// MARK: - Log

/// All mobility data of the user. A value type with no screen code; the data stays on the phone.
public struct MobilityLog: Codable, Equatable, Sendable {
    public var sessions: [MobilitySession] = []
    public var routines: [MobilityRoutine] = []
    public var rehab: [RehabItem] = []
    public var rehabDone: [RehabDone] = []
    public var measures: [MobilityMeasure] = []
    /// The guided session that is open now. It is saved after each step, so that a stopped app loses nothing.
    public var draft: GuidedDraft?
    /// Sessions that came from the watch, so that a deleted one does not come back (WatchTraining.swift).
    public var exchanged: [UUID] = []

    public init() {}

    // Older files can have fewer fields.
    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        sessions = try c.decodeIfPresent([MobilitySession].self, forKey: .sessions) ?? []
        routines = try c.decodeIfPresent([MobilityRoutine].self, forKey: .routines) ?? []
        rehab = try c.decodeIfPresent([RehabItem].self, forKey: .rehab) ?? []
        rehabDone = try c.decodeIfPresent([RehabDone].self, forKey: .rehabDone) ?? []
        measures = try c.decodeIfPresent([MobilityMeasure].self, forKey: .measures) ?? []
        draft = try c.decodeIfPresent(GuidedDraft.self, forKey: .draft)
        exchanged = try c.decodeIfPresent([UUID].self, forKey: .exchanged) ?? []
    }

    // MARK: File

    public static func read(_ url: URL) -> MobilityLog {
        LogFile.read(url, empty: MobilityLog())
    }

    /// Writes the whole log. The old file stays whole if the write fails (atomic write).
    public func write(_ url: URL) throws {
        let e = JSONEncoder()
        e.dateEncodingStrategy = .iso8601
        e.outputFormatting = [.sortedKeys]
        try e.encode(self).write(to: url, options: .atomic)
    }

    // MARK: Changes

    public mutating func add(_ session: MobilitySession) {
        sessions.removeAll { $0.id == session.id }
        sessions.append(session)
        sessions.sort { $0.start < $1.start }
    }

    public mutating func deleteSession(_ id: UUID) { sessions.removeAll { $0.id == id } }

    public mutating func setWorkout(_ workoutID: UUID, for sessionID: UUID) {
        guard let i = sessions.firstIndex(where: { $0.id == sessionID }) else { return }
        sessions[i].workoutID = workoutID
    }

    /// Adds or replaces an own routine. A built-in routine is not changed: the user saves a copy.
    public mutating func save(_ routine: MobilityRoutine) {
        guard MobilityCatalog.routine(routine.id) == nil else { return }
        if let i = routines.firstIndex(where: { $0.id == routine.id }) { routines[i] = routine } else { routines.append(routine) }
    }

    public mutating func deleteRoutine(_ id: String) { routines.removeAll { $0.id == id } }

    /// The built-in routines first, then the user's own.
    public var allRoutines: [MobilityRoutine] { MobilityCatalog.routines + routines }

    public func routine(_ id: String) -> MobilityRoutine? {
        MobilityCatalog.routine(id) ?? routines.first { $0.id == id }
    }

    public mutating func markRehabDone(_ itemID: UUID, at date: Date) {
        rehabDone.append(RehabDone(itemID: itemID, date: date))
        rehabDone.sort { $0.date < $1.date }
    }

    public mutating func add(_ measure: MobilityMeasure) {
        measures.append(measure)
        measures.sort { $0.date < $1.date }
    }

    // MARK: Numbers

    /// Days with at least one mobility session, for each of the last `weeks` weeks up to and with `now`.
    public func daysPerWeek(weeks: Int, now: Date, calendar: Calendar = .current) -> [WeekCount] {
        MobilityMath.daysPerWeek(dates: sessions.map(\.start), weeks: weeks, now: now, calendar: calendar)
    }

    public func minutesPerArea(from: Date, to: Date) -> [BodyArea: Double] {
        MobilityMath.minutesPerArea(sessions, from: from, to: to)
    }

    public func painTrend(from: Date = .distantPast, to: Date = .distantFuture) -> [PainPoint] {
        MobilityMath.painTrend(sessions, from: from, to: to)
    }

    /// How many times a rehab item was done in the week that holds `now`.
    public func rehabTimesThisWeek(_ itemID: UUID, now: Date, calendar: Calendar = .current) -> Int {
        guard let week = calendar.dateInterval(of: .weekOfYear, for: now) else { return 0 }
        return rehabDone.filter { $0.itemID == itemID && week.contains($0.date) }.count
    }

    /// The values of one test, oldest first.
    public func series(_ kind: MeasureKind, side: MeasureSide) -> [MobilityMeasure] {
        measures.filter { $0.kind == kind && $0.side == side }.sorted { $0.date < $1.date }
    }
}

// MARK: - Guided timeline

public enum TimelineStepKind: String, Codable, Sendable {
    /// Hold, repetitions or drill.
    case work
    /// Change to the other side.
    case switchSides
    /// Short pause between two sets of the same move.
    case restBetweenSets
    /// Short pause to get into the next move.
    case nextMove
}

public enum Side: String, Codable, Sendable {
    case left, right
}

/// One step of a guided session, in order.
public struct TimelineStep: Hashable, Sendable {
    public var kind: TimelineStepKind
    public var moveID: String
    /// Nil when the move is not done on each side, and for pauses.
    public var side: Side?
    /// 1-based set number.
    public var set: Int
    public var sets: Int
    /// Seconds for holds and timed drills. Nil when the step counts repetitions.
    public var holdSeconds: Int?
    public var reps: Int?
    /// Seconds that the step takes (for repetitions: an estimate).
    public var seconds: Double
    /// Seconds from the start of the session.
    public var startsAt: Double
}

/// The place in a guided session.
public struct GuidedDraft: Codable, Equatable, Sendable {
    public var routine: MobilityRoutine
    /// Seconds of the session until `savedAt`.
    public var elapsed: Double
    public var savedAt: Date
    public var index: Int
    /// Indexes of the finished work steps.
    public var done: [Int]
    /// The loads of the finished sets, by move.
    public var loads: [String: MoveLoad]?
    public init(routine: MobilityRoutine, elapsed: Double, savedAt: Date, index: Int, done: [Int], loads: [String: MoveLoad]? = nil) {
        self.loads = loads; self.routine = routine; self.elapsed = elapsed; self.savedAt = savedAt; self.index = index; self.done = done
    }
}

public extension GuidedTimeline {
    /// A step that waits for a tap: repetitions go at the user's speed.
    static func waits(_ s: TimelineStep) -> Bool { s.kind == .work && s.reps != nil }

    /// Moves the clock forward. A long time (the phone was locked) can finish several steps, but never a step that waits for a tap.
    /// Returns the new place and the indexes of the steps that ended.
    func advance(index: Int, left: Double, by seconds: Double) -> (index: Int, left: Double, ended: [Int]) {
        var i = index, l = left, t = seconds, ended: [Int] = []
        while i < steps.count, !Self.waits(steps[i]), t > 0 {
            if t < l { l -= t; break }
            t -= l; ended.append(i); i += 1; l = i < steps.count ? steps[i].seconds : 0
        }
        return (i, l, ended)
    }

    /// Seconds from now to the end of each coming step, up to the first step that waits for a tap.
    func signals(index: Int, left: Double, limit: Int = 40) -> [(seconds: Double, next: TimelineStep?)] {
        var out: [(Double, TimelineStep?)] = [], i = index, t = left
        while i < steps.count, !Self.waits(steps[i]), out.count < limit {
            i += 1; out.append((t, i < steps.count ? steps[i] : nil)); if i < steps.count { t += steps[i].seconds }
        }
        return out
    }

    /// The moves that were done, in the order of the routine. A step that was repeated counts one time.
    func items(done: Set<Int>) -> [MobilityDoneItem] {
        var out: [MobilityDoneItem] = []
        for i in done.sorted() where steps.indices.contains(i) && steps[i].kind == .work {
            let s = steps[i]
            if let k = out.firstIndex(where: { $0.moveID == s.moveID }) { out[k].sets = max(out[k].sets, s.set); out[k].seconds += s.seconds }
            else { out.append(MobilityDoneItem(moveID: s.moveID, sets: s.set, seconds: s.seconds)) }
        }
        return out
    }
}

public struct GuidedTimeline: Sendable {
    public var steps: [TimelineStep]
    public var totalSeconds: Double
    /// Seconds of work, without the pauses.
    public var workSeconds: Double
    /// Routine steps whose move is not in the catalog (a deleted or unknown id). They are skipped.
    public var missingMoveIDs: [String]

    public static let switchSidesSeconds: Double = 5
    public static let restBetweenSetsSeconds: Double = 10
    public static let nextMoveSeconds: Double = 10

    /// Expands a routine into ordered steps: for each set the left side, a change-over, then the right side;
    /// short pauses between sets and between moves. There is no pause at the end.
    public static func make(_ routine: MobilityRoutine,
                            moves: [String: MobilityMove] = MobilityCatalog.byID) -> GuidedTimeline {
        var steps: [TimelineStep] = []
        var missing: [String] = []
        var t = 0.0
        var work = 0.0

        func add(_ kind: TimelineStepKind, _ moveID: String, side: Side?, set: Int, sets: Int,
                 hold: Int?, reps: Int?, seconds: Double) {
            steps.append(TimelineStep(kind: kind, moveID: moveID, side: side, set: set, sets: sets,
                                      holdSeconds: hold, reps: reps, seconds: seconds, startsAt: t))
            t += seconds
            if kind == .work { work += seconds }
        }

        for step in routine.steps {
            guard let move = moves[step.moveID] else { missing.append(step.moveID); continue }
            let sets = max(1, step.sets ?? move.sets)
            // An own value of the routine wins. Reps given for a timed move turn it into a repetition move.
            let hold: Int? = step.reps != nil && step.seconds == nil ? nil : (step.seconds ?? move.seconds)
            let reps: Int? = hold == nil ? max(1, step.reps ?? move.reps ?? 1) : nil
            let seconds = hold.map { Double(max(1, $0)) } ?? Double(reps!) * move.secondsPerRep

            if !steps.isEmpty { add(.nextMove, move.id, side: nil, set: 1, sets: sets, hold: nil, reps: nil, seconds: nextMoveSeconds) }
            for n in 1...sets {
                if n > 1 { add(.restBetweenSets, move.id, side: nil, set: n, sets: sets, hold: nil, reps: nil, seconds: restBetweenSetsSeconds) }
                if move.perSide {
                    add(.work, move.id, side: .left, set: n, sets: sets, hold: hold, reps: reps, seconds: seconds)
                    add(.switchSides, move.id, side: nil, set: n, sets: sets, hold: nil, reps: nil, seconds: switchSidesSeconds)
                    add(.work, move.id, side: .right, set: n, sets: sets, hold: hold, reps: reps, seconds: seconds)
                } else {
                    add(.work, move.id, side: nil, set: n, sets: sets, hold: hold, reps: reps, seconds: seconds)
                }
            }
        }
        return GuidedTimeline(steps: steps, totalSeconds: t, workSeconds: work, missingMoveIDs: missing)
    }

    /// The done items of a full session of this timeline, for `MobilitySession.items`.
    public var doneItems: [MobilityDoneItem] {
        var order: [String] = []
        var secs: [String: Double] = [:]
        var sets: [String: Int] = [:]
        for s in steps where s.kind == .work {
            if secs[s.moveID] == nil { order.append(s.moveID) }
            secs[s.moveID, default: 0] += s.seconds
            sets[s.moveID] = max(sets[s.moveID] ?? 0, s.set)
        }
        return order.map { MobilityDoneItem(moveID: $0, sets: sets[$0] ?? 1, seconds: secs[$0] ?? 0) }
    }
}

// MARK: - Numbers

public struct WeekCount: Hashable, Sendable {
    public var weekStart: Date
    public var days: Int
}

public struct PainPoint: Hashable, Sendable {
    public var date: Date
    public var pain: Int
    public var note: String?
}

public enum MobilityMath {
    /// Distinct days with a date in them, for each of the last `weeks` weeks, oldest first.
    /// The weeks start on the first weekday of `calendar`.
    public static func daysPerWeek(dates: [Date], weeks: Int, now: Date, calendar: Calendar = .current) -> [WeekCount] {
        guard weeks > 0, let thisWeek = calendar.dateInterval(of: .weekOfYear, for: now) else { return [] }
        return (0..<weeks).reversed().compactMap { back in
            guard let start = calendar.date(byAdding: .weekOfYear, value: -back, to: thisWeek.start),
                  let week = calendar.dateInterval(of: .weekOfYear, for: start) else { return nil }
            let days = Set(dates.filter { week.contains($0) && $0 < week.end }.map { calendar.startOfDay(for: $0) })
            return WeekCount(weekStart: week.start, days: days.count)
        }
    }

    /// Minutes of work for each body area, for sessions that start in [from, to).
    /// The time of a move is shared out equally between its areas, so that the sum is the total time.
    public static func minutesPerArea(_ sessions: [MobilitySession], from: Date, to: Date,
                                      moves: [String: MobilityMove] = MobilityCatalog.byID) -> [BodyArea: Double] {
        var out: [BodyArea: Double] = [:]
        for s in sessions where s.start >= from && s.start < to {
            for item in s.items {
                guard let m = moves[item.moveID], !m.areas.isEmpty else { continue }
                let share = item.seconds / 60 / Double(m.areas.count)
                for a in m.areas { out[a, default: 0] += share }
            }
        }
        return out
    }

    /// The knee pain values in [from, to), oldest first. Sessions with no value are left out.
    public static func painTrend(_ sessions: [MobilitySession], from: Date, to: Date) -> [PainPoint] {
        sessions
            .filter { $0.kneePain != nil && $0.start >= from && $0.start < to }
            .sorted { $0.start < $1.start }
            .map { PainPoint(date: $0.start, pain: $0.kneePain!, note: $0.note) }
    }
}
