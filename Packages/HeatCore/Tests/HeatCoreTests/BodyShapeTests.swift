import XCTest
@testable import HeatCore

final class BodyShapeTests: XCTestCase {
    func entry(_ v: [BodyMetric: Double]) -> BodyEntry { BodyEntry(date: Date(timeIntervalSince1970: 0), values: v) }

    func testLessFatShowsMoreMuscle() {
        let lean = BodyShape(entry([.weight: 75, .bodyFat: 9]), sex: .male, heightCm: 178)
        let soft = BodyShape(entry([.weight: 75, .bodyFat: 25]), sex: .male, heightCm: 178)
        XCTAssertGreaterThan(lean.definition, 0.8); XCTAssertLessThan(soft.definition, 0.1)
        XCTAssertEqual(lean.litres!, 69.5, accuracy: 0.1)
        XCTAssertLessThan(lean.fat, soft.fat); XCTAssertGreaterThan(lean.muscle, soft.muscle)
    }

    func testMissingNumbersAreMarked() {
        let s = BodyShape(entry([:]), sex: .male, heightCm: nil)
        XCTAssertTrue(s.guessedFat && s.guessedMuscle && s.guessedHeight)
        let tape = BodyShape(entry([.neck: 38, .waist: 82]), sex: .male, heightCm: 178)
        XCTAssertFalse(tape.guessedFat, "the tape estimate is used"); XCTAssertTrue(tape.guessedMuscle)
    }

    func testGoalKeepsOldTapeOnlyWhenTheBodyStaysTheSame() {
        let now = entry([.weight: 80, .bodyFat: 20, .waist: 88])
        let cut = BodyShape.goal(entry([.bodyFat: 12]), now: now, sex: .male, heightCm: 178)
        XCTAssertNil(cut.tape[.waist]); XCTAssertGreaterThan(cut.definition, 0.6)
        let arms = BodyShape.goal(entry([.leftArm: 40]), now: now, sex: .male, heightCm: 178)
        XCTAssertEqual(arms.tape, [.waist: 88, .leftArm: 40])
    }

    func testOwnBodyForTheExerciseFigure() {
        var log = BodyLog()
        XCTAssertNil(log.ownShape, "no numbers: the standard figure")
        log.save(entry([.weight: 75])); XCTAssertNil(log.ownShape, "a weight without a height says little")
        log.heightCm = 178; XCTAssertNotNil(log.ownShape)
        var tape = BodyLog(); tape.save(entry([.leftArm: 36, .rightArm: 34]))
        let s = tape.ownShape!
        XCTAssertEqual(s.mirrored.tape, [.leftArm: 34, .rightArm: 36]); XCTAssertEqual(s.mirrored.mirrored, s)
    }

    func testFatIsNotMuscle() {
        // the same waist: with more body fat there is less muscle in it
        XCTAssertLessThan(BodyShape.muscleGirth(95, .waist, bodyFat: 35), BodyShape.muscleGirth(95, .waist, bodyFat: 12))
        XCTAssertEqual(BodyShape.muscleGirth(30, .leftArm, bodyFat: 0), 30)
        XCTAssertGreaterThanOrEqual(BodyShape.muscleGirth(50, .waist, bodyFat: 70), 30, "never less than a sensible part")
    }

    func testStraightLines() {
        let p = [(0.0, 0.0), (10, 1), (20, 3)]
        XCTAssertEqual(BodyShape.line(-1, p), 0); XCTAssertEqual(BodyShape.line(10, p), 1); XCTAssertEqual(BodyShape.line(15, p), 2); XCTAssertEqual(BodyShape.line(99, p), 3)
    }
}
