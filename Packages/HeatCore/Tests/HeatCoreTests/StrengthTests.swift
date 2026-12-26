import XCTest
@testable import HeatCore

/// Strength log: units, estimated maximum, volume, records, trend, weekly sets, and the exercise catalog.
final class StrengthTests: XCTestCase {
    let t0 = Date(timeIntervalSince1970: 1_800_000_000)
    func day(_ n: Double) -> Date { t0.addingTimeInterval(n * 86_400) }
    func lb(_ v: Double) -> Double { WeightUnit.lb.toKg(v) }

    /// A session with one exercise; each pair is (weight in kg, repetitions).
    func session(_ dayNumber: Double, _ sets: [(Double, Int)], of exercise: String = "barbell-bench-press",
                 warmups: [(Double, Int)] = [], minutes: Double = 45) -> StrengthSession {
        let all = warmups.map { SetEntry(reps: $0.1, weightKg: $0.0, warmup: true) }
            + sets.map { SetEntry(reps: $0.1, weightKg: $0.0) }
        return StrengthSession(start: day(dayNumber), end: day(dayNumber).addingTimeInterval(minutes * 60),
                               items: [LoggedExercise(exerciseID: exercise, sets: all)])
    }

    func testPoundsAndKilograms() {
        XCTAssertEqual(WeightUnit.lb.fromKg(lb(135)), 135, accuracy: 1e-9)
        XCTAssertEqual(WeightUnit.lb.text(kg: lb(135)), "135 lb")
        XCTAssertEqual(WeightUnit.lb.text(kg: lb(137.5)), "137.5 lb")
        XCTAssertEqual(WeightUnit.kg.text(kg: lb(135)), "61.2 kg")
        XCTAssertEqual(WeightUnit.kg.text(kg: 100), "100 kg")
        XCTAssertEqual(WeightUnit.lb.text(kg: 100), "220.5 lb")
    }

    func testEstimatedMaximum() {
        XCTAssertEqual(StrengthMath.estimatedMax(weightKg: 100, reps: 1), 100)
        XCTAssertEqual(StrengthMath.estimatedMax(weightKg: 100, reps: 10)!, 133.33, accuracy: 0.01)
        XCTAssertEqual(StrengthMath.estimatedMax(weightKg: 100, reps: 5)!, 116.67, accuracy: 0.01)
        XCTAssertNil(StrengthMath.estimatedMax(weightKg: 100, reps: 0))
        XCTAssertNil(StrengthMath.estimatedMax(weightKg: 100, reps: 13), "too many repetitions for a reliable estimate")
        XCTAssertNil(StrengthMath.estimatedMax(weightKg: 0, reps: 5))
    }

    func testVolumeLeavesOutWarmUps() {
        let s = session(0, [(100, 5), (100, 5), (90, 8)], warmups: [(40, 10), (60, 5)])
        XCTAssertEqual(StrengthMath.volume(s.items[0].sets), 100 * 5 + 100 * 5 + 90 * 8)
        let d = StrengthMath.day(s.items[0], in: s)!
        XCTAssertEqual(d.workSets, 3)
        XCTAssertEqual(d.topWeightKg, 100)
        XCTAssertEqual(d.topWeightReps, 5)
        XCTAssertEqual(d.bestMaxKg!, 116.67, accuracy: 0.01)   // 100 × 5 gives more than 90 × 8 (114)
        XCTAssertEqual(d.volumeKg, 1720)
        XCTAssertEqual(s.workSetCount, 3)
        XCTAssertEqual(s.minutes, 45)
    }

    func testADayWithOnlyWarmUpsOrEmptySetsIsNothing() {
        let s = session(0, [], warmups: [(40, 10)])
        XCTAssertNil(StrengthMath.day(s.items[0], in: s))
        let empty = StrengthSession(start: t0, items: [LoggedExercise(exerciseID: "plank", sets: [SetEntry()])])
        XCTAssertNil(StrengthMath.day(empty.items[0], in: empty))
        XCTAssertTrue(StrengthMath.history(of: "plank", in: [empty]).isEmpty)
    }

