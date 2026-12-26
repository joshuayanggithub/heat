import Foundation

// What Heat gives to other programs: one message for the user's own computer (a small receiver of your own),
// and CSV files. No GPS points are in either of them (GPX.swift makes those files).

public struct SyncSet: Codable, Equatable, Sendable {
    /// "normal" or "warmup" (the words of the Hevy export).
    public var type: String, kg: Double?, reps: Int?, seconds: Double?, effort: Double?
}
public struct SyncExercise: Codable, Equatable, Sendable { public var name: String, sets: [SyncSet] }
public struct SyncMove: Codable, Equatable, Sendable { public var name: String, sets: Int, seconds: Double, load: MoveLoad? }

public struct SyncWorkout: Codable, Equatable, Sendable {
    public var id: String, source: String, title: String, kind: String
    public var start: Date, end: Date
    public var exercises: [SyncExercise]?
    public var moves: [SyncMove]?
    public var kneePain: Int?, note: String?
    public var meters: Double?, kcal: Double?
    public init(id: String, source: String, title: String, kind: String, start: Date, end: Date, exercises: [SyncExercise]? = nil,
                moves: [SyncMove]? = nil, kneePain: Int? = nil, note: String? = nil, meters: Double? = nil, kcal: Double? = nil) {
        self.id = id; self.source = source; self.title = title; self.kind = kind; self.start = start; self.end = end
        self.exercises = exercises; self.moves = moves; self.kneePain = kneePain; self.note = note; self.meters = meters; self.kcal = kcal
    }
}

/// The complete state, not single changes: a lost or repeated message does no harm.
public struct HeatExport: Codable, Equatable, Sendable {
    public var version = 1
    public var timeZone: String, unit: String
    /// The sessions that were logged in Heat.
    public var sessions: [SyncWorkout]
    /// The other workouts in Apple Health. nil = could not be read now (the computer then keeps what it has).
    public var health: [SyncWorkout]?
    /// Day (yyyy-MM-dd) -> kg, percent and centimetres, by the names of `BodyMetric`.
    public var body: [String: [String: Double]]
    public var heightCm: Double?

    public init(strength: StrengthLog, mobility: MobilityLog, body: BodyLog, health: [SyncWorkout]?, timeZone: TimeZone = .current) {
        self.timeZone = timeZone.identifier; unit = strength.unit.rawValue
        sessions = (strength.sessions.compactMap(Self.workout) + mobility.sessions.map(Self.workout)).sorted { $0.start < $1.start }
        self.health = health
        var days: [String: [String: Double]] = [:]
        for e in body.entries { days[Self.day(e.date, timeZone), default: [:]].merge(e.values) { $1 } }
        self.body = days; heightCm = body.heightCm
    }

    static func workout(_ s: StrengthSession) -> SyncWorkout? {
        guard let end = s.end else { return nil }
        return SyncWorkout(id: s.id.uuidString, source: "Heat", title: s.title, kind: "Strength", start: s.start, end: end, exercises: s.items.map { i in
            SyncExercise(name: ExerciseCatalog.exercise(i.exerciseID)?.name ?? i.exerciseID, sets: i.sets.map {
                SyncSet(type: $0.warmup ? "warmup" : "normal", kg: $0.weightKg, reps: $0.reps > 0 ? $0.reps : nil, seconds: $0.seconds, effort: $0.effort)
            })
        }, note: s.note)
    }
    static func workout(_ s: MobilitySession) -> SyncWorkout {
        SyncWorkout(id: s.id.uuidString, source: "Heat", title: s.routineName ?? "Mobility", kind: "Mobility", start: s.start, end: s.end,
                    moves: s.items.map { SyncMove(name: MobilityCatalog.move($0.moveID)?.name ?? $0.moveID, sets: $0.sets, seconds: $0.seconds, load: $0.load) },
                    kneePain: s.kneePain, note: s.note)
    }

    static func day(_ d: Date, _ zone: TimeZone) -> String {
        var c = Calendar(identifier: .gregorian); c.timeZone = zone
        let x = c.dateComponents([.year, .month, .day], from: d)
        return String(format: "%04d-%02d-%02d", x.year!, x.month!, x.day!)
    }

    public func json() throws -> Data {
        let e = JSONEncoder(); e.dateEncodingStrategy = .iso8601; e.outputFormatting = [.sortedKeys]
        return try e.encode(self)
    }
}

