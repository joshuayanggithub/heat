import XCTest
@testable import HeatCore

final class StrengthLogTests: XCTestCase {
    let t0 = Date(timeIntervalSince1970: 1_800_000_000)
    func at(_ minutes: Double) -> Date { t0.addingTimeInterval(minutes * 60) }
    let lb = WeightUnit.lb

    func set(_ pounds: Double, _ reps: Int, warmup: Bool = false, at: Date? = nil) -> SetEntry {
        SetEntry(reps: reps, weightKg: lb.toKg(pounds), warmup: warmup, at: at)
    }

    func testPoundsStayExactAfterTheKilogramStore() {
        for pounds in stride(from: 2.5, through: 600, by: 2.5) {
            let shown = lb.number(kg: lb.toKg(pounds))
            let want = pounds == pounds.rounded() ? String(Int(pounds)) : String(format: "%.1f", pounds)
            XCTAssertEqual(shown, want)
            XCTAssertEqual(lb.number(kg: lb.kg(fromText: want)!), want, "typed text comes back the same")
        }
        XCTAssertEqual(WeightUnit.kg.number(kg: WeightUnit.kg.kg(fromText: "61,2")!), "61.2")
        XCTAssertNil(lb.kg(fromText: "abc"))
        XCTAssertNil(lb.kg(fromText: "-5"))
        XCTAssertNil(lb.kg(fromText: "99999"))
        XCTAssertEqual(lb.step, 5)
        XCTAssertEqual(WeightUnit.kg.step, 2.5)
    }

    func testSessionFlow() {
        var log = StrengthLog()
        XCTAssertEqual(log.unit, .lb, "pounds are the default")
        XCTAssertNil(log.addExercise("back-squat"), "no open session")
        log.start(now: t0)
        let squat = log.addExercise("back-squat")!
        XCTAssertEqual(log.addExercise("back-squat"), squat, "the same exercise is not added two times")
        let curl = log.addExercise("dumbbell-curl")!
        log.addSet(set(135, 5, warmup: true, at: at(2)), to: squat)
        let work = set(225, 5, at: at(6))
        log.addSet(work, to: squat)
        var changed = work
        changed.reps = 4
        log.updateSet(changed, in: squat)
        let extra = set(225, 5, at: at(10))
        log.addSet(extra, to: squat)
        log.removeSet(extra.id, in: squat)
        XCTAssertEqual(log.draft?.items.first?.sets.map(\.reps), [5, 4])
        XCTAssertEqual(log.draft?.items.count, 2)

        let done = log.finish(now: at(5))!
        XCTAssertNil(log.draft)
        XCTAssertEqual(done.items.count, 1, "the exercise with no sets is not kept")
        XCTAssertFalse(done.items.contains { $0.id == curl })
        XCTAssertEqual(done.end, at(6), "the session does not end before its last set")
        XCTAssertEqual(log.sessions.count, 1)
        XCTAssertEqual(done.workSetCount, 1)

        log.start(now: at(100))
        log.addExercise("back-squat")
        XCTAssertNil(log.finish(now: at(101)), "a session with no sets is not kept")
        XCTAssertEqual(log.sessions.count, 1)

        log.setWorkout(UUID(uuidString: "00000000-0000-0000-0000-000000000001")!, for: done.id)
        XCTAssertNotNil(log.sessions[0].workoutID)
        log.delete(done.id)
        XCTAssertTrue(log.sessions.isEmpty)
    }

    func testSuggestionFollowsLastTime() {
        var log = StrengthLog()
        log.start(now: t0)
        let a = log.addExercise("barbell-bench-press")!
        XCTAssertNil(log.suggestion(for: a), "first time: empty fields")
        log.addSet(set(45, 10, warmup: true), to: a)
        log.addSet(set(185, 5), to: a)
        log.addSet(set(185, 4), to: a)
        log.finish(now: at(40))

        log.start(now: at(3 * 1440))
        let b = log.addExercise("barbell-bench-press")!
        var s = log.suggestion(for: b)!
        XCTAssertEqual(lb.number(kg: s.weightKg!), "45")
        XCTAssertEqual(s.reps, 10)
        XCTAssertTrue(s.warmup, "the first set last time was a warm-up")
        log.addSet(set(45, 10, warmup: true), to: b)
        s = log.suggestion(for: b)!
        XCTAssertEqual(lb.number(kg: s.weightKg!), "185", "after the warm-up, the work weight of last time")
        XCTAssertEqual(s.reps, 5)
        XCTAssertFalse(s.warmup)
        log.addSet(set(190, 5), to: b)
        s = log.suggestion(for: b)!
        XCTAssertEqual(lb.number(kg: s.weightKg!), "190", "then the set before it")
        XCTAssertEqual(s.reps, 5)
    }

