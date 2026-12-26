import XCTest
@testable import HeatCore

final class SetPointTests: XCTestCase {
    func testNoHelpIsTheBestAssistedSetAndHighRepetitionsDoNotChangeTheTrend() {
        func s(_ day: Double, _ sets: [SetEntry]) -> StrengthSession { StrengthSession(start: Date(timeIntervalSince1970: day * 86_400), items: [LoggedExercise(exerciseID: "x", sets: sets)]) }
        let help = s(0, [SetEntry(reps: 8, weightKg: 10), SetEntry(reps: 5)])
        XCTAssertEqual(StrengthMath.history(of: "x", in: [help])[0].leastAssistKg, 0)
        XCTAssertEqual(StrengthMath.setPoints(of: "x", in: [help], measure: .assistedReps).map(\.isTop), [false, true])
        let h = StrengthMath.history(of: "x", in: [1.0, 5, 35, 39].map { s($0, [SetEntry(reps: $0 < 30 ? 12 : 15, weightKg: 10)]) })
        XCTAssertEqual(StrengthMath.trend(h, measure: .weightReps, now: Date(timeIntervalSince1970: 40 * 86_400)).direction, .flat)
    }

    func testLeastHelpIsTheTopSetOfAnAssistedMachine() {
        let s = StrengthSession(start: Date(timeIntervalSince1970: 0), items: [LoggedExercise(exerciseID: "assisted-dip", sets: [
            SetEntry(reps: 8, weightKg: 30), SetEntry(reps: 6, weightKg: 20), SetEntry(reps: 8, weightKg: 25)])])
        XCTAssertEqual(StrengthMath.setPoints(of: "assisted-dip", in: [s], measure: .assistedReps).map(\.isTop), [false, true, false])
        XCTAssertEqual(ExerciseCatalog.exercise("assisted-dip")?.measure, .assistedReps)
    }

    func testWorkingSetsInOrderWithTheTopSetMarked() {
        let d = Date(timeIntervalSince1970: 1_800_000_000)
        let later = StrengthSession(start: d.addingTimeInterval(86_400), items: [LoggedExercise(exerciseID: "a", sets: [
            SetEntry(reps: 5, weightKg: 60, warmup: true), SetEntry(reps: 5, weightKg: 100), SetEntry(reps: 6, weightKg: 100),
            SetEntry(reps: 8, weightKg: 90), SetEntry()])])
        let first = StrengthSession(start: d, items: [LoggedExercise(exerciseID: "a", sets: [SetEntry(reps: 10)]),
                                                      LoggedExercise(exerciseID: "b", sets: [SetEntry(reps: 3, weightKg: 200)])])
        let p = StrengthMath.setPoints(of: "a", in: [later, first])
        XCTAssertEqual(p.map(\.reps), [10, 5, 6, 8])                      // no warm-up, no empty set, no other exercise
        XCTAssertEqual(p.map(\.number), [1, 1, 2, 3])
        XCTAssertEqual(p.map(\.isTop), [false, false, true, false])       // same weight: more repetitions wins
    }
}
