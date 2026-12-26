import Foundation

// Progressive overload for the band and heel-raise work of the Mobility tab. The rule is "double progression": first more
// repetitions with the same band, then the next band with fewer repetitions.

/// The colours of bands differ between makers, so Heat uses the strength.
public enum BandLevel: String, Codable, Sendable, CaseIterable, Identifiable, Comparable {
    case none, extraLight, light, medium, heavy, extraHeavy
    public var id: String { rawValue }
    public var title: String {
        switch self {
        case .none: return "No band"
        case .extraLight: return "Extra light"
        case .light: return "Light"
        case .medium: return "Medium"
        case .heavy: return "Heavy"
        case .extraHeavy: return "Extra heavy"
        }
    }
    public var next: BandLevel? { Self.allCases.firstIndex(of: self).flatMap { $0 + 1 < Self.allCases.count ? Self.allCases[$0 + 1] : nil } }
    public static func < (a: BandLevel, b: BandLevel) -> Bool { allCases.firstIndex(of: a)! < allCases.firstIndex(of: b)! }
}

/// What was used in all sets of a move: a band or an extra weight, and the repetitions of the weakest set.
public struct MoveLoad: Hashable, Codable, Sendable {
    public var band: BandLevel?
    public var weightKg: Double?
    public var reps: Int
    public init(band: BandLevel? = nil, weightKg: Double? = nil, reps: Int) { self.band = band; self.weightKg = weightKg; self.reps = reps }
    func sameLoad(_ o: MoveLoad) -> Bool { band == o.band && abs((weightKg ?? 0) - (o.weightKg ?? 0)) < 0.01 }
}

public enum LoadKind: String, Sendable { case band, weight }

public struct LoadGoal: Equatable, Sendable {
    public var load: MoveLoad
    public var reason: String
}

public struct LoadPoint: Equatable, Sendable, Identifiable {
    public var date: Date, load: MoveLoad, kneePain: Int?
    public var id: Date { date }
}

public extension MobilityMove {
    /// How the move is made harder in steps. nil = the move has no load to log.
    var loadKind: LoadKind? {
        guard reps != nil else { return nil }
        if ["slow-heel-raise", "bent-knee-heel-raise", "one-leg-heel-drop"].contains(id) || usesLightWeight { return .weight }
        // A band that pulls the joint for a stretch is not a load for the muscles.
        if ["banded-hip-flexor-distraction", "banded-hip-rock-back", "banded-ankle-mobilisation"].contains(id) { return nil }
        return MoveTag.band.ids.contains(id) ? .band : nil
    }
    /// The rotator cuff is small: its dumbbell goes up by 1 lb or 0.5 kg, not by the step of a barbell.
    private var usesLightWeight: Bool {
        ["side-lying-shoulder-internal-rotation", "side-lying-shoulder-external-rotation", "prone-shoulder-external-rotation-90", "table-shoulder-external-rotation"].contains(id)
    }
    func loadStep(_ unit: WeightUnit) -> Double { usesLightWeight ? (unit == .lb ? 1 : 0.5) : unit.step }
    /// From the repetitions of the move up to 5 more.
    var repRange: ClosedRange<Int> { (reps ?? 10)...((reps ?? 10) + 5) }
}

public extension MobilityLog {
    /// Oldest first.
    func loads(_ moveID: String) -> [LoadPoint] {
        sessions.sorted { $0.start < $1.start }.compactMap { s in
            s.items.first { $0.moveID == moveID && $0.load != nil }.map { LoadPoint(date: s.start, load: $0.load!, kneePain: s.kneePain) }
        }
    }

    /// The load for the next time. More repetitions first; at the top of the range in two sessions, the next band or 2.5 kg more.
    /// With knee pain of 4 or more the last time, nothing goes up.
    func goal(_ move: MobilityMove) -> LoadGoal? {
        guard let kind = move.loadKind else { return nil }
        let past = loads(move.id), low = move.repRange.lowerBound, top = move.repRange.upperBound
        guard let last = past.last else {
            return LoadGoal(load: kind == .band ? MoveLoad(band: .light, reps: low) : MoveLoad(weightKg: 0, reps: low),
                            reason: "Start easy. All repetitions must be slow and clean.")
        }
        if let p = last.kneePain, p >= 4, move.areas != [.shoulder] { return LoadGoal(load: last.load, reason: "Your knee pain was \(p) of 10 the last time. Do not add load now.") }
        guard last.load.reps >= top else {
            return LoadGoal(load: MoveLoad(band: last.load.band, weightKg: last.load.weightKg, reps: max(low, min(top, last.load.reps + 1))),
                            reason: "Same load, one repetition more. The next step comes at \(top) repetitions.")
        }
        guard let before = past.dropLast().last, before.load.sameLoad(last.load), before.load.reps >= top else {
            return LoadGoal(load: MoveLoad(band: last.load.band, weightKg: last.load.weightKg, reps: top), reason: "Do \(top) repetitions one more time. Then the load goes up.")
        }
        switch kind {
        case .band:
            guard let n = (last.load.band ?? BandLevel.none).next else {
                return LoadGoal(load: last.load, reason: "This is the strongest band. Go slower, or stand farther from the post.")
            }
            return LoadGoal(load: MoveLoad(band: n, reps: low), reason: "\(top) repetitions two times: take the next band.")
        case .weight:
            return LoadGoal(load: MoveLoad(weightKg: (last.load.weightKg ?? 0) + (move.loadStep(.lb) == 1 ? WeightUnit.lb.toKg(1) : 2.5), reps: low), reason: "\(top) repetitions two times: add weight.")
        }
    }
}
