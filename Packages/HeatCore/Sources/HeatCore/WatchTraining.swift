import Foundation

// Mobility and the training plan between the iPhone and the watch. The method is that of WatchExchange.swift: each side sends
// its present state, so a lost or repeated delivery changes nothing.
//   iPhone -> watch: own routines, the last loads, the next day of the plan with its weights, the ids of the sessions it has.
//   watch -> iPhone: the finished mobility sessions that the iPhone has not confirmed yet, and the plan day that was started.

/// The day of the plan that the watch shows.
public struct WatchPlanDay: Codable, Equatable, Sendable {
    public var planID: String, planName: String
    public var index: Int
    public var day: PlanDay
    /// What to put on the bar, by exercise.
    public var targets: [String: PlanTarget]
    /// The strength session on the iPhone that is this day.
    public var openStrengthID: UUID?
    public var routine: MobilityRoutine { day.routine(Plan(id: planID, name: planName, days: []), index) }
}

public struct WatchTraining: Codable, Equatable, Sendable {
    public var routines: [MobilityRoutine] = []
    /// The load for the next time, for the moves that have a logged load.
    public var goals: [String: MoveLoad] = [:]
    public var plan: WatchPlanDay?
    /// The newest mobility sessions that came from the watch.
    public var have: [UUID] = []
    public init() {}

    public init(mobility: MobilityLog, plans: PlanLog, strength: StrengthLog) {
        routines = Array(mobility.routines.suffix(20))
        have = Array(mobility.exchanged.suffix(60))
        for m in MobilityCatalog.all where m.loadKind != nil && !mobility.loads(m.id).isEmpty { goals[m.id] = mobility.goal(m)?.load }
        guard let p = plans.active, !p.days.isEmpty else { return }
        let i = plans.open.map(\.day).flatMap { p.days.indices.contains($0) ? $0 : nil } ?? (p.days.indices.contains(plans.next) ? plans.next : 0)
        var targets: [String: PlanTarget] = [:]
        for item in p.days[i].strength where targets[item.ref] == nil {
            targets[item.ref] = PlanMath.target(item, rule: p.rule, sessions: strength.sessions, unit: strength.unit)
        }
        plan = WatchPlanDay(planID: p.id, planName: p.name, index: i, day: p.days[i], targets: targets, openStrengthID: plans.open?.strengthID)
    }
}

/// The user started a day of the plan on the watch.
public struct WatchBegin: Codable, Equatable, Sendable {
    public var planID: String, day: Int, strengthID: UUID?, at: Date
    public init(planID: String, day: Int, strengthID: UUID?, at: Date) { self.planID = planID; self.day = day; self.strengthID = strengthID; self.at = at }
}

/// What the watch keeps in its own file.
public struct WatchMobilityLog: Codable, Equatable, Sendable {
    public var training = WatchTraining()
    /// Finished sessions that the iPhone has not confirmed.
    public var pending: [MobilitySession] = []
    public var begin: WatchBegin?
    /// The guided session that is open now.
    public var draft: GuidedDraft?
    public init() {}

    public var routines: [MobilityRoutine] { training.routines + MobilityCatalog.routines }
    public func goal(_ m: MobilityMove) -> MoveLoad { training.goals[m.id] ?? MobilityLog().goal(m)?.load ?? MoveLoad(reps: m.reps ?? 10) }

    public mutating func take(_ new: WatchTraining) {
        training = new
        pending.removeAll { new.have.contains($0.id) }
        // The iPhone went to a different day or plan: the start is old.
        if let b = begin, new.plan?.planID != b.planID || new.plan?.index != b.day { begin = nil }
    }

    /// The line of the plan and its weight, if this strength session is the day of the plan.
    public func planned(_ ref: String, session: UUID?) -> (item: PlanItem, target: PlanTarget?)? {
        guard let p = training.plan, let session, p.openStrengthID == session || (begin?.strengthID == session && begin?.planID == p.planID && begin?.day == p.index),
              let i = p.day.items.first(where: { $0.ref == ref }) else { return nil }
        return (i, p.targets[ref])
    }
}

public extension MobilityLog {
    /// iPhone: takes the finished sessions of the watch. Returns the new ones. A session that the user deleted does not come back.
    mutating func takeFromWatch(_ list: [MobilitySession]) -> [MobilitySession] {
        var new: [MobilitySession] = []
        for s in list {
            if exchanged.contains(s.id) {
                // The workout and the knee note can come later than the session.
                guard let i = sessions.firstIndex(where: { $0.id == s.id }) else { continue }
                if sessions[i].workoutID == nil { sessions[i].workoutID = s.workoutID }
                if sessions[i].kneePain == nil { sessions[i].kneePain = s.kneePain }
            } else {
                exchanged = Array((exchanged + [s.id]).suffix(200))
                add(s); new.append(s)
            }
        }
        return new
    }
}

public extension PlanLog {
    /// iPhone: a day of the plan was started on the watch. The same message can come again after the day is done.
    mutating func take(_ b: WatchBegin) {
        guard let p = active, p.id == b.planID, p.days.indices.contains(b.day), b.at >= (since ?? .distantPast),
              !doneDays.contains(where: { $0 >= b.at }) else { return }
        if let o = open, o.at >= b.at { return }                       // this one, or a newer start on the iPhone
        begin(day: b.day, strengthID: b.strengthID, now: b.at)
    }
}

