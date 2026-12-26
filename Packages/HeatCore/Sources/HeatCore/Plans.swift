import Foundation

// Training plans: known splits, plans from published athlete interviews, and the user's own plans. A plan is a list of days
// in a fixed order; each day has strength exercises, mobility moves or both. A day opens the normal strength session and the
// normal guided routine, so a plan needs no session code of its own.

public enum PlanKind: String, Codable, Sendable, CaseIterable, Identifiable {
    case split, strength, soccer, athlete, own
    public var id: String { rawValue }
    public var title: String {
        switch self {
        case .split: return "Muscle building"
        case .strength: return "Strength"
        case .soccer: return "Soccer"
        case .athlete: return "From athletes"
        case .own: return "My plans"
        }
    }
}

/// Where a line of an athlete plan comes from.
public enum PlanBasis: String, Codable, Sendable {
    case source, near, heat
    public var title: String {
        switch self {
        case .source: return "From the source"
        case .near: return "Nearest match to the source"
        case .heat: return "Chosen by Heat"
        }
    }
}

public struct PlanItem: Hashable, Codable, Sendable, Identifiable {
    public var id = UUID()
    /// The id of an exercise or of a mobility move.
    public var ref: String
    public var sets: Int
    /// Repetitions of each set, from `low` to `high`. nil for a timed set.
    public var low: Int?, high: Int?
    public var seconds: Int?
    /// Seconds of rest. nil = the user's own rest time.
    public var rest: Double?
    /// 5/3/1: the part of the training maximum (0 to 1) and the repetitions of each set.
    public var waves: [PlanSet]?
    public var basis: PlanBasis?
    public var note: String?

    public init(_ ref: String, _ sets: Int, _ low: Int? = nil, _ high: Int? = nil, seconds: Int? = nil, rest: Double? = nil,
                waves: [PlanSet]? = nil, basis: PlanBasis? = nil, note: String? = nil) {
        self.ref = ref; self.sets = sets; self.low = low; self.high = high ?? low; self.seconds = seconds; self.rest = rest
        self.waves = waves; self.basis = basis; self.note = note
    }
    public var exercise: Exercise? { ExerciseCatalog.exercise(ref) }
    public var move: MobilityMove? { MobilityCatalog.move(ref) }
    public var name: String { exercise?.name ?? move?.name ?? ref }
    public var dose: String {
        if let w = waves { return w.map { "\($0.reps)\($0.orMore ? "+" : "") at \(Int(($0.part * 100).rounded()))%" }.joined(separator: ", ") }
        if let s = seconds { return "\(sets) × \(s) s" }
        if let l = low, let h = high { return l == h ? "\(sets) × \(l)" : "\(sets) × \(l) to \(h)" }
        return move.map { $0.doseText } ?? "\(sets) sets"
    }
}
public struct PlanSet: Hashable, Codable, Sendable {
    public var part: Double, reps: Int, orMore: Bool
    public init(_ part: Double, _ reps: Int, orMore: Bool = false) { self.part = part; self.reps = reps; self.orMore = orMore }
}

public struct PlanDay: Hashable, Codable, Sendable, Identifiable {
    public var id = UUID()
    public var name: String
    public var items: [PlanItem]
    /// Work that the app has no exercise for (sprints, foam rolling).
    public var note: String?
    public init(_ name: String, _ items: [PlanItem], note: String? = nil) { self.name = name; self.items = items; self.note = note }
    public var strength: [PlanItem] { items.filter { $0.exercise != nil } }
    public var mobility: [PlanItem] { items.filter { $0.exercise == nil && $0.move != nil } }
    /// The mobility part as a guided routine.
    public func routine(_ plan: Plan, _ index: Int) -> MobilityRoutine {
        MobilityRoutine(id: PlanLog.routineID(plan, index), name: "\(plan.name): \(name)",
                        steps: mobility.map { RoutineStep($0.ref, seconds: $0.seconds, reps: $0.low, sets: $0.sets) })
    }
}

