import XCTest
@testable import HeatCore

final class WatchTrainingTests: XCTestCase {
    let t0 = Date(timeIntervalSince1970: 1_800_000_000)
    func at(_ m: Double) -> Date { t0.addingTimeInterval(m * 60) }
    /// As over the air: ISO dates with no fractions.
    func sent<T: Codable>(_ v: T) throws -> T {
        let e = JSONEncoder(); e.dateEncodingStrategy = .iso8601
        let d = JSONDecoder(); d.dateDecodingStrategy = .iso8601
        return try d.decode(T.self, from: e.encode(v))
    }
    var lift: Plan { Plan(id: "p", name: "Test", days: [PlanDay("A", [PlanItem("back-squat", 3, 5, rest: 200), PlanItem("clamshell", 2, 12)].filter { $0.exercise != nil || $0.move != nil }),
                                                       PlanDay("B", [PlanItem("bench-press", 3, 5)])]) }

    func testAMobilitySessionGoesToThePhoneOneTime() throws {
        var phone = MobilityLog(), watch = WatchMobilityLog()
        var run = GuidedRun(MobilityCatalog.daily, now: at(0))
        XCTAssertFalse(run.tick(at(20)), "repetitions wait for a tap")
        run.complete(nil, now: at(20))
        let s = try XCTUnwrap(run.session(at(20)))
        watch.pending = [s]
        XCTAssertEqual(phone.takeFromWatch(try sent(watch.pending)).map(\.id), [s.id])
        XCTAssertTrue(phone.takeFromWatch(try sent(watch.pending)).isEmpty, "the same message again adds nothing")
        // the workout and the knee note come later; a value on the phone stays
        var late = s; late.workoutID = UUID(); late.kneePain = 3
        XCTAssertTrue(phone.takeFromWatch([late]).isEmpty)
        XCTAssertEqual(phone.sessions[0].workoutID, late.workoutID); XCTAssertEqual(phone.sessions[0].kneePain, 3)
        late.kneePain = 7; _ = phone.takeFromWatch([late])
        XCTAssertEqual(phone.sessions[0].kneePain, 3)
        // confirmed: the watch forgets it. Deleted on the phone: it does not come back.
        watch.take(try sent(WatchTraining(mobility: phone, plans: PlanLog(), strength: StrengthLog())))
        XCTAssertTrue(watch.pending.isEmpty)
        phone.deleteSession(s.id)
        XCTAssertTrue(phone.takeFromWatch([late]).isEmpty); XCTAssertTrue(phone.sessions.isEmpty)
        // an older file has no list of exchanged sessions
        XCTAssertEqual(try JSONDecoder().decode(MobilityLog.self, from: Data("{}".utf8)).exchanged, [])
    }

    func testAPlanDayOnTheWatchMovesThePhoneOn() throws {
        var plans = PlanLog(), strength = StrengthLog(), watch = WatchMobilityLog(), onWatch = StrengthLog()
        plans.use(lift, now: at(0))
        strength.sessions = [StrengthSession(start: at(-5000), end: at(-4950), items: [LoggedExercise(exerciseID: "back-squat", sets: (0..<3).map { _ in SetEntry(reps: 5, weightKg: 100) })])]
        watch.take(try sent(WatchTraining(mobility: MobilityLog(), plans: plans, strength: strength)))
        let day = try XCTUnwrap(watch.training.plan)
        XCTAssertEqual(day.index, 0)
        let target = try XCTUnwrap(day.targets["back-squat"]?.kg)
        XCTAssertGreaterThan(target, 100, "all sets were complete, so the weight goes up")
        onWatch.start(now: at(10)); onWatch.addExercise("back-squat")
        let id = try XCTUnwrap(onWatch.draft?.id)
        XCTAssertNil(watch.planned("back-squat", session: id), "not a session of the plan")
        watch.begin = WatchBegin(planID: "p", day: 0, strengthID: id, at: at(10))
        let line = try XCTUnwrap(watch.planned("back-squat", session: id))
        XCTAssertEqual(line.item.nextSet(line.target, logged: [])?.weightKg, target)
        XCTAssertNil(line.item.nextSet(line.target, logged: [SetEntry(reps: 5, weightKg: 90)]), "after the first set, the set before counts")
        onWatch.addSet(SetEntry(reps: 5, weightKg: target, at: at(12)), to: onWatch.draft!.items[0].id)
        let s = try XCTUnwrap(onWatch.finish(now: at(40), onWatch: true))
        let begin = try sent(watch.begin!)
        plans.take(begin); _ = strength.takeFromWatch([s])
        plans.check(strength: strength, mobility: MobilityLog())
        XCTAssertEqual(plans.next, 1); XCTAssertNil(plans.open)
        plans.take(begin)
        XCTAssertNil(plans.open, "the same start again does not open the day again")
        watch.take(try sent(WatchTraining(mobility: MobilityLog(), plans: plans, strength: strength)))
        XCTAssertEqual(watch.training.plan?.index, 1); XCTAssertNil(watch.begin)
        // the same plan chosen again: an old start is for the time before
        plans.use(lift, now: at(60)); plans.take(begin)
        XCTAssertNil(plans.open)
    }

