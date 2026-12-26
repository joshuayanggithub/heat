import XCTest
@testable import HeatCore

final class WatchExchangeTests: XCTestCase {
    let t0 = Date(timeIntervalSince1970: 1_800_000_000)
    func session(_ day: Double, _ ids: [String], kg: Double = 100) -> StrengthSession {
        let s = t0.addingTimeInterval(day * 86_400)
        return StrengthSession(start: s, end: s.addingTimeInterval(3000),
                               items: ids.map { LoggedExercise(exerciseID: $0, sets: (0..<4).map { _ in SetEntry(reps: 5, weightKg: kg, at: s) }) })
    }

    func testAFullExchange() {
        var phone = StrengthLog(), watch = StrengthLog()
        phone.unit = .kg
        phone.sessions = [session(0, ["back-squat", "pull-up"], kg: 90), session(3, ["back-squat"], kg: 95)]
        watch.takeFromPhone(phone.forWatch())
        XCTAssertEqual(watch.unit, .kg)
        XCTAssertTrue(watch.unconfirmed.isEmpty, "sessions of the iPhone do not go back")
        XCTAssertEqual(watch.recentExerciseIDs, ["back-squat", "pull-up"])
        // a session on the watch: the entry fields show the last weight
        watch.start(now: t0.addingTimeInterval(5 * 86_400))
        let item = watch.addExercise("back-squat")!
        XCTAssertEqual(watch.suggestion(for: item)?.weightKg, 95)
        watch.addSet(SetEntry(reps: 5, weightKg: 97.5), to: item)
        let done = watch.finish(now: t0.addingTimeInterval(5 * 86_400 + 1800), onWatch: true)!
        XCTAssertEqual(watch.unconfirmed.map(\.id), [done.id])
        // a message from before the session must not remove it
        watch.takeFromPhone(phone.forWatch())
        XCTAssertEqual(watch.unconfirmed.map(\.id), [done.id])
        XCTAssertEqual(phone.takeFromWatch(watch.unconfirmed).map(\.id), [done.id])
        XCTAssertEqual(phone.takeFromWatch(watch.unconfirmed), [], "the same message again adds nothing")
        XCTAssertEqual(phone.sessions.count, 3)
        // deleted on the iPhone: it does not come back
        phone.delete(done.id)
        XCTAssertEqual(phone.takeFromWatch([done]), [])
        XCTAssertEqual(phone.sessions.count, 2)
        watch.takeFromPhone(phone.forWatch())
        XCTAssertTrue(watch.unconfirmed.isEmpty)
    }

    func testTheOpenSessionStaysAndALateWorkoutIDIsTaken() {
        var watch = StrengthLog(), phone = StrengthLog()
        watch.start(now: t0); watch.addExercise("pull-up")
        watch.takeFromPhone(phone.forWatch())
        XCTAssertEqual(watch.draft?.items.count, 1)
        var s = session(1, ["pull-up"])
        phone.takeFromWatch([s]); s.workoutID = UUID(); phone.takeFromWatch([s])
        XCTAssertEqual(phone.sessions[0].workoutID, s.workoutID)
    }