/// How much the weight goes up. It goes up when all sets have the highest number of repetitions.
public struct PlanRule: Hashable, Codable, Sendable {
    public var upperLb: Double, lowerLb: Double, deadliftLb: Double
    /// Sessions in a row with missed repetitions at one weight before the weight goes down to 90%. nil = never.
    public var missesToDrop: Int?
    public init(upperLb: Double = 5, lowerLb: Double = 5, deadliftLb: Double = 10, missesToDrop: Int? = nil) {
        self.upperLb = upperLb; self.lowerLb = lowerLb; self.deadliftLb = deadliftLb; self.missesToDrop = missesToDrop
    }
    func stepKg(_ e: Exercise, _ unit: WeightUnit) -> Double {
        let lb = e.id == "deadlift" ? deadliftLb : [.quadsGlutes, .hamstringsHips, .calvesShins].contains(e.group) ? lowerLb : upperLb
        return unit == .lb ? unit.toKg(lb) : lb / 2
    }
}

public struct Plan: Hashable, Codable, Sendable, Identifiable {
    public var id: String
    public var name: String
    public var kind: PlanKind
    /// Who made it, or on whose words it is based.
    public var author: String?
    public var summary: String
    public var week: String
    public var progress: String
    public var knee: String?
    public var sources: [String]
    public var rule: PlanRule
    public var days: [PlanDay]
    public init(id: String = UUID().uuidString, name: String, kind: PlanKind = .own, author: String? = nil, summary: String = "", week: String = "",
                progress: String = "", knee: String? = nil, sources: [String] = [], rule: PlanRule = PlanRule(), days: [PlanDay] = []) {
        self.id = id; self.name = name; self.kind = kind; self.author = author; self.summary = summary; self.week = week
        self.progress = progress; self.knee = knee; self.sources = sources; self.rule = rule; self.days = days
    }

    /// The plan with easier exercises in the place of those that load a bent knee hard.
    public func easyOnTheKnee() -> Plan {
        var p = self
        for d in p.days.indices {
            var used = Set(p.days[d].items.map(\.ref)), out: [PlanItem] = []
            for var i in p.days[d].items {
                if PlanMaker.hardOnKnee.contains(i.ref) {
                    guard let new = PlanMaker.kneeSwap[i.ref]?.first(where: { !used.contains($0) }) else { continue }
                    let old = i.name
                    used.insert(new); i.ref = new
                    if i.exercise == nil { i.sets = i.move?.sets ?? i.sets; i.low = nil; i.high = nil; i.seconds = nil; i.waves = nil }
                    if i.basis != nil { i.basis = .heat }
                    i.note = "In the place of: \(old). Go only as deep as you can without pain." + (i.note.map { " " + $0 } ?? "")
                }
                out.append(i)
            }
            p.days[d].items = out
        }
        return p
    }
}