    func testHistoryIsOldestFirstAndPerExercise() {
        let sessions = [session(14, [(105, 5)]), session(0, [(100, 5)]), session(7, [(140, 5)], of: "back-squat")]
        let h = StrengthMath.history(of: "barbell-bench-press", in: sessions)
        XCTAssertEqual(h.map(\.topWeightKg), [100, 105])
        XCTAssertEqual(h.map(\.date), [day(0), day(14)])
    }

    func testRecords() {
        let h = StrengthMath.history(of: "barbell-bench-press",
                                     in: [session(0, [(100, 5)]), session(7, [(102.5, 3), (90, 10)]), session(14, [(100, 5)])])
        let r = StrengthMath.records(h, measure: .weightReps)
        XCTAssertEqual(r.first { $0.kind == .heaviestWeight }, StrengthRecord(kind: .heaviestWeight, value: 102.5, date: day(7)))
        XCTAssertEqual(r.first { $0.kind == .estimatedMax }!.value, 120, accuracy: 0.01)   // 90 × 10
        XCTAssertEqual(r.first { $0.kind == .dayVolume }!.value, 102.5 * 3 + 900)
    }

    func testNewRecordsNeedEarlierSessions() {
        let first = StrengthMath.history(of: "barbell-bench-press", in: [session(0, [(100, 5)])])
        XCTAssertTrue(StrengthMath.newRecords(first[0], earlier: [], measure: .weightReps).isEmpty,
                      "a first session has nothing to beat")
        let h = StrengthMath.history(of: "barbell-bench-press", in: [session(0, [(100, 5)]), session(7, [(105, 5)]), session(14, [(105, 5)])])
        let second = StrengthMath.newRecords(h[1], earlier: [h[0]], measure: .weightReps)
        XCTAssertEqual(Set(second.map(\.kind)), [.heaviestWeight, .estimatedMax, .dayVolume])
        XCTAssertTrue(StrengthMath.newRecords(h[2], earlier: [h[0], h[1]], measure: .weightReps).isEmpty,
                      "the same numbers again are not a record")
    }

    func testBodyweightAssistedAndTimedRecords() {
        func one(_ d: Double, _ id: String, _ set: SetEntry) -> StrengthSession {
            StrengthSession(start: day(d), items: [LoggedExercise(exerciseID: id, sets: [set])])
        }
        let pull = StrengthMath.history(of: "pull-up", in: [one(0, "pull-up", SetEntry(reps: 6)), one(7, "pull-up", SetEntry(reps: 8))])
        XCTAssertEqual(StrengthMath.newRecords(pull[1], earlier: [pull[0]], measure: .bodyweightReps).map(\.kind), [.mostReps])
        let assisted = StrengthMath.history(of: "x", in: [one(0, "x", SetEntry(reps: 8, weightKg: 30)), one(7, "x", SetEntry(reps: 8, weightKg: 20))])
        XCTAssertEqual(StrengthMath.newRecords(assisted[1], earlier: [assisted[0]], measure: .assistedReps),
                       [StrengthRecord(kind: .leastAssistance, value: 20, date: day(7))])
        let plank = StrengthMath.history(of: "plank", in: [one(0, "plank", SetEntry(seconds: 45)), one(7, "plank", SetEntry(seconds: 60))])
        XCTAssertEqual(StrengthMath.newRecords(plank[1], earlier: [plank[0]], measure: .timed),
                       [StrengthRecord(kind: .longestHold, value: 60, date: day(7))])
        XCTAssertEqual(StrengthMath.progressValue(plank[1], measure: .timed), 60)
    }

    func testTrend() {
        // twice a week for 8 weeks: 100 kg × 5 in the first 4 weeks, 106 kg × 5 in the last 4
        let rising = (0..<16).map { i in session(Double(i) * 3.5, [(i < 8 ? 100 : 106, 5)]) }
        let h = StrengthMath.history(of: "barbell-bench-press", in: rising)
        let up = StrengthMath.trend(h, measure: .weightReps, now: day(55))
        XCTAssertEqual(up.direction, .up)
        XCTAssertEqual(up.change, 0.06, accuracy: 0.001)
        XCTAssertEqual(up.recentSessions, 8)
        XCTAssertEqual(up.earlierSessions, 8)

        let same = StrengthMath.history(of: "barbell-bench-press", in: (0..<16).map { session(Double($0) * 3.5, [(100, 5)]) })
        XCTAssertEqual(StrengthMath.trend(same, measure: .weightReps, now: day(55)).direction, .flat)
        XCTAssertEqual(StrengthMath.trend(Array(h.reversed().prefix(8)), measure: .weightReps, now: day(55)).direction, .tooLittleData)
        let falling = StrengthMath.history(of: "barbell-bench-press", in: (0..<16).map { i in session(Double(i) * 3.5, [(i < 8 ? 100 : 95, 5)]) })
        XCTAssertEqual(StrengthMath.trend(falling, measure: .weightReps, now: day(55)).direction, .down)
    }