    func testStartLikeLastCopiesTheExerciseList() {
        var log = StrengthLog()
        log.start(now: t0, title: "Legs")
        let a = log.addExercise("back-squat")!
        let b = log.addExercise("leg-press")!
        log.addSet(set(225, 5), to: a)
        log.addSet(set(360, 10), to: b)
        log.finish(now: at(50))
        log.startLikeLast(now: at(2880))
        XCTAssertEqual(log.draft?.title, "Legs")
        XCTAssertEqual(log.draft?.items.map(\.exerciseID), ["back-squat", "leg-press"])
        XCTAssertEqual(log.draft?.items.flatMap(\.sets).count, 0)
    }

    func testFileRoundTripKeepsTheOpenSession() throws {
        let url = FileManager.default.temporaryDirectory.appendingPathComponent("heat-strength-\(UUID().uuidString).json")
        defer { try? FileManager.default.removeItem(at: url) }
        XCTAssertEqual(StrengthLog.read(url), StrengthLog(), "no file: an empty log")
        var log = StrengthLog()
        log.unit = .kg
        log.restSeconds["back-squat"] = 200
        log.start(now: t0)
        let a = log.addExercise("back-squat")!
        log.addSet(set(225, 5, at: at(3)), to: a)
        log.finish(now: at(30))
        log.start(now: at(1440))
        let b = log.addExercise("deadlift")!
        log.addSet(set(315, 3, at: at(1445)), to: b)
        try log.write(url)
        let back = StrengthLog.read(url)
        XCTAssertEqual(back, log)
        XCTAssertEqual(back.draft?.items.first?.sets.count, 1, "an app that stops in a session loses nothing")

        try #"{"sessions":[]}"#.data(using: .utf8)!.write(to: url)
        XCTAssertEqual(StrengthLog.read(url).unit, .lb, "an older file with fewer fields can be read")
        try "broken".data(using: .utf8)!.write(to: url)
        XCTAssertEqual(StrengthLog.read(url), StrengthLog())
    }

    func testRest() {
        var log = StrengthLog()
        let squat = ExerciseCatalog.exercise("back-squat")!
        let curl = ExerciseCatalog.exercise("dumbbell-curl")!
        XCTAssertEqual(log.rest(for: squat), 150)
        XCTAssertEqual(log.rest(for: curl), 90)
        log.restSeconds[curl.id] = 60
        XCTAssertEqual(log.rest(for: curl), 60)

        var timer = RestTimer()
        XCTAssertFalse(timer.isRunning(now: t0))
        timer.start(seconds: 90, now: t0)
        XCTAssertEqual(timer.text(now: t0), "1:30")
        XCTAssertEqual(timer.remaining(now: t0.addingTimeInterval(60)), 30)
        timer.add(30, now: t0.addingTimeInterval(60))
        XCTAssertEqual(timer.remaining(now: t0.addingTimeInterval(60)), 60)
        XCTAssertEqual(timer.text(now: t0.addingTimeInterval(119.5)), "0:01")
        XCTAssertFalse(timer.isRunning(now: t0.addingTimeInterval(121)))
        XCTAssertEqual(timer.text(now: t0.addingTimeInterval(500)), "0:00")
        timer.stop()
        XCTAssertNil(timer.endsAt)
    }

    func testSetText() {
        XCTAssertEqual(lb.setText(set(225, 5), measure: .weightReps), "225 lb × 5")
        XCTAssertEqual(lb.setText(SetEntry(reps: 12), measure: .bodyweightReps), "× 12")
        XCTAssertEqual(lb.setText(set(25, 8), measure: .bodyweightReps), "+25 lb × 8")
        XCTAssertEqual(lb.setText(set(40, 6), measure: .assistedReps), "40 lb help × 6")
        XCTAssertEqual(lb.setText(SetEntry(seconds: 45), measure: .timed), "45 s")
        XCTAssertEqual(WeightUnit.kg.setText(SetEntry(weightKg: 20, seconds: 30), measure: .timed), "30 s · 20 kg")
    }
}
