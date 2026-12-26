import Foundation

// The Body section: height, weight, body fat and tape measurements over time, and a goal physique.
// Stored in centimetres and kilograms; the units are only for entry and display.

public enum LengthUnit: String, Codable, Sendable, CaseIterable, Identifiable {
    case inch = "in", cm
    public var id: String { rawValue }
    public func fromCm(_ cm: Double) -> Double { self == .cm ? cm : cm / 2.54 }
    public func toCm(_ v: Double) -> Double { self == .cm ? v : v * 2.54 }
    public func number(cm: Double) -> String {
        let v = (fromCm(cm) * 10).rounded() / 10
        return v == v.rounded() ? String(Int(v)) : String(format: "%.1f", v)
    }
    public func text(cm: Double) -> String { "\(number(cm: cm)) \(rawValue)" }
}

/// Every number of the Body section that can be entered.
public enum BodyMetric: String, Codable, Sendable, CaseIterable, Identifiable {
    case weight, bodyFat, neck, shoulders, chest, waist, hips
    case leftArm, rightArm, leftForearm, rightForearm, leftThigh, rightThigh, leftCalf, rightCalf
    public var id: String { rawValue }

    public enum Kind: Sendable { case weight, percent, length }
    public var kind: Kind { self == .weight ? .weight : self == .bodyFat ? .percent : .length }
    public static let tape: [BodyMetric] = allCases.filter { $0.kind == .length }

    public var title: String {
        switch self {
        case .weight: return "Weight"
        case .bodyFat: return "Body fat"
        case .neck: return "Neck"
        case .shoulders: return "Shoulders"
        case .chest: return "Chest"
        case .waist: return "Waist"
        case .hips: return "Hips"
        case .leftArm: return "Left upper arm"
        case .rightArm: return "Right upper arm"
        case .leftForearm: return "Left forearm"
        case .rightForearm: return "Right forearm"
        case .leftThigh: return "Left thigh"
        case .rightThigh: return "Right thigh"
        case .leftCalf: return "Left calf"
        case .rightCalf: return "Right calf"
        }
    }

    /// Where the tape goes. The same place each time makes the graph correct.
    public var how: String? {
        switch self {
        case .weight: return "In the morning, before food."
        case .bodyFat: return "From a scale, a scan or calipers. Use the same method each time."
        case .neck: return "Below the Adam's apple. The tape goes a little down to the front."
        case .shoulders: return "Around the widest part of the shoulders, with the arms down."
        case .chest: return "At the height of the nipples, at the end of a normal breath out."
        case .waist: return "At the height of the navel. Do not pull the belly in."
        case .hips: return "Around the widest part of the buttocks, with the feet together."
        case .leftArm, .rightArm: return "The thickest part of the upper arm, with the muscle tight."
        case .leftForearm, .rightForearm: return "The thickest part of the forearm, with the arm down."
        case .leftThigh, .rightThigh: return "In the middle between the hip crease and the knee, standing."
        case .leftCalf, .rightCalf: return "The thickest part of the calf, standing."
        }
    }

    /// Values outside this range are typing errors (kg, % or cm).
    public var range: ClosedRange<Double> {
        switch self {
        case .weight: return 25...350
        case .bodyFat: return 2...70
        case .neck: return 20...80
        case .shoulders, .chest, .waist, .hips: return 40...250
        case .leftArm, .rightArm, .leftForearm, .rightForearm: return 12...80
        case .leftThigh, .rightThigh, .leftCalf, .rightCalf: return 15...120
        }
    }
}

/// One day of measurements. Only the entered values are there.
public struct BodyEntry: Identifiable, Hashable, Codable, Sendable {
    public var id: UUID
    public var date: Date
    /// kg, % or cm, by `BodyMetric.rawValue`.
    public var values: [String: Double]
    public init(id: UUID = UUID(), date: Date, values: [BodyMetric: Double] = [:]) {
        self.id = id; self.date = date
        self.values = Dictionary(uniqueKeysWithValues: values.map { ($0.key.rawValue, $0.value) })
    }
    public subscript(_ m: BodyMetric) -> Double? {
        get { values[m.rawValue] }
        set { values[m.rawValue] = newValue }
    }
}

public enum BodySex: String, Codable, Sendable, CaseIterable, Identifiable {
    case male, female
    public var id: String { rawValue }
}

