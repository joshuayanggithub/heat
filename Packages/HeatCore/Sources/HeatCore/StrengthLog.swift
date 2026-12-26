import Foundation

/// The user's own list of exercises, for a session that is done again and again.
public struct StrengthRoutine: Identifiable, Hashable, Codable, Sendable {
    public var id: UUID
    public var name: String
    public var exerciseIDs: [String]
    public init(id: UUID = UUID(), name: String, exerciseIDs: [String]) { self.id = id; self.name = name; self.exerciseIDs = exerciseIDs }
}

/// All strength data of the user: the finished sessions, the session in progress and the settings.
/// A value type with no screen code, so that every rule can be tested on the Mac. The data stays on the phone.
public struct StrengthLog: Codable, Equatable, Sendable {
    public var sessions: [StrengthSession] = []
    /// The session that is open now. It is saved after each change, so that a stopped app loses nothing.
    public var draft: StrengthSession?
    public var unit: WeightUnit = .lb
    /// The user's own rest times, by exercise id (seconds).
    public var restSeconds: [String: Double] = [:]
    /// iPhone: ids of the sessions that came from the watch. They stay here after a delete, so that a session
    /// that the user deleted does not come back. Watch: ids that the iPhone confirmed.
    public var exchanged: [UUID] = []
    public var routines: [StrengthRoutine] = []
    /// The session that is open on the other device. A new session here joins it.
    public var other: StrengthSession?
    /// Watch: sessions that were finished here and that the iPhone has not confirmed.
    public var pending: [UUID] = []
    /// Only in the message to the watch: the newest sessions that are finished on the iPhone.
    public var finished: [UUID] = []

    public init() {}

