import Foundation

/// What the 3D figure of the Body tab shows, worked out from the numbers. It is an estimate, not a picture of the person.
public struct BodyShape: Equatable, Sendable {
    public var sex: BodySex
    public var heightCm: Double
    /// 0 = little muscle, 1 = very muscular (from the lean mass index).
    public var muscle: Double
    /// 0 = very lean, 1 = middle, 2 = high body fat.
    public var fat: Double
    /// How clearly the muscles show through the skin, 0 to 1.
    public var definition: Double
    /// Only the parts that have a tape number (cm).
    public var tape: [BodyMetric: Double]
    /// The volume of the body in litres, from weight and body fat (Siri: density = 495 / (fat + 450)). nil without a weight.
    public var litres: Double?
    /// Percent; a middle value when it is not known.
    public var bodyFat: Double
    /// True when the number is not known and a middle value is used.
    public var guessedFat: Bool, guessedMuscle: Bool, guessedHeight: Bool

    public init(_ s: BodyEntry, sex: BodySex, heightCm: Double?) {
        self.sex = sex
        let h = heightCm ?? (sex == .male ? 175 : 162)
        self.heightCm = h; guessedHeight = heightCm == nil
        func number(_ m: BodyMetric) -> Double? { s[m].flatMap { m.range.contains($0) ? $0 : nil } }
        var bf = number(.bodyFat)
        if bf == nil, heightCm != nil, let n = number(.neck), let w = number(.waist) {
            bf = BodyMath.tapeBodyFat(sex: sex, heightCm: h, neck: n, waist: w, hips: number(.hips))
        }
        guessedFat = bf == nil
        bodyFat = bf ?? (sex == .male ? 20 : 28)
        let f = bodyFat - (sex == .male ? 0 : 8)      // the same look needs about 8 points more in women
        fat = Self.line(f, [(6, 0), (20, 1), (40, 2)])
        definition = Self.line(f, [(7, 1), (12, 0.72), (17, 0.36), (24, 0.06), (30, 0)])
        litres = number(.weight).map { $0 * ((bf ?? 20) + 450) / 495 }
        if let w = number(.weight), heightCm != nil {
            let i = BodyMath.leanIndex(leanKg: BodyMath.leanMass(weightKg: w, bodyFat: bf ?? (sex == .male ? 20 : 28)), heightCm: h)
            muscle = sex == .male ? Self.line(i, [(16, 0), (25, 1)]) : Self.line(i, [(13, 0), (20.5, 1)])
            guessedMuscle = false
        } else { muscle = 0.35; guessedMuscle = true }
        tape = Dictionary(uniqueKeysWithValues: BodyMetric.tape.compactMap { m in number(m).map { (m, $0) } })
    }

    /// The goal: the wanted numbers. Weight and body fat that the goal does not name stay as they are now. Tape numbers
    /// stay only if the weight and the body fat of the goal are the same as now; otherwise the shape decides.
    public static func goal(_ goal: BodyEntry, now: BodyEntry, sex: BodySex, heightCm: Double?) -> BodyShape {
        let changed = [BodyMetric.weight, .bodyFat].contains { m in goal[m].map { abs($0 - (now[m] ?? -1)) > 0.05 } ?? false }
        var e = BodyEntry(date: goal.date)
        for m in BodyMetric.allCases { e[m] = goal[m] ?? (m.kind == .length && changed ? nil : now[m]) }
        return BodyShape(e, sex: sex, heightCm: heightCm)
    }

    /// The same body in a mirror: left and right change places.
    public var mirrored: BodyShape {
        var s = self
        for (l, r) in [(BodyMetric.leftArm, BodyMetric.rightArm), (.leftForearm, .rightForearm), (.leftThigh, .rightThigh), (.leftCalf, .rightCalf)] {
            s.tape[l] = tape[r]; s.tape[r] = tape[l]
        }
        return s
    }

    /// The girth (cm) of the muscle and bone below the fat of the skin. The fat is thickest at the waist and the hips.
    public static func muscleGirth(_ girth: Double, _ part: BodyMetric, bodyFat: Double) -> Double {
        let cmForEachPercent: Double
        switch part {
        case .waist: cmForEachPercent = 0.10
        case .hips: cmForEachPercent = 0.08
        case .leftThigh, .rightThigh, .chest: cmForEachPercent = 0.05
        case .leftArm, .rightArm, .leftCalf, .rightCalf, .shoulders: cmForEachPercent = 0.035
        default: cmForEachPercent = 0.02
        }
        return max(girth * 0.6, girth - 2 * .pi * cmForEachPercent * bodyFat)
    }

    /// Straight lines between points; outside the points the end value.
    static func line(_ x: Double, _ p: [(Double, Double)]) -> Double {
        guard let a = p.first, let b = p.last else { return 0 }
        if x <= a.0 { return a.1 }
        if x >= b.0 { return b.1 }
        let i = p.firstIndex { $0.0 >= x }!
        return p[i - 1].1 + (p[i].1 - p[i - 1].1) * (x - p[i - 1].0) / (p[i].0 - p[i - 1].0)
    }
}