    func testWeeklySetsPerMuscle() {
        let week = DateInterval(start: day(0), duration: 7 * 86_400)
        let sessions = [session(1, [(100, 5), (100, 5), (100, 5)], warmups: [(60, 5)]),
                        session(3, [(30, 12), (30, 12)], of: "cable-pushdown"),
                        session(9, [(100, 5)])]                                   // next week
        let sets = StrengthMath.hardSets(in: sessions, during: week, exercise: ExerciseCatalog.exercise)
        XCTAssertEqual(sets[.chest], 3)
        XCTAssertEqual(sets[.frontDelts], 1.5)
        XCTAssertEqual(sets[.triceps], 1.5 + 2)
        XCTAssertNil(sets[.quads])
        XCTAssertEqual(StrengthMath.minutes(in: sessions, during: week), 90)
    }

    func testLastTime() {
        let sessions = [session(0, [(100, 5)]), session(7, [(105, 5)]), session(8, [(140, 5)], of: "back-squat")]
        XCTAssertEqual(StrengthMath.lastTime("barbell-bench-press", in: sessions, before: day(10))?.sets.first?.weightKg, 105)
        XCTAssertEqual(StrengthMath.lastTime("barbell-bench-press", in: sessions, before: day(7))?.sets.first?.weightKg, 100)
        XCTAssertNil(StrengthMath.lastTime("deadlift", in: sessions, before: day(10)))
    }

    func testSessionSavesAndLoads() throws {
        var s = session(0, [(lb(135), 8)], warmups: [(lb(45), 10)])
        s.workoutID = UUID(); s.note = "felt good"; s.items[0].sets[1].effort = 8
        let back = try JSONDecoder().decode(StrengthSession.self, from: JSONEncoder().encode(s))
        XCTAssertEqual(back, s)
    }

    func testCatalog() {
        let all = ExerciseCatalog.all
        XCTAssertGreaterThanOrEqual(all.count, 65)
        XCTAssertEqual(Set(all.map(\.id)).count, all.count, "ids are unique")
        XCTAssertEqual(Set(all.map(\.name)).count, all.count, "names are unique")
        for e in all {
            XCTAssertFalse(e.primary.isEmpty, e.id)
            XCTAssertNotNil(e.id.range(of: "^[a-z0-9]+(-[a-z0-9]+)*$", options: .regularExpression), e.id)
            XCTAssertTrue(Set(e.primary).isDisjoint(with: e.secondary), "\(e.id): a muscle is primary or secondary, not both")
            if e.equipment == .bodyweight { XCTAssertNotEqual(e.measure, .weightReps, e.id) }
        }
        for g in ExerciseGroup.allCases { XCTAssertFalse(ExerciseCatalog.exercises(in: g).isEmpty, g.rawValue) }
        for m in Muscle.allCases {
            let moves = MobilityCatalog.all.contains { $0.worked.contains(m) }      // light bands and dumbbells train the rotator cuff
            XCTAssertTrue(!ExerciseCatalog.exercises(for: m).isEmpty || ([.rotatorCuff, .subscapularis].contains(m) && moves), "nothing trains \(m.rawValue)")
        }
        // the equipment the user uses: barbell, dumbbells, machines, cables
        for q in [Equipment.barbell, .dumbbell, .machine, .cable] {
            XCTAssertGreaterThanOrEqual(ExerciseCatalog.exercises(with: q).count, 8, q.rawValue)
        }
        XCTAssertEqual(ExerciseCatalog.exercise("lat-pulldown")?.name, "Lat pulldown")
    }
}