/// The user's plans and the place in the active plan.
public struct PlanLog: Codable, Equatable, Sendable {
    public struct Open: Codable, Equatable, Sendable {
        public var day: Int, at: Date, strengthID: UUID?
    }
    public var own: [Plan] = []
    /// A copy, so that a later change of a built-in plan does not change a running plan.
    public var active: Plan?
    /// The active plan has the easier exercises for the knee.
    public var easy = false
    /// Index of the next day.
    public var next = 0
    public var open: Open?
    public var doneDays: [Date] = []
    /// When the active plan was chosen.
    public var since: Date?
    public init() {}
    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        own = try c.decodeIfPresent([Plan].self, forKey: .own) ?? []
        active = try c.decodeIfPresent(Plan.self, forKey: .active)
        easy = try c.decodeIfPresent(Bool.self, forKey: .easy) ?? false
        next = try c.decodeIfPresent(Int.self, forKey: .next) ?? 0
        open = try c.decodeIfPresent(Open.self, forKey: .open)
        doneDays = try c.decodeIfPresent([Date].self, forKey: .doneDays) ?? []
        since = try c.decodeIfPresent(Date.self, forKey: .since)
    }
    public static func read(_ url: URL) -> PlanLog { LogFile.read(url, empty: PlanLog()) }
    public func write(_ url: URL) throws {
        let e = JSONEncoder(); e.dateEncodingStrategy = .iso8601; e.outputFormatting = [.sortedKeys]
        try e.encode(self).write(to: url, options: .atomic)
    }

    public var nextDay: PlanDay? { active.flatMap { $0.days.indices.contains(next) ? $0.days[next] : $0.days.first } }

    public mutating func use(_ plan: Plan, easy: Bool = false, now: Date = Date()) { since = now; active = easy ? plan.easyOnTheKnee() : plan; self.easy = easy; next = 0; open = nil; doneDays = [] }
    public mutating func stop() { active = nil; next = 0; open = nil; doneDays = [] }
    /// Keeps an own plan. A running copy of it changes also.
    public mutating func save(_ plan: Plan) {
        if let i = own.firstIndex(where: { $0.id == plan.id }) { own[i] = plan } else { own.append(plan) }
        if active?.id == plan.id { active = easy ? plan.easyOnTheKnee() : plan; if next >= plan.days.count { next = 0 } }
    }
    public mutating func delete(_ id: String) { own.removeAll { $0.id == id }; if active?.id == id { stop() } }

    public mutating func begin(day: Int, strengthID: UUID?, now: Date) {
        open = Open(day: day, at: now, strengthID: strengthID ?? (open?.day == day ? open?.strengthID : nil))
    }
    /// The user says that the open day (or the next day) is done.
    public mutating func markDone(now: Date) {
        guard let p = active, !p.days.isEmpty else { return }
        doneDays.append(now); next = ((open?.day ?? next) + 1) % p.days.count; open = nil
    }
    /// The line of the plan for an exercise, if the session is the open day of the plan.
    public func item(_ ref: String, session: UUID?) -> PlanItem? {
        guard let p = active, let o = open, let session, o.strengthID == session, p.days.indices.contains(o.day) else { return nil }
        return p.days[o.day].items.first { $0.ref == ref }
    }
    public static func routineID(_ plan: Plan, _ day: Int) -> String { "plan-\(plan.id)-\(day)" }

    /// The day is done when its strength session is saved, or its mobility routine if the day has no strength.
    public mutating func check(strength: StrengthLog, mobility: MobilityLog) {
        guard let p = active, let o = open, p.days.indices.contains(o.day) else { return }
        let end: Date?
        if p.days[o.day].strength.isEmpty {
            end = mobility.sessions.last { $0.routineID == Self.routineID(p, o.day) && $0.end >= o.at }?.end
        } else {
            // A session that was joined into the session of the watch has a new id.
            end = o.strengthID.flatMap { id in strength.sessions.last { $0.id == id || ($0.mergedIDs ?? []).contains(id) }?.end }
        }
        guard let end else { return }
        doneDays.append(end); next = (o.day + 1) % p.days.count; open = nil
    }
}

/// What to put on the bar.
public struct PlanTarget: Codable, Equatable, Sendable {
    /// The heaviest weight. nil = the user must find it.
    public var kg: Double?
    public var reps: Int?
    public var reason: String
    /// The weight of each set, if they are different (5/3/1).
    public var each: [Double] = []
}

public enum PlanMath {
    /// The training maximum of 5/3/1: this part of the estimated best.
    static let trainingMax = 0.85

