import XCTest
@testable import HeatCore

final class MoveLoadTests: XCTestCase {
    let move = MobilityCatalog.move("banded-ankle-inversion")!
    var top: Int { move.repRange.upperBound }

    func log(_ loads: [(MoveLoad, Int?)]) -> MobilityLog {
        var l = MobilityLog()
        for (n, x) in loads.enumerated() {
            let t = Date(timeIntervalSince1970: 1_800_000_000 + Double(n) * 86_400)
            l.add(MobilitySession(start: t, end: t.addingTimeInterval(300), items: [MobilityDoneItem(moveID: move.id, sets: 3, seconds: 120, load: x.0)], kneePain: x.1))
        }
        return l
    }

    func testRepetitionsFirstThenTheNextBand() {
        XCTAssertEqual(log([]).goal(move)?.load, MoveLoad(band: .light, reps: move.reps!))
        XCTAssertEqual(log([(MoveLoad(band: .light, reps: 11), nil)]).goal(move)?.load, MoveLoad(band: .light, reps: max(12, move.reps!)))
        let full = MoveLoad(band: .light, reps: top)
        XCTAssertEqual(log([(full, nil)]).goal(move)?.load, full, "one good session is not enough")
        XCTAssertEqual(log([(full, nil), (full, nil)]).goal(move)?.load, MoveLoad(band: .medium, reps: move.reps!))
        XCTAssertEqual(log([(MoveLoad(band: .medium, reps: top), nil), (full, nil)]).goal(move)?.load, full, "another band before does not count")
        let strongest = MoveLoad(band: .extraHeavy, reps: top)
        XCTAssertEqual(log([(strongest, nil), (strongest, nil)]).goal(move)?.load, strongest)
    }
    func testKneePainStopsTheProgress() {
        let full = MoveLoad(band: .light, reps: top)
        XCTAssertEqual(log([(full, nil), (full, 4)]).goal(move)?.load, full)
        XCTAssertEqual(log([(full, nil), (full, 3)]).goal(move)?.load.band, .medium)
    }
    func testWeightGoesUp() {
        let m = MobilityCatalog.move("slow-heel-raise")!
        XCTAssertEqual(m.loadKind, .weight)
        XCTAssertNil(MobilityCatalog.move("couch-stretch")!.loadKind)
        XCTAssertNil(MobilityCatalog.move("banded-ankle-mobilisation")!.loadKind, "this band only pulls the joint")
    }
    func testOldFilesWithoutLoadsStillOpen() throws {
        let i = try JSONDecoder().decode(MobilityDoneItem.self, from: Data(#"{"moveID":"couch-stretch","sets":2,"seconds":60}"#.utf8))
        XCTAssertNil(i.load)
        XCTAssertEqual(try JSONDecoder().decode(MobilityLog.self, from: JSONEncoder().encode(log([(MoveLoad(band: .heavy, reps: 9), 2)]))).loads(move.id).first?.load.band, .heavy)
    }
    func testEachBandMoveOfTheHipAndTheAnkleHasADirection() {
        let direction = Set(MoveTag.allCases).subtracting([.progressive, .band, .balance, .warmUp, .eleven])
        for m in MobilityCatalog.hipBandA + MobilityCatalog.hipBandB + MobilityCatalog.ankleBandA + MobilityCatalog.ankleBandB where m.id != "banded-one-leg-balance" {
            XCTAssertFalse(direction.isDisjoint(with: m.tags), "\(m.id) has no direction")
        }
        for id in ["prone-hip-external-rotation", "standing-banded-hip-external-rotation", "prone-hip-internal-rotation"] {
            XCTAssertEqual(MobilityCatalog.move(id)?.loadKind, .band, id)
        }
        // The Spanish squat is held, so it has no repetitions to log.
        XCTAssertNil(MobilityCatalog.move("spanish-squat")?.loadKind)
    }

    /// At least ten of each: shoulder internal rotation, shoulder external rotation and traps.
    func testShoulderAndTrapContent() {
        XCTAssertEqual(MobilityCatalog.shoulderInternal.count, 10); XCTAssertEqual(MobilityCatalog.shoulderExternal.count, 10)
        XCTAssertEqual(ExerciseCatalog.traps.count + MobilityCatalog.trapStretch.count, 10)
        for e in ExerciseCatalog.traps { XCTAssertTrue(e.primary.contains(.traps), e.id) }
        for id in ExerciseCatalog.oneSideFigure { XCTAssertEqual(ExerciseCatalog.exercise(id)?.unilateral, true, id) }
    }
    func testThePlanMakerKeepsTheRows() {
        for q in [Set(Equipment.allCases), [.dumbbell], [.dumbbell, .cable]] { for days in 2...6 {
            let ids = PlanMaker.make(goal: .muscle, days: days, equipment: q, easyOnKnee: true, mobility: false).days.flatMap(\.items).compactMap { $0.exercise?.id }
            XCTAssertTrue(ids.contains { $0.contains("row") }, "\(days) days"); XCTAssertTrue(Set(ids).isDisjoint(with: ExerciseCatalog.traps.map(\.id)), "\(days) days")
        } }
    }
    func testTheRotatorCuffGetsSmallSteps() {
        let m = MobilityCatalog.move("side-lying-shoulder-external-rotation")!
        XCTAssertEqual(m.loadKind, .weight); XCTAssertEqual(m.loadStep(.lb), 1); XCTAssertEqual(m.loadStep(.kg), 0.5)
        XCTAssertGreaterThan(MobilityCatalog.move("slow-heel-raise")!.loadStep(.lb), 1)
    }

    /// Each direction of the hip and the ankle, with moves that can be loaded.
    func testEachDirectionHasALoadableMove() {
        for t in [MoveTag.shoulderInternal, .shoulderExternal, .hipInternal, .hipExternal, .ankleUp, .ankleDown, .ankleIn, .ankleOut] {
            XCTAssertTrue(MobilityCatalog.find(tag: t).contains { $0.loadKind != nil }, "\(t)")
        }
    }
}