    /// Sets on the iPhone, heart rate and one set on the watch: one session, one workout.
    func testBothDevicesShareOneSession() {
        var phone = StrengthLog(), watch = StrengthLog()
        func at(_ m: Double) -> Date { t0.addingTimeInterval(m * 60) }
        phone.start(now: at(0)); let p = phone.addExercise("back-squat")!
        let a = SetEntry(reps: 5, weightKg: 100, at: at(2)), wrong = SetEntry(reps: 50, weightKg: 100, at: at(3))
        phone.addSet(a, to: p); phone.addSet(wrong, to: p)
        watch.takeFromPhone(phone.forWatch())
        XCTAssertNil(watch.draft, "the watch waits for a tap")
        watch.start(now: at(4))
        XCTAssertEqual(watch.draft?.id, phone.draft?.id)
        XCTAssertEqual(watch.draft?.items.first?.sets.count, 2)
        phone.removeSet(wrong.id, in: p)
        watch.addSet(SetEntry(reps: 5, weightKg: 100, at: at(6)), to: watch.draft!.items[0].id)
        XCTAssertNil(watch.takeFromPhone(phone.forWatch()))
        XCTAssertEqual(watch.draft?.items[0].sets.map(\.reps), [5, 5], "a removed set is removed on both")
        let row = phone.addExercise("pull-up")!                 // an exercise that is removed does not come back
        watch.takeFromPhone(phone.forWatch()); XCTAssertEqual(watch.draft?.items.count, 2)
        phone.removeExercise(row)
        phone.takeFromWatch([], open: watch.draft); XCTAssertEqual(phone.draft?.items.count, 1)
        watch.takeFromPhone(phone.forWatch()); XCTAssertEqual(watch.draft?.items.count, 1)
        XCTAssertEqual(phone.draft?.items[0].sets.count, 2, "the iPhone shows the set of the watch")
        // the iPhone ends it and saves its own workout; the watch follows and its workout replaces that one
        let done = phone.finish(now: at(10))!, own = UUID(), better = UUID()
        phone.setWorkout(own, for: done.id)
        let end = watch.takeFromPhone(phone.forWatch())
        XCTAssertEqual(end, at(10))
        let w = watch.finish(now: end!, onWatch: true)!
        watch.setWorkout(better, for: w.id)
        XCTAssertEqual(watch.unconfirmed.count, 1)
        var old: [UUID: UUID] = [:]
        XCTAssertEqual(phone.takeFromWatch(watch.unconfirmed, open: watch.draft, replaced: &old), [])
        XCTAssertEqual(old, [done.id: own])
        XCTAssertEqual(phone.sessions.map(\.workoutID), [better])
        XCTAssertEqual(phone.sessions[0].items[0].sets.count, 2)
        watch.takeFromPhone(phone.forWatch())
        XCTAssertTrue(watch.unconfirmed.isEmpty); XCTAssertNil(watch.other); XCTAssertEqual(watch.sessions.count, 1)
    }

    func testTheWatchEndsTheSharedSession() {
        var phone = StrengthLog(), watch = StrengthLog()
        watch.start(now: t0)
        phone.takeFromWatch([], open: watch.draft)
        phone.start(now: t0.addingTimeInterval(60))
        XCTAssertEqual(phone.draft?.id, watch.draft?.id)
        phone.addSet(SetEntry(reps: 8, at: t0.addingTimeInterval(120)), to: phone.addExercise("pull-up")!)
        watch.takeFromPhone(phone.forWatch())
        watch.finish(now: t0.addingTimeInterval(600), onWatch: true)
        XCTAssertEqual(phone.takeFromWatch(watch.unconfirmed).count, 1)
        XCTAssertNil(phone.draft); XCTAssertEqual(phone.sessions.count, 1)
        phone.takeFromWatch(watch.unconfirmed)
        XCTAssertEqual(phone.sessions.count, 1)
    }

    /// No connection at the start: two ids, joined later.
    func testOverlappingSessionsAreJoined() {
        var phone = StrengthLog()
        phone.sessions = [session(0, ["back-squat"])]
        var w = session(0, ["pull-up"]); w.start += 300; w.workoutID = UUID()
        XCTAssertEqual(phone.takeFromWatch([w]), [])
        XCTAssertEqual(phone.sessions.count, 1); XCTAssertEqual(phone.sessions[0].items.count, 2)
        XCTAssertEqual(phone.sessions[0].workoutID, w.workoutID); XCTAssertEqual(phone.sessions[0].mergedIDs, [w.id])
        XCTAssertEqual(phone.takeFromWatch([session(0.5, ["pull-up"])]).count, 1, "another workout on the same day stays separate")
    }

    /// Real messages (the dates lose their fractions of a second): after a few messages nobody has anything new to say.
    func testTheExchangeBecomesQuiet() throws {
        func pass<T: Codable>(_ v: T) throws -> T {
            let e = JSONEncoder(), d = JSONDecoder(); e.dateEncodingStrategy = .iso8601; d.dateDecodingStrategy = .iso8601
            return try d.decode(T.self, from: e.encode(v))
        }
        var phone = StrengthLog(), watch = StrengthLog()
        phone.sessions = [session(-3, ["back-squat"])]
        let now = t0.addingTimeInterval(0.7)
        phone.start(now: now)
        phone.addSet(SetEntry(reps: 5, weightKg: 100, at: now + 60.3), to: phone.addExercise("back-squat")!)
        watch.start(now: now + 1)                                          // no connection yet: another id
        watch.addSet(SetEntry(reps: 8, at: now + 60.6), to: watch.addExercise("pull-up")!)
        watch.finish(now: now + 600.4, onWatch: true)
        phone.finish(now: now + 605.2)
        func talk() throws -> Bool {
            let p = phone, w = watch
            phone.takeFromWatch(try pass(watch.unconfirmed), open: try watch.draft.map(pass))
            watch.takeFromPhone(try pass(phone.forWatch()))
            return p != phone || w != watch
        }
        var n = 0
        while try talk() { n += 1; if n > 5 { break } }
        XCTAssertLessThanOrEqual(n, 3)
        XCTAssertEqual(phone.sessions.count, 2); XCTAssertEqual(phone.sessions[1].items.count, 2)
        phone.start(now: now + 90_000); _ = try talk(); watch.start(now: now + 90_010)
        n = 0; while try talk() { n += 1; if n > 5 { break } }
        XCTAssertLessThanOrEqual(n, 3); XCTAssertEqual(phone.draft?.id, watch.draft?.id)
    }