    /// The weight for the next session of one line of the plan. nil = no weight to advise (time, or body weight).
    public static func target(_ item: PlanItem, rule: PlanRule, sessions: [StrengthSession], unit: WeightUnit, before: Date = .distantFuture) -> PlanTarget? {
        guard let e = item.exercise, e.measure == .weightReps, let low = item.low ?? item.waves?.last?.reps, let high = item.high ?? item.waves?.last?.reps else { return nil }
        let past = sessions.filter { $0.end != nil && $0.start < before }.sorted { $0.start < $1.start }
            .compactMap { s in s.items.first { $0.exerciseID == item.ref }.map { $0.sets.filter { !$0.warmup && ($0.weightKg ?? 0) > 0 && $0.reps > 0 } } }.filter { !$0.isEmpty }
        func top(_ s: [SetEntry]) -> [SetEntry] { let m = s.compactMap(\.weightKg).max() ?? 0; return s.filter { ($0.weightKg ?? 0) >= m - 0.01 } }
        guard let best = past.suffix(8).flatMap({ $0 }).map({ $0.weightKg! * (1 + Double(min($0.reps, 12)) / 30) }).max() else {
            return PlanTarget(kg: nil, reps: low, reason: "No earlier session. Start light: at the end of a set you can do 2 or 3 repetitions more.")
        }
        if let w = item.waves {
            let each = w.map { round(best * trainingMax * $0.part, unit) }
            return PlanTarget(kg: each.max(), reps: w.last?.reps, reason: "From a training maximum of \(unit.number(kg: best * trainingMax)) \(unit.rawValue), \(Int(trainingMax * 100))% of your estimated best.", each: each)
        }
        // One exercise can be in a plan two times: heavy with few and light with many repetitions. Only the same kind counts.
        let same = past.filter { s in
            let r = top(s).map(\.reps).sorted()[top(s).count / 2]
            return r >= low - 2 && (r <= high + 2 || item.sets == 1)
        }
        guard let last = same.last else {
            return PlanTarget(kg: round(best / (1 + Double(high + 2) / 30), unit), reps: low, reason: "An estimate from your other sets of this exercise.")
        }
        let work = top(last), kg = work[0].weightKg!, complete = work.count >= item.sets
        if complete, work.allSatisfy({ $0.reps >= high }) {
            return PlanTarget(kg: round(kg + rule.stepKg(e, unit), unit), reps: low, reason: "All sets were complete the last time. Add weight.")
        }
        if let n = rule.missesToDrop, same.count >= n, same.suffix(n).allSatisfy({ s in
            let t = top(s)
            return abs(t[0].weightKg! - kg) < 0.01 && (t.count < item.sets || t.contains { $0.reps < low })
        }) {
            return PlanTarget(kg: round(kg * 0.9, unit), reps: low, reason: "Missed repetitions in \(n) sessions. Go down to 90% and build up again.")
        }
        let least = work.map(\.reps).min() ?? low
        return PlanTarget(kg: kg, reps: max(low, min(high, least + 1)), reason: !complete ? "Same weight. First do all \(item.sets) sets." : "Same weight. Do one repetition more.")
    }
    /// To the plates that exist: 5 lb or 2.5 kg.
    static func round(_ kg: Double, _ unit: WeightUnit) -> Double { unit.toKg((unit.fromKg(kg) / unit.step).rounded() * unit.step) }
}

/// Suggestions from the catalog: a complete plan, or another exercise for the same muscle.
public enum PlanMaker {
    /// Deep, loaded or fast knee bend, or a long lever on the knee. Not a medical list: the clinician decides.
    public static let hardOnKnee: Set<String> = ["back-squat", "front-squat", "hack-squat", "smith-machine-squat", "bulgarian-split-squat", "walking-lunge", "leg-extension",
        "nordic-hamstring-curl", "copenhagen-plank", "box-jump", "step-up", "deep-squat-hold", "cossack-squat", "couch-stretch", "squat-ankle-rock", "side-lunge-stretch",
        "deadlift", "eleven-jump", "eleven-bounding", "eleven-plant-cut", "eleven-hamstrings", "eleven-squat", "eleven-shoulder-contact", "goata-bow-hip", "goata-heel-out-seiza", "banded-hip-rock-back",
        "box-squat", "reverse-lunge", "forward-lunge", "multi-planar-lunge", "lateral-lunge", "side-lunge-jump", "jump-squat", "floor-touch-squat-jump", "split-squat-jump", "skater-jump", "one-leg-jump", "burpee",
        "power-clean", "hang-clean", "trap-bar-deadlift", "medicine-ball-overhead-jump", "jump-rope", "hero-pose", "thunderbolt-pose", "knee-hug-lunge", "spider-man-crawl", "hurdle-hop", "lateral-hurdle-hop", "pogo-hops", "kneeling-ball-catch"]
    public static let kneeWarning = "This one bends or loads the knee much. Wait until a physiotherapist says that your knee is ready."
    static let kneeSwap: [String: [String]] = ["back-squat": ["leg-press", "goblet-squat", "hip-thrust"], "front-squat": ["goblet-squat", "leg-press", "hip-thrust"],
        "deadlift": ["romanian-deadlift", "hip-thrust", "cable-pull-through"], "hack-squat": ["leg-press", "goblet-squat"], "smith-machine-squat": ["leg-press", "goblet-squat"], "bulgarian-split-squat": ["hip-thrust", "glute-bridge"],
        "walking-lunge": ["glute-bridge", "hip-thrust-machine"], "leg-extension": ["glute-bridge", "hip-abduction-machine"], "nordic-hamstring-curl": ["seated-leg-curl", "lying-leg-curl"],
        "copenhagen-plank": ["hip-adduction-machine"], "box-jump": ["glute-bridge"], "step-up": ["glute-bridge", "hip-thrust"], "cossack-squat": ["adductor-rock-back"],
        "couch-stretch": ["half-kneeling-hip-flexor"], "side-lunge-stretch": ["standing-adductor-stretch"], "deep-squat-hold": ["knee-to-wall"], "squat-ankle-rock": ["knee-to-wall"],
        "box-squat": ["leg-press", "goblet-squat", "hip-thrust"], "trap-bar-deadlift": ["romanian-deadlift", "hip-thrust"], "reverse-lunge": ["glute-bridge", "hip-thrust"], "forward-lunge": ["glute-bridge", "hip-thrust-machine"],
        "multi-planar-lunge": ["hip-abduction-machine", "glute-bridge"], "lateral-lunge": ["hip-adduction-machine", "hip-abduction-machine"], "power-clean": ["kettlebell-swing"], "hang-clean": ["kettlebell-swing"],
        "hero-pose": ["quad-set"], "thunderbolt-pose": ["ankle-circles"], "spider-man-crawl": ["half-kneeling-hip-flexor"], "knee-hug-lunge": ["leg-swing-front"], "jump-rope": ["standing-calf-raise"]]