    // Older files can have fewer fields.
    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        sessions = try c.decodeIfPresent([StrengthSession].self, forKey: .sessions) ?? []
        draft = try c.decodeIfPresent(StrengthSession.self, forKey: .draft)
        unit = try c.decodeIfPresent(WeightUnit.self, forKey: .unit) ?? .lb
        restSeconds = try c.decodeIfPresent([String: Double].self, forKey: .restSeconds) ?? [:]
        exchanged = try c.decodeIfPresent([UUID].self, forKey: .exchanged) ?? []
        routines = try c.decodeIfPresent([StrengthRoutine].self, forKey: .routines) ?? []
        other = try c.decodeIfPresent(StrengthSession.self, forKey: .other)
        // A file from before this field: all finished sessions that the iPhone has not confirmed.
        pending = try c.decodeIfPresent([UUID].self, forKey: .pending)
            ?? sessions.filter { s in s.end != nil && !exchanged.contains(s.id) }.map(\.id)
        finished = try c.decodeIfPresent([UUID].self, forKey: .finished) ?? []
    }

    // MARK: File

    public static func read(_ url: URL) -> StrengthLog {
        LogFile.read(url, empty: StrengthLog())
    }

    /// Writes the whole log. The old file stays whole if the write fails (atomic write).
    public func write(_ url: URL) throws {
        let e = JSONEncoder()
        e.dateEncodingStrategy = .iso8601
        e.outputFormatting = [.sortedKeys]
        try e.encode(self).write(to: url, options: .atomic)
    }

    // MARK: The session in progress

    public mutating func start(now: Date, title: String = "Strength") {
        guard draft == nil else { return }
        if var o = other, !o.isStale(now: now) { o.end = nil; draft = o; other = nil }       // the same workout, on two devices
        else { draft = StrengthSession(title: title, start: now) }
    }

    /// Adds an exercise to the open session. The same exercise is not added two times.
    @discardableResult
    public mutating func addExercise(_ exerciseID: String) -> UUID? {
        guard var d = draft else { return nil }
        if let have = d.items.first(where: { $0.exerciseID == exerciseID }) { return have.id }
        let item = LoggedExercise(exerciseID: exerciseID)
        d.items.append(item)
        draft = d
        return item.id
    }

    public mutating func removeExercise(_ itemID: UUID) {
        let gone = draft?.removed ?? [], sets = draft?.items.first { $0.id == itemID }?.sets.map(\.id) ?? []
        draft?.removed = gone + sets + [itemID]
        draft?.items.removeAll { $0.id == itemID }
    }

    public mutating func addSet(_ set: SetEntry, to itemID: UUID) {
        guard let i = draft?.items.firstIndex(where: { $0.id == itemID }) else { return }
        draft?.items[i].sets.append(set)
    }

    /// Corrects a set of the open session. The corrected set gets a new id and the old one counts as removed, so that
    /// the other device takes the correction (a merge never changes a set that it knows).
    public mutating func updateSet(_ set: SetEntry, in itemID: UUID) {
        guard let i = draft?.items.firstIndex(where: { $0.id == itemID }),
              let j = draft?.items[i].sets.firstIndex(where: { $0.id == set.id }), draft?.items[i].sets[j] != set else { return }
        var new = set; new.id = UUID()
        let gone = draft?.removed ?? []
        draft?.items[i].sets[j] = new
        draft?.removed = gone + [set.id]
    }

    /// Corrects or deletes (nil) a set of a finished session. The last set of a session cannot be deleted here.
    public mutating func updateSet(_ setID: UUID, in sessionID: UUID, to set: SetEntry?) {
        guard let s = sessions.firstIndex(where: { $0.id == sessionID }),
              let i = sessions[s].items.firstIndex(where: { $0.sets.contains { $0.id == setID } }),
              let j = sessions[s].items[i].sets.firstIndex(where: { $0.id == setID }) else { return }
        if var n = set { n.id = setID; sessions[s].items[i].sets[j] = n; return }
        guard sessions[s].items.reduce(0, { $0 + $1.sets.count }) > 1 else { return }
        sessions[s].items[i].sets.remove(at: j)
        if sessions[s].items[i].sets.isEmpty { sessions[s].items.remove(at: i) }
    }

    // MARK: Routines

    public mutating func save(_ routine: StrengthRoutine) {
        guard !routine.exerciseIDs.isEmpty else { return }
        if let i = routines.firstIndex(where: { $0.id == routine.id }) { routines[i] = routine } else { routines.append(routine) }
    }
    public mutating func deleteRoutine(_ id: UUID) { routines.removeAll { $0.id == id } }

    /// Opens a session with the exercises of a routine (no sets yet).
    public mutating func start(_ routine: StrengthRoutine, now: Date) {
        guard draft == nil else { return }
        start(now: now, title: routine.name)
        for id in routine.exerciseIDs { addExercise(id) }
    }

    public mutating func removeSet(_ setID: UUID, in itemID: UUID) {
        guard let i = draft?.items.firstIndex(where: { $0.id == itemID }) else { return }
        draft?.items[i].sets.removeAll { $0.id == setID }
        let gone = draft?.removed ?? []
        draft?.removed = gone + [setID]
    }

    /// Closes the open session and keeps it, without the exercises that have no sets.
    /// A session with no sets at all is not kept. Returns the kept session.
    @discardableResult
    public mutating func finish(now: Date, onWatch: Bool = false) -> StrengthSession? {
        guard var d = draft else { return nil }
        draft = nil
        d.items.removeAll { $0.sets.isEmpty }
        guard !d.items.isEmpty else { return nil }
        let lastSet = d.items.flatMap(\.sets).compactMap(\.at).max()
        // Finished long after the last set (the user forgot it): the workout ended soon after that set.
        // The watch records the heart rate during that time, so it waits longer.
        if let lastSet, now.timeIntervalSince(lastSet) > (onWatch ? 3 * 3600 : 45 * 60) { d.end = lastSet.addingTimeInterval(120) }
        else { d.end = max(now, lastSet ?? now, d.start) }
        if onWatch { pending.append(d.id) }
        sessions.append(d)
        sessions.sort { $0.start < $1.start }
        return d
    }

    public mutating func discardDraft() { draft = nil }

    public mutating func delete(_ sessionID: UUID) {
        sessions.removeAll { $0.id == sessionID }
    }

    /// Links a session to the one workout in Apple Health that stands for it.
    public mutating func setWorkout(_ workoutID: UUID, for sessionID: UUID) {
        guard let i = sessions.firstIndex(where: { $0.id == sessionID }) else { return }
        sessions[i].workoutID = workoutID
    }

    // MARK: Help for the next set

    /// The sets of this exercise from the last finished session ("last time").
    public func lastTime(_ exerciseID: String, before date: Date) -> LoggedExercise? {
        StrengthMath.lastTime(exerciseID, in: sessions, before: date)
    }

    /// What the entry fields show for the next set: the set before it in this session, or the set with the
    /// same number from last time. The user then changes only what is different.
    public func suggestion(for itemID: UUID) -> SetEntry? {
        guard let d = draft, let item = d.items.first(where: { $0.id == itemID }) else { return nil }
        let last = lastTime(item.exerciseID, before: d.start)?.sets ?? []
        let template: SetEntry?
        if let previous = item.sets.last {
            let n = item.sets.count
            // After the warm-up sets of last time, follow last time; otherwise repeat the set before.
            template = n < last.count && last[n].warmup == false && previous.warmup ? last[n] : previous
        } else {
            template = last.first
        }
        guard let t = template else { return nil }
        return SetEntry(reps: t.reps, weightKg: t.weightKg, seconds: t.seconds, warmup: item.sets.isEmpty ? t.warmup : false)
    }

    /// Copies the exercises of the last finished session into a new open session (no sets, only the list).
    public mutating func startLikeLast(now: Date) {
        guard draft == nil else { return }
        start(now: now, title: sessions.last?.title ?? "Strength")
        for item in sessions.last?.items ?? [] { addExercise(item.exerciseID) }
    }

    // MARK: Rest

    /// Seconds of rest after a set: the user's value, or 150 s for barbell lifts and 90 s for the others.
    public func rest(for exercise: Exercise) -> Double {
        restSeconds[exercise.id] ?? (exercise.equipment == .barbell ? 150 : 90)
    }
}