    func testRoutinesAndCorrections() {
        var phone = StrengthLog(), watch = StrengthLog()
        let legs = StrengthRoutine(name: "Legs", exerciseIDs: ["back-squat", "leg-press"])
        phone.save(legs); phone.save(StrengthRoutine(name: "Empty", exerciseIDs: []))
        XCTAssertEqual(phone.routines, [legs])
        watch.takeFromPhone(phone.forWatch()); XCTAssertEqual(watch.routines, [legs])
        phone.start(legs, now: t0)
        XCTAssertEqual(phone.draft?.title, "Legs"); XCTAssertEqual(phone.draft?.items.map(\.exerciseID), legs.exerciseIDs)
        let item = phone.draft!.items[0].id
        phone.addSet(SetEntry(reps: 5, weightKg: 100, at: t0 + 60), to: item)
        phone.addSet(SetEntry(reps: 5, weightKg: 100, at: t0 + 120), to: item)
        watch.takeFromPhone(phone.forWatch()); watch.start(now: t0 + 130)
        var fix = phone.draft!.items[0].sets[0]; fix.reps = 6; fix.effort = 8.5
        phone.updateSet(fix, in: item)
        watch.takeFromPhone(phone.forWatch())
        XCTAssertEqual(watch.draft?.items[0].sets.map(\.reps), [6, 5], "the correction is on both, in the same place")
        phone.takeFromWatch([], open: watch.draft); XCTAssertEqual(phone.draft?.items[0].sets.map(\.reps), [6, 5])
        let s = phone.finish(now: t0 + 600)!, a = s.items[0].sets[0], b = s.items[0].sets[1]
        XCTAssertEqual(WeightUnit.kg.setText(a, measure: .weightReps), "100 kg × 6 · effort 8.5")
        var c = a; c.reps = 7
        phone.updateSet(a.id, in: s.id, to: c); XCTAssertEqual(phone.sessions[0].items[0].sets[0].reps, 7)
        phone.updateSet(a.id, in: s.id, to: nil); phone.updateSet(b.id, in: s.id, to: nil)
        XCTAssertEqual(phone.sessions[0].items[0].sets.count, 1, "a session keeps its last set")
    }

    func testAForgottenSessionEndsAfterItsLastSet() {
        var log = StrengthLog()
        log.start(now: t0); log.addSet(SetEntry(reps: 5, at: t0.addingTimeInterval(1800)), to: log.addExercise("pull-up")!)
        XCTAssertTrue(log.draft!.isStale(now: t0.addingTimeInterval(50_000)))
        XCTAssertEqual(log.finish(now: t0.addingTimeInterval(50_000))?.end, t0.addingTimeInterval(1920))
        log.other = StrengthSession(start: t0)
        log.start(now: t0.addingTimeInterval(90_000))
        XCTAssertEqual(log.draft?.start, t0.addingTimeInterval(90_000), "an old session of the other device is not joined")
    }

    func testTheMessageIsSmallEnough() throws {
        var phone = StrengthLog()
        let ids = ExerciseCatalog.all.map(\.id)
        phone.sessions = (0..<300).map { k in session(Double(k), (0..<7).map { ids[(k * 7 + $0) % ids.count] }) }
        phone.exchanged = phone.sessions.map(\.id)
        let size = try JSONEncoder().encode(phone.forWatch()).count
        print("WATCH MESSAGE \(size) bytes")
        XCTAssertLessThan(size, 60_000)
    }
}
