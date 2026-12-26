import Foundation

// Strength data between the iPhone and the watch. Each side sends its present state (WatchConnectivity's application
// context), never single events: a lost or repeated delivery changes nothing.
//   iPhone -> watch: the last sets of each exercise, the unit, the rest times, its open session, and the ids of the sessions it has.
//   watch -> iPhone: the finished sessions that the iPhone has not confirmed yet, and its open session.
// A session that starts on the second device joins the open session of the first one (the same id). So one workout is one
// session and one Apple Health workout, also when both devices log sets. When one device ends it, it ends on both.
public extension StrengthLog {
    /// What the watch needs. Each exercise stays only in the last session that has it, so the message is small
    /// (WatchConnectivity refuses more than about 65 kB).
    func forWatch(maxExercises: Int = 40) -> StrengthLog {
        var out = StrengthLog(), seen = Set<String>()
        out.unit = unit; out.routines = routines; out.restSeconds = restSeconds; out.exchanged = Array(exchanged.suffix(100))
        out.draft = draft; out.finished = sessions.suffix(20).map(\.id)
        for s in sessions.sorted(by: { $0.start > $1.start }) where seen.count < maxExercises {
            var t = s
            t.items = s.items.filter { !seen.contains($0.exerciseID) && !$0.sets.isEmpty }
            t.note = nil; t.removed = nil; t.mergedIDs = nil
            for i in t.items { seen.insert(i.exerciseID) }
            if !t.items.isEmpty { out.sessions.append(t) }
        }
        out.sessions.sort { $0.start < $1.start }
        return out
    }

    /// Watch: the sessions that wait for the iPhone.
    var unconfirmed: [StrengthSession] { sessions.filter { pending.contains($0.id) && $0.end != nil } }

    /// Watch: takes the state of the iPhone. The open session and the sessions that the iPhone does not have stay.
    /// Returns the end time if the iPhone finished the session that is open here: then the watch must finish it too.
    @discardableResult
    mutating func takeFromPhone(_ phone: StrengthLog) -> Date? {
        exchanged = phone.exchanged; pending.removeAll { phone.exchanged.contains($0) }
        let mine = unconfirmed, ids = Set(mine.map(\.id))
        sessions = (phone.sessions.filter { !ids.contains($0.id) } + mine).sorted { $0.start < $1.start }
        unit = phone.unit; restSeconds = phone.restSeconds; routines = phone.routines
        other = nil
        if let p = phone.draft {
            if draft?.id == p.id { draft?.merge(p) } else if !ids.contains(p.id), !exchanged.contains(p.id) { other = p }
        }
        guard let d = draft, phone.finished.contains(d.id) else { return nil }
        let there = phone.sessions.first { $0.id == d.id }
        if var t = there { t.end = nil; draft?.merge(t) }
        // It is open here now, so it must not also stand in the list of finished sessions.
        sessions.removeAll { $0.id == d.id }
        return there?.end ?? d.lastActivity
    }

    @discardableResult
    mutating func takeFromWatch(_ list: [StrengthSession], open: StrengthSession? = nil) -> [StrengthSession] {
        var old: [UUID: UUID] = [:]
        return takeFromWatch(list, open: open, replaced: &old)
    }

    /// iPhone: takes finished sessions and the open session from the watch. Returns the sessions that are new or that were
    /// closed by the watch. `replaced`: session id -> the workout that the iPhone had saved before the better one of the watch came.
    mutating func takeFromWatch(_ list: [StrengthSession], open: StrengthSession?, replaced: inout [UUID: UUID]) -> [StrengthSession] {
        var new: [StrengthSession] = []
        for s in list where s.end != nil {
            if exchanged.contains(s.id) {
                if let w = s.workoutID, let i = sessions.firstIndex(where: { $0.id == s.id || $0.mergedIDs?.contains(s.id) == true }) {
                    if sessions[i].workoutID == nil { sessions[i].workoutID = w }
                    else if sessions[i].id == s.id, sessions[i].workoutID != w { replaced[s.id] = sessions[i].workoutID; sessions[i].workoutID = w }
                }
                continue
            }
            exchanged.append(s.id)
            if var d = draft, d.id == s.id {                              // the watch ended the shared session
                d.merge(s); d.end = max(s.end!, d.lastActivity); d.workoutID = s.workoutID
                d.items.removeAll { $0.sets.isEmpty }
                draft = nil
                if !d.items.isEmpty { sessions.append(d); new.append(d) }
            } else if let i = sessions.firstIndex(where: { $0.id == s.id }) ?? sessions.firstIndex(where: { Self.sameWorkout($0, s) }) {
                sessions[i].merge(s)
                if s.id != sessions[i].id { sessions[i].mergedIDs = (sessions[i].mergedIDs ?? []) + [s.id] }
                if let w = s.workoutID {
                    if let before = sessions[i].workoutID, before != w { replaced[sessions[i].id] = before }
                    sessions[i].workoutID = w
                }
            } else if let d = draft, Self.sameWorkout(d, s) {              // both were started without a connection
                draft!.merge(s); draft!.workoutID = s.workoutID; draft!.mergedIDs = (d.mergedIDs ?? []) + [s.id]
            } else {
                sessions.append(s); new.append(s)
            }
        }
        sessions.sort { $0.start < $1.start }
        other = nil
        if let o = open {
            if draft?.id == o.id { draft?.merge(o) } else if !sessions.contains(where: { $0.id == o.id }), !exchanged.contains(o.id) { other = o }
        }
        return new
    }

    /// Two sessions that overlap for more than half of the shorter one.
    private static func sameWorkout(_ a: StrengthSession, _ b: StrengthSession) -> Bool {
        let ea = a.end ?? a.lastActivity.addingTimeInterval(300), eb = b.end ?? b.lastActivity.addingTimeInterval(300)
        let both = min(ea, eb).timeIntervalSince(max(a.start, b.start))
        return both > 0.5 * min(ea.timeIntervalSince(a.start), eb.timeIntervalSince(b.start)) && both > 0
    }

    /// Exercise ids by last use, the newest first.
    var recentExerciseIDs: [String] {
        var out: [String] = []
        for s in sessions.sorted(by: { $0.start > $1.start }) { for i in s.items where !out.contains(i.exerciseID) { out.append(i.exerciseID) } }
        return out
    }
}