public extension PlanItem {
    /// "3 × 5 · 185 lb"
    func text(_ target: PlanTarget?, _ unit: WeightUnit) -> String {
        guard let t = target else { return dose }
        if t.each.isEmpty { return dose + (t.kg.map { " · \(unit.number(kg: $0)) \(unit.rawValue)" } ?? "") }
        return dose + " · " + t.each.map { unit.number(kg: $0) }.joined(separator: ", ") + " \(unit.rawValue)"
    }

    /// The numbers for the next set of this line. nil = no advice from the plan: use the set before.
    func nextSet(_ target: PlanTarget?, logged: [SetEntry]) -> SetEntry? {
        let n = logged.filter { !$0.warmup }.count
        guard let e = exercise, n == 0 || n < waves?.count ?? 0 || (waves != nil && note != nil) else { return nil }
        let kg = target.flatMap { t in n < t.each.count ? t.each[n] : t.each.first ?? t.kg }
        guard (kg ?? 0) > 0 || e.measure != .weightReps else { return nil }
        let reps = waves.map { n < $0.count ? $0[n].reps : 5 } ?? target?.reps ?? low
        return SetEntry(reps: e.measure == .timed ? 0 : reps ?? 8, weightKg: kg, seconds: seconds.map(Double.init))
    }
}

/// A guided session with no screen code: the place, the clock, and what was done.
public struct GuidedRun: Sendable {
    public let routine: MobilityRoutine
    public let timeline: GuidedTimeline
    public private(set) var index: Int
    /// Seconds to the end of this step.
    public private(set) var left: Double
    /// A step that is repeated after "Back" counts one time.
    public private(set) var ended: Set<Int>
    public private(set) var loads: [String: MoveLoad]
    public private(set) var start: Date
    public private(set) var finished: Date?
    public private(set) var paused = false
    private var lastTick: Date

    public init(_ routine: MobilityRoutine, draft: GuidedDraft? = nil, now: Date) {
        self.routine = routine
        timeline = GuidedTimeline.make(routine)
        index = min(draft?.index ?? 0, timeline.steps.count)
        left = index < timeline.steps.count ? timeline.steps[index].seconds : 0
        ended = Set(draft?.done ?? []); loads = draft?.loads ?? [:]
        finished = index >= timeline.steps.count ? draft?.savedAt ?? now : nil
        start = (finished ?? now).addingTimeInterval(-(draft?.elapsed ?? 0))
        lastTick = now
    }

    public var step: TimelineStep? { index < timeline.steps.count ? timeline.steps[index] : nil }
    public var move: MobilityMove? { step.flatMap { MobilityCatalog.move($0.moveID) } }
    /// Repetitions go at the user's speed.
    public var waits: Bool { step.map(GuidedTimeline.waits) ?? false }
    public var items: [MobilityDoneItem] { timeline.items(done: ended).map { var i = $0; i.load = loads[i.moveID]; return i } }

    /// Moves the clock. Returns true if a step ended.
    @discardableResult
    public mutating func tick(_ now: Date) -> Bool {
        let before = lastTick, dt = now.timeIntervalSince(before); lastTick = now
        guard finished == nil, !paused, !waits, step != nil, dt > 0 else { return false }
        let toEnd = timeline.signals(index: index, left: left, limit: .max).last?.seconds ?? 0
        let r = timeline.advance(index: index, left: left, by: dt)
        index = r.index; left = r.left; ended.formUnion(r.ended)
        if index >= timeline.steps.count { finished = before.addingTimeInterval(toEnd) }
        return !r.ended.isEmpty
    }

    /// The user did the repetitions of this step.
    public mutating func complete(_ load: MoveLoad?, now: Date) {
        guard let m = move, waits else { return }
        if var l = load, m.loadKind != nil {
            if let old = loads[m.id] { l.reps = min(l.reps, old.reps) }          // the weakest set counts
            loads[m.id] = l
        }
        ended.insert(index)
        go(index + 1, now: now)
    }

    public mutating func go(_ to: Int, now: Date) {
        guard finished == nil else { return }
        index = max(0, min(to, timeline.steps.count)); lastTick = now
        if let s = step { left = s.seconds } else { left = 0; finished = now }
    }
    public mutating func setPaused(_ on: Bool, now: Date) { tick(now); paused = on; lastTick = now }
    public mutating func end(_ now: Date) { if finished == nil { finished = now } }

    public func draft(_ now: Date) -> GuidedDraft {
        GuidedDraft(routine: routine, elapsed: (finished ?? now).timeIntervalSince(start), savedAt: finished ?? now, index: finished == nil ? index : timeline.steps.count,
                    done: ended.sorted(), loads: loads.isEmpty ? nil : loads)
    }
    /// nil: no move was done.
    public func session(_ now: Date) -> MobilitySession? {
        items.isEmpty ? nil : MobilitySession(start: start, end: finished ?? now, routineID: routine.id, routineName: routine.name, items: items)
    }
}