/// CSV files (comma, a header line, points as decimal marks, times with their time zone).
public enum CSVExport {
    /// One text cell. A text that a spreadsheet would run as a formula gets a leading apostrophe.
    static func cell(_ s: String) -> String {
        let t = "=+-@\t\r".contains(s.first ?? "a") && Double(s) == nil ? "'" + s : s
        return t.contains(where: { ",\"\n\r".contains($0) }) ? "\"" + t.replacingOccurrences(of: "\"", with: "\"\"") + "\"" : t
    }
    static func number(_ v: Double?, _ places: Int = 2) -> String {
        guard let v, v.isFinite else { return "" }
        let s = String(format: "%.\(places)f", v)
        guard s.contains(".") else { return s }
        return String(s.reversed().drop { $0 == "0" }.drop { $0 == "." }.reversed())
    }
    static func table(_ head: [String], _ rows: [[String]]) -> String {
        ([head] + rows).map { $0.map(cell).joined(separator: ",") }.joined(separator: "\n") + "\n"
    }
    static func time(_ d: Date, _ zone: TimeZone) -> String {
        let f = ISO8601DateFormatter(); f.timeZone = zone; f.formatOptions = [.withInternetDateTime]; return f.string(from: d)
    }

    /// One line for each set. The columns are those of the Hevy export, so other programs can read it, and the effort.
    public static func strength(_ log: StrengthLog, zone: TimeZone = .current) -> String {
        let lb = log.unit == .lb
        return table(["title", "start_time", "end_time", "exercise_title", "set_index", "set_type", lb ? "weight_lbs" : "weight_kg", "reps", "duration_seconds", "rpe"],
              log.sessions.filter { $0.end != nil }.flatMap { s in s.items.flatMap { i in i.sets.enumerated().map { n, x in
                  [s.title, time(s.start, zone), time(s.end!, zone), ExerciseCatalog.exercise(i.exerciseID)?.name ?? i.exerciseID, String(n),
                   x.warmup ? "warmup" : "normal", number(x.weightKg.map(log.unit.fromKg)), x.reps > 0 ? String(x.reps) : "", number(x.seconds, 0), number(x.effort, 1)]
              } } })
    }
    public static func mobility(_ log: MobilityLog, zone: TimeZone = .current) -> String {
        table(["routine", "start_time", "end_time", "move", "sets", "seconds", "band", "weight_kg", "reps", "knee_pain", "note"], log.sessions.flatMap { s in s.items.map { i in
            [s.routineName ?? "", time(s.start, zone), time(s.end, zone), MobilityCatalog.move(i.moveID)?.name ?? i.moveID, String(i.sets), number(i.seconds, 0),
             i.load?.band?.title ?? "", number(i.load?.weightKg), i.load.map { String($0.reps) } ?? "",
             s.kneePain.map(String.init) ?? "", s.note ?? ""]
        } })
    }
    public static func body(_ log: BodyLog, zone: TimeZone = .current) -> String {
        table(["date"] + BodyMetric.allCases.map { $0.rawValue + ($0.kind == .weight ? "_kg" : $0.kind == .percent ? "_percent" : "_cm") },
              log.entries.map { e in [HeatExport.day(e.date, zone)] + BodyMetric.allCases.map { number(e[$0]) } })
    }
    public static func workouts(_ list: [SyncWorkout], zone: TimeZone = .current) -> String {
        table(["title", "kind", "start_time", "end_time", "minutes", "distance_km", "energy_kcal", "source"], list.map {
            [$0.title, $0.kind, time($0.start, zone), time($0.end, zone), number($0.end.timeIntervalSince($0.start) / 60, 1), number($0.meters.map { $0 / 1000 }, 3),
             number($0.kcal, 0), $0.source]
        })
    }
}

/// The address and the token of the user's computer, in one text: "https://computer.example:8382/heat#token".
public struct SyncTarget: Equatable, Sendable {
    public var url: URL, token: String
    public init?(_ text: String) {
        let parts = text.trimmingCharacters(in: .whitespacesAndNewlines).split(separator: "#", maxSplits: 1).map(String.init)
        guard parts.count == 2, parts[1].count >= 24, !parts[1].contains(where: { $0.isWhitespace }), let u = URL(string: parts[0]),
              u.scheme == "https", u.host() != nil, u.user == nil else { return nil }
        url = u; token = parts[1]
    }
    public func request(_ body: Data?) -> URLRequest {
        var r = URLRequest(url: url, timeoutInterval: 30)
        r.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")
        if let body { r.httpMethod = "POST"; r.httpBody = body; r.setValue("application/json", forHTTPHeaderField: "Content-Type") }
        return r
    }
}