    /// Other exercises with the same main muscle, the most similar first.
    public static func alternatives(_ ref: String, easyOnKnee: Bool = false) -> [String] {
        if let e = ExerciseCatalog.exercise(ref) {
            return ExerciseCatalog.all.filter { $0.id != ref && !Set($0.primary).isDisjoint(with: e.primary) && !(easyOnKnee && hardOnKnee.contains($0.id)) }
                .map { x in (x.id, (x.primary.first == e.primary.first ? 4 : 0) + (x.group == e.group ? 2 : 0) + Set(x.secondary).intersection(e.secondary).count + (x.measure == e.measure ? 1 : 0)) }
                .enumerated().sorted { $0.element.1 == $1.element.1 ? $0.offset < $1.offset : $0.element.1 > $1.element.1 }.map(\.element.0)
        }
        guard let m = MobilityCatalog.move(ref) else { return [] }
        let tags = Set(m.tags)
        return MobilityCatalog.all.filter { $0.id != ref && $0.areas.first == m.areas.first && !(easyOnKnee && hardOnKnee.contains($0.id)) }
            .map { ($0.id, tags.intersection($0.tags).count) }.enumerated()
            .sorted { $0.element.1 == $1.element.1 ? $0.offset < $1.offset : $0.element.1 > $1.element.1 }.map(\.element.0)
    }

    public enum Goal: String, CaseIterable, Identifiable, Sendable {
        case muscle, strength
        public var id: String { rawValue }
        public var title: String { self == .muscle ? "Build muscle" : "Get stronger" }
    }

