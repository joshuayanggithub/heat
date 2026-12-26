import Foundation

// The week: how much easy aerobic, hard aerobic, strength and mobility time there was, against a target.
// Hard = 77% of the maximum heart rate or more, easy = 64% to 77% (the CDC limits for vigorous and moderate activity).

public struct HeartZones: Equatable, Sendable {
    public var maxBPM: Double
    public init(maxBPM: Double) { self.maxBPM = max(100, maxBPM) }

    public static let easyFrom = 0.64, hardFrom = 0.77

    /// 208 − 0.7 × age (Tanaka 2001). For one person it can be wrong by about 10 beats.
    public static func estimatedMax(age: Double) -> Double { 208 - 0.7 * age }

    /// The five zones of the workout page: 50–60, 60–70, 70–80, 80–90 and 90–100% of the maximum. 0 = below zone 1.
    public func zone(_ bpm: Double) -> Int { min(5, max(0, Int((bpm / maxBPM * 10).rounded(.down)) - 4)) }

    /// Seconds in zones 0...5. A sample counts until the next one, but not for more than `hold` seconds.
    public func zoneSeconds(_ samples: [HeartSample], end: Double, hold: Double = 60) -> [Double] {
        var out = [Double](repeating: 0, count: 6)
        each(samples, end: end, hold: hold) { bpm, s in out[zone(bpm)] += s }
        return out
    }

    /// Minutes of easy and hard aerobic work, and all minutes that have heart rate.
    public func aerobicMinutes(_ samples: [HeartSample], end: Double, hold: Double = 60) -> (easy: Double, hard: Double, covered: Double) {
        var easy = 0.0, hard = 0.0, covered = 0.0
        each(samples, end: end, hold: hold) { bpm, s in
            covered += s
            if bpm >= Self.hardFrom * maxBPM { hard += s } else if bpm >= Self.easyFrom * maxBPM { easy += s }
        }
        return (easy / 60, hard / 60, covered / 60)
    }

    private func each(_ samples: [HeartSample], end: Double, hold: Double, _ body: (Double, Double) -> Void) {
        let s = samples.sorted { $0.t < $1.t }
        for (i, x) in s.enumerated() {
            let next = i + 1 < s.count ? s[i + 1].t : end
            let d = min(hold, next - x.t)
            if d > 0 { body(x.bpm, d) }
        }
    }
}

public enum TrainingKind: String, Codable, Sendable { case aerobic, strength, mobility }

/// One workout as the week counts it.
public struct WeekWorkout: Identifiable, Equatable, Sendable {
    public var id: String
    public var start: Date
    public var end: Date
    public var kind: TrainingKind
    /// Used only when there is no heart rate: this kind of activity is usually hard (a run, soccer).
    public var usuallyHard: Bool
    /// From the heart rate; nil when the workout has none (or too little).
    public var easyMinutes: Double?
    public var hardMinutes: Double?

    public init(id: String, start: Date, end: Date, kind: TrainingKind, usuallyHard: Bool = false,
                easyMinutes: Double? = nil, hardMinutes: Double? = nil) {
        self.id = id; self.start = start; self.end = end; self.kind = kind; self.usuallyHard = usuallyHard
        self.easyMinutes = easyMinutes; self.hardMinutes = hardMinutes
    }
    public var minutes: Double { max(0, end.timeIntervalSince(start) / 60) }
    public var hasHeart: Bool { easyMinutes != nil && hardMinutes != nil }
}

public struct WeekTargets: Codable, Equatable, Sendable {
    /// Together 180 minutes when a hard minute counts double: inside the WHO range of 150 to 300.
    public var easyMinutes = 120.0
    public var hardMinutes = 30.0
    public var strengthDays = 2
    public var mobilityDays = 3
    public var stepsPerDay = 8000.0
    public init() {}
}

public struct WeekSummary: Equatable, Sendable {
    public var easyMinutes = 0.0, hardMinutes = 0.0
    public var strengthMinutes = 0.0, mobilityMinutes = 0.0
    public var strengthDays = 0, mobilityDays = 0
    /// Aerobic workouts that were counted by their kind, because they have no heart rate.
    public var estimated = 0
    /// Mean of the days that have steps.
    public var stepsPerDay: Double?
    /// WHO rule: one hard minute counts as two easy minutes.
    public var aerobicCredit: Double { easyMinutes + 2 * hardMinutes }
}

public enum WeekMath {
    /// The same event from two recorders (the watch and Strava, for example) counts one time. The one with heart rate stays.
    public static func withoutDoubles(_ all: [WeekWorkout]) -> [WeekWorkout] {
        var kept: [WeekWorkout] = []
        for w in all.sorted(by: { ($0.hasHeart ? 0 : 1, -$0.minutes, $0.id) < ($1.hasHeart ? 0 : 1, -$1.minutes, $1.id) }) {
            let double = kept.contains { k in
                let overlap = min(k.end, w.end).timeIntervalSince(max(k.start, w.start)) / 60
                return k.kind == w.kind && StravaAPI.sameLength(k.minutes, w.minutes, overlap: overlap)
            }
            if !double { kept.append(w) }
        }
        return kept.sorted { $0.start < $1.start }
    }

    public static func summary(_ workouts: [WeekWorkout], steps: [Date: Double] = [:], in week: DateInterval,
                               calendar: Calendar = .current) -> WeekSummary {
        var s = WeekSummary()
        var strength = Set<Date>(), mobility = Set<Date>()
        for w in withoutDoubles(workouts) where w.start >= week.start && w.start < week.end {
            switch w.kind {
            case .aerobic:
                if let e = w.easyMinutes, let h = w.hardMinutes { s.easyMinutes += e; s.hardMinutes += h }
                else {
                    s.estimated += 1
                    if w.usuallyHard { s.hardMinutes += w.minutes } else { s.easyMinutes += w.minutes }
                }
            case .strength: s.strengthMinutes += w.minutes; strength.insert(calendar.startOfDay(for: w.start))
            case .mobility: s.mobilityMinutes += w.minutes; mobility.insert(calendar.startOfDay(for: w.start))
            }
        }
        s.strengthDays = strength.count; s.mobilityDays = mobility.count
        let days = steps.filter { $0.key >= week.start && $0.key < week.end && $0.value > 0 }.map(\.value)
        s.stepsPerDay = days.isEmpty ? nil : days.reduce(0, +) / Double(days.count)
        return s
    }
}