/// The rest clock between sets. It keeps only the end time, so it stays correct when the app is in the background.
public struct RestTimer: Codable, Equatable, Sendable {
    public var endsAt: Date?
    public var total: Double = 0

    public init() {}

    public mutating func start(seconds: Double, now: Date) {
        total = max(0, seconds)
        endsAt = now.addingTimeInterval(total)
    }

    public mutating func add(_ seconds: Double, now: Date) {
        guard let e = endsAt, e > now else { return }
        endsAt = max(now, e.addingTimeInterval(seconds))
        total = max(0, total + seconds)
    }

    public mutating func stop() { endsAt = nil }

    public func remaining(now: Date) -> Double {
        guard let e = endsAt else { return 0 }
        return max(0, e.timeIntervalSince(now))
    }

    public func isRunning(now: Date) -> Bool { remaining(now: now) > 0 }

    /// "1:30"
    public func text(now: Date) -> String {
        let s = Int(remaining(now: now).rounded(.up))
        return "\(s / 60):" + String(format: "%02d", s % 60)
    }
}

public extension WeightUnit {
    /// Reads what the user typed ("135", "137.5", "61,2"). Nil if it is not a weight from 0 to 2000.
    func kg(fromText text: String) -> Double? {
        let t = text.trimmingCharacters(in: .whitespaces).replacingOccurrences(of: ",", with: ".")
        guard let v = Double(t), v >= 0, v <= 2000 else { return nil }
        return toKg(v)
    }

    /// The usual smallest change of load: 5 lb or 2.5 kg.
    var step: Double { self == .lb ? 5 : 2.5 }
}

public extension WeightUnit {
    /// One set as text: "225 lb × 5", "× 12", "+25 lb × 8", "40 lb help × 6", "45 s", "45 s · 50 lb".
    func setText(_ set: SetEntry, measure: SetMeasure) -> String {
        numbers(set, measure: measure) + (set.effort.map { " · effort \($0 == $0.rounded() ? String(Int($0)) : String($0))" } ?? "")
    }

    private func numbers(_ set: SetEntry, measure: SetMeasure) -> String {
        let weight = (set.weightKg ?? 0) > 0 ? text(kg: set.weightKg!) : nil
        switch measure {
        case .weightReps:
            return weight.map { "\($0) × \(set.reps)" } ?? "× \(set.reps)"
        case .bodyweightReps:
            return weight.map { "+\($0) × \(set.reps)" } ?? "× \(set.reps)"
        case .assistedReps:
            return weight.map { "\($0) help × \(set.reps)" } ?? "× \(set.reps)"
        case .timed:
            let s = "\(Int((set.seconds ?? 0).rounded())) s"
            return weight.map { "\(s) · \($0)" } ?? s
        }
    }
}

/// Reads the log files of the app.
public enum LogFile {
    /// A file that cannot be read is copied to `<name>.unreadable-<time>` first, because the next change
    /// writes over the file. So a damaged log is never lost without a copy.
    public static func read<T: Decodable>(_ url: URL, empty: T) -> T {
        guard FileManager.default.fileExists(atPath: url.path) else { return empty }
        let d = JSONDecoder()
        d.dateDecodingStrategy = .iso8601
        if let data = try? Data(contentsOf: url), let log = try? d.decode(T.self, from: data) { return log }
        try? FileManager.default.copyItem(at: url, to: url.appendingPathExtension("unreadable-\(Int(Date().timeIntervalSince1970))"))
        return empty
    }
}