    /// A plan for the chosen days, equipment and goal, with hip and ankle work on each day if wanted.
    public static func make(goal: Goal, days: Int, equipment: Set<Equipment>, easyOnKnee: Bool, mobility: Bool) -> Plan {
        typealias Slot = (Muscle, Bool)                             // muscle, main lift of the day
        let push: [Slot] = [(.chest, true), (.frontDelts, true), (.chest, false), (.sideDelts, false), (.triceps, false)]
        let pull: [Slot] = [(.lats, true), (.upperBack, true), (.lats, false), (.rearDelts, false), (.biceps, false)]
        let legs: [Slot] = [(.quads, true), (.hamstrings, true), (.glutes, false), (.adductors, false), (.calves, false), (.abs, false)]
        let upper: [Slot] = [(.chest, true), (.upperBack, true), (.frontDelts, false), (.lats, false), (.triceps, false), (.biceps, false)]
        let full: [Slot] = [(.quads, true), (.chest, true), (.upperBack, true), (.hamstrings, false), (.sideDelts, false), (.abs, false)]
        let week: [(String, [Slot])]
        switch days {
        case ...3: week = (0..<max(1, days)).map { ("Full body " + ["A", "B", "C"][$0], full) }
        case 4: week = [("Upper A", upper), ("Lower A", legs), ("Upper B", upper), ("Lower B", legs)]
        case 5: week = [("Push", push), ("Pull", pull), ("Legs", legs), ("Upper", upper), ("Lower", legs)]
        default: week = [("Push A", push), ("Pull A", pull), ("Legs A", legs), ("Push B", push), ("Pull B", pull), ("Legs B", legs)]
        }
        var used: [String: Int] = [:]
        let hip = ["banded-seated-hip-internal-rotation", "banded-seated-hip-external-rotation"], ankle = ["knee-to-wall", "banded-ankle-dorsiflexion"]
        let out = week.enumerated().map { n, d in
            var items: [PlanItem] = [], here = Set<String>()
            for (muscle, main) in d.1 {
                let all = ExerciseCatalog.all.filter {
                    (equipment.contains($0.equipment) || $0.equipment == .bodyweight) && !here.contains($0.id) && $0.group != .power
                        && $0.primary.first != .traps                           // a shrug or a Y raise does not replace a row or a press
                        && $0.primary.contains(muscle) && !(easyOnKnee && hardOnKnee.contains($0.id))
                }
                // Exercises that the week does not have yet; a barbell or machine for the main lift; the catalog order at the end.
                func score(_ e: Exercise) -> Int {
                    -10 * (used[e.id] ?? 0) + (e.primary.first == muscle ? 4 : 0) + (main && e.equipment == .barbell ? 3 : 0) + (main && e.measure == .weightReps ? 2 : 0)
                }
                guard let e = all.enumerated().max(by: { (score($0.element), -$0.offset) < (score($1.element), -$1.offset) })?.element else { continue }
                used[e.id, default: 0] += 1; here.insert(e.id)
                if e.measure == .timed { items.append(PlanItem(e.id, 3, seconds: 30, rest: 60)) }
                else if main, goal == .strength { items.append(PlanItem(e.id, 5, 5, rest: 180)) }
                else { items.append(main ? PlanItem(e.id, 4, 6, 10, rest: 150) : PlanItem(e.id, 3, 10, 15, rest: 90)) }
            }
            if mobility { items += (n % 2 == 0 ? hip : ankle).map { PlanItem($0, MobilityCatalog.move($0)?.sets ?? 2) } }
            return PlanDay(d.0, items)
        }
        return Plan(name: "\(goal.title), \(plural(out.count)) a week", kind: .own,
                    summary: "Made by Heat from the exercise list. Change it as you like.", week: "\(plural(out.count)) each week",
                    progress: goal == .strength ? "When all sets of 5 are complete, add weight." : "When all sets reach the highest number of repetitions, add weight and go back to the lowest number.",
                    rule: PlanRule(missesToDrop: goal == .strength ? 3 : nil), days: out)
    }
    private static func plural(_ n: Int) -> String { n == 1 ? "1 day" : "\(n) days" }

    /// Hard sets for each muscle in one round of the plan (the other muscles of an exercise count as half a set).
    public static func setsPerMuscle(_ plan: Plan) -> [(muscle: Muscle, sets: Double)] {
        var out: [Muscle: Double] = [:]
        for i in plan.days.flatMap(\.items) {
            guard let e = i.exercise else { continue }
            for m in e.primary { out[m, default: 0] += Double(i.sets) }
            for m in e.secondary { out[m, default: 0] += Double(i.sets) / 2 }
        }
        return Muscle.allCases.compactMap { m in out[m].map { (m, $0) } }.sorted { $0.sets > $1.sets }
    }
    /// Large muscles that a plan with strength work leaves almost without work (less than 4 sets in one round), each with an exercise to add.
    public static func gaps(_ plan: Plan, easyOnKnee: Bool) -> [(muscle: Muscle, exercise: String)] {
        let have = Dictionary(uniqueKeysWithValues: setsPerMuscle(plan).map { ($0.muscle, $0.sets) })
        guard !have.isEmpty else { return [] }
        let used = Set(plan.days.flatMap(\.items).map(\.ref))
        return [Muscle.chest, .lats, .upperBack, .sideDelts, .quads, .hamstrings, .glutes, .adductors, .calves, .abs].filter { (have[$0] ?? 0) < 4 }.compactMap { m in
            ExerciseCatalog.all.first { $0.primary.first == m && !used.contains($0.id) && !(easyOnKnee && hardOnKnee.contains($0.id)) }.map { (m, $0.id) }
        }
    }
}