    func testAMobilityDayOnTheWatch() throws {
        var plans = PlanLog(), mobility = MobilityLog()
        let move = MobilityCatalog.daily.steps[0].moveID
        plans.use(Plan(id: "m", name: "Hips", days: [PlanDay("One", [PlanItem(move, 1)]), PlanDay("Two", [PlanItem(move, 1)])]), now: at(0))
        let day = try XCTUnwrap(WatchTraining(mobility: mobility, plans: plans, strength: StrengthLog()).plan)
        XCTAssertEqual(day.routine.id, PlanLog.routineID(plans.active!, 0))
        var run = GuidedRun(day.routine, now: at(5))
        while run.finished == nil { run.waits ? run.complete(nil, now: at(6)) : run.go(run.index + 1, now: at(6)) }
        run = GuidedRun(day.routine, now: at(5)); run.tick(at(30)); while run.waits { run.complete(nil, now: at(30)) }; run.tick(at(60))
        let s = try XCTUnwrap(run.session(at(60)))
        plans.take(WatchBegin(planID: "m", day: 0, strengthID: nil, at: at(5)))
        _ = mobility.takeFromWatch([s]); plans.check(strength: StrengthLog(), mobility: mobility)
        XCTAssertEqual(plans.next, 1)
    }

    func testTheClockOfAGuidedSession() throws {
        let r = MobilityRoutine(id: "x", name: "X", steps: [RoutineStep(MobilityCatalog.all.first { $0.seconds != nil && !$0.perSide }!.id, seconds: 30, sets: 2),
                                                          RoutineStep(MobilityCatalog.all.first { $0.reps != nil && !$0.perSide }!.id, reps: 8, sets: 1)])
        func s(_ x: Double) -> Date { t0.addingTimeInterval(x) }
        var run = GuidedRun(r, now: s(0))
        XCTAssertFalse(run.tick(s(29))); XCTAssertEqual(run.left, 1, accuracy: 0.01)
        XCTAssertTrue(run.tick(s(31))); XCTAssertEqual(run.step?.kind, .restBetweenSets)
        run.setPaused(true, now: s(32)); XCTAssertFalse(run.tick(s(500))); run.setPaused(false, now: s(500))
        XCTAssertEqual(run.step?.kind, .restBetweenSets)
        // the watch slept: the clock goes through the steps, but not over the repetitions
        run.tick(s(2000)); XCTAssertTrue(run.waits); XCTAssertNil(run.finished)
        // stopped and started again from the file
        run = GuidedRun(r, draft: try sent(run.draft(s(2000))), now: s(2100))
        XCTAssertTrue(run.waits); XCTAssertEqual(run.items.count, 1); XCTAssertEqual(run.items[0].sets, 2)
        run.complete(nil, now: s(2110))
        XCTAssertEqual(run.finished, s(2110)); XCTAssertEqual(run.items.count, 2)
        XCTAssertNil(GuidedRun(r, now: s(0)).session(s(1)), "nothing done, nothing saved")
    }

    func testTheMessageIsSmall() throws {
        var m = MobilityLog(), plans = PlanLog()
        for n in 0..<30 { m.routines.append(MobilityRoutine(name: "Routine \(n)", steps: MobilityCatalog.elevenFull.steps)) }
        m.exchanged = (0..<200).map { _ in UUID() }
        var most = 0
        for p in PlanCatalog.all { plans.use(p); for d in p.days.indices { plans.next = d
            most = max(most, try JSONEncoder().encode(WatchTraining(mobility: m, plans: plans, strength: StrengthLog())).count) } }
        print("WATCH TRAINING \(most) bytes")
        XCTAssertLessThan(most, 40_000)
    }
}
