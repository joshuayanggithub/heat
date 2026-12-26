import XCTest
@testable import HeatCore

final class ExerciseGuideTests: XCTestCase {
    func testEachGuideBelongsToAnExerciseAndIsComplete() {
        XCTAssertFalse(ExerciseGuide.all.isEmpty)
        for (id, g) in ExerciseGuide.all {
            XCTAssertNotNil(ExerciseCatalog.exercise(id), "\(id) is in the catalog")
            XCTAssertGreaterThanOrEqual(g.steps.count, 3, id)
            XCTAssertGreaterThanOrEqual(g.mistakes.count, 2, id)
            XCTAssertGreaterThanOrEqual(g.tips.count, 2, id)
        }
    }

    func testEveryExerciseHasText() {
        for e in ExerciseCatalog.all {
            guard let g = e.guide else { XCTFail("\(e.id) has no text"); continue }
            XCTAssertGreaterThanOrEqual(g.steps.count, 4, e.id)
            XCTAssertGreaterThanOrEqual(g.mistakes.count, 3, e.id)
            XCTAssertGreaterThanOrEqual(g.tips.count, 2, e.id)
        }
        XCTAssertTrue(Set(ExerciseGuide.all.keys).isDisjoint(with: ExerciseGuide.text.keys))
        XCTAssertEqual(ExerciseGuide.all.count + ExerciseGuide.text.count, ExerciseCatalog.all.count)
    }

    func testEveryMachineAndCableExerciseHasSetUpText() {
        for e in ExerciseCatalog.all where [.machine, .cable, .smithMachine].contains(e.equipment) {
            XCTAssertGreaterThanOrEqual(MachineSetup.lines(e.id).count, 2, e.id)
        }
        for id in MachineSetup.all.keys { XCTAssertNotNil(ExerciseCatalog.exercise(id), id) }
    }
}