public struct BodyPoint: Equatable, Sendable {
    public var date: Date
    public var value: Double
}

public struct BodyLog: Codable, Equatable, Sendable {
    public var entries: [BodyEntry] = []
    public var heightCm: Double?
    /// Only for the tape estimate of body fat and the form of the figure.
    public var sex: BodySex = .male
    public var lengthUnit: LengthUnit = .inch
    public var goal: BodyEntry?

    public init() {}
    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        entries = try c.decodeIfPresent([BodyEntry].self, forKey: .entries) ?? []
        heightCm = try c.decodeIfPresent(Double.self, forKey: .heightCm)
        sex = try c.decodeIfPresent(BodySex.self, forKey: .sex) ?? .male
        lengthUnit = try c.decodeIfPresent(LengthUnit.self, forKey: .lengthUnit) ?? .inch
        goal = try c.decodeIfPresent(BodyEntry.self, forKey: .goal)
    }

    public static func read(_ url: URL) -> BodyLog { LogFile.read(url, empty: BodyLog()) }
    public func write(_ url: URL) throws {
        let e = JSONEncoder()
        e.dateEncodingStrategy = .iso8601
        e.outputFormatting = [.sortedKeys]
        try e.encode(self).write(to: url, options: .atomic)
    }

    /// Adds a day, or changes it when the id is known. An entry without values is not kept.
    public mutating func save(_ entry: BodyEntry) {
        entries.removeAll { $0.id == entry.id }
        if !entry.values.isEmpty { entries.append(entry) }
        entries.sort { $0.date < $1.date }
    }
    public mutating func delete(_ id: UUID) { entries.removeAll { $0.id == id } }

    public func series(_ m: BodyMetric) -> [BodyPoint] {
        entries.compactMap { e in e[m].map { BodyPoint(date: e.date, value: $0) } }
    }

    /// The body on a date: for each number the last value up to that date (a day need not have all numbers).
    public func state(at date: Date = .distantFuture) -> BodyEntry {
        var out = BodyEntry(date: min(date, entries.last?.date ?? date))
        for e in entries where e.date <= date { for (k, v) in e.values { out.values[k] = v } }
        return out
    }

    /// The user's body for the exercise figure. nil until there is a height with a weight, or a tape number: then the standard figure shows.
    public var ownShape: BodyShape? {
        let s = state()
        let shape = BodyShape(s, sex: sex, heightCm: heightCm)
        return (heightCm != nil && !shape.guessedMuscle) || !shape.tape.isEmpty ? shape : nil
    }

    /// Lean mass for each day that has weight, with the last known body fat.
    public var leanSeries: [BodyPoint] {
        entries.compactMap { e in
            guard let w = e[.weight], let f = state(at: e.date)[.bodyFat] else { return nil }
            return BodyPoint(date: e.date, value: BodyMath.leanMass(weightKg: w, bodyFat: f))
        }
    }
}

public enum BodyMath {
    public static func leanMass(weightKg: Double, bodyFat: Double) -> Double { weightKg * (1 - bodyFat / 100) }

    /// Lean mass divided by height squared (kg/m²).
    public static func leanIndex(leanKg: Double, heightCm: Double) -> Double { leanKg / pow(heightCm / 100, 2) }

    /// Body fat from tape measurements (US Navy method, Hodgdon and Beckett 1984; cm). For one person it can be wrong
    /// by about 3 to 4 points. nil if the numbers cannot be correct.
    public static func tapeBodyFat(sex: BodySex, heightCm: Double, neck: Double, waist: Double, hips: Double?) -> Double? {
        let v: Double
        switch sex {
        case .male:
            guard waist - neck > 5, heightCm > 100 else { return nil }
            v = 495 / (1.0324 - 0.19077 * log10(waist - neck) + 0.15456 * log10(heightCm)) - 450
        case .female:
            guard let hips, waist + hips - neck > 20, heightCm > 100 else { return nil }
            v = 495 / (1.29579 - 0.35004 * log10(waist + hips - neck) + 0.22100 * log10(heightCm)) - 450
        }
        return (2...70).contains(v) ? v : nil
    }

    /// How much of the way from the first value to the goal is done, 0 to 1. nil when start and goal are the same.
    public static func progress(first: Double, now: Double, goal: Double) -> Double? {
        abs(goal - first) < 0.05 ? nil : min(1, max(0, (now - first) / (goal - first)))
    }
}
