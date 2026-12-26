import XCTest
@testable import HeatCore

final class PlanTests: XCTestCase {
    func session(_ day: Double, _ ref: String, _ lb: Double, _ reps: [Int]) -> StrengthSession {
        let t = Date(timeIntervalSince1970: 1_790_000_000 + day * 86_400)
        return StrengthSession(start: t, end: t.addingTimeInterval(3600), items: [LoggedExercise(exerciseID: ref, sets: reps.map { SetEntry(reps: $0, weightKg: WeightUnit.lb.toKg(lb), at: t) })])
    }
    func lb(_ t: PlanTarget?) -> Double { ((t?.kg).map { WeightUnit.lb.fromKg($0) } ?? -1).rounded() }

    func testEveryPlanIsWhole() {
        XCTAssertEqual(Set(PlanCatalog.all.map(\.id)).count, PlanCatalog.all.count)
        for p in PlanCatalog.all + PlanCatalog.all.map({ $0.easyOnTheKnee() }) {
            XCTAssertFalse(p.days.isEmpty, p.id); XCTAssertFalse(p.sources.isEmpty, p.id); XCTAssertFalse(p.summary.isEmpty || p.week.isEmpty || p.progress.isEmpty, p.id)
            XCTAssertEqual(Set(p.days.map(\.id)).count, p.days.count, p.id)
            let items = p.days.flatMap(\.items)
            XCTAssertEqual(Set(items.map(\.id)).count, items.count, "\(p.id): two lines with one id")
            for d in p.days {
                XCTAssertFalse(d.items.isEmpty, "\(p.id) \(d.name)")
                XCTAssertEqual(Set(d.items.map(\.ref)).count, d.items.count, "\(p.id) \(d.name): the same exercise two times")
                for i in d.items {
                    XCTAssertTrue(i.exercise != nil || i.move != nil, "\(p.id): no exercise or move \(i.ref)")
                    XCTAssertTrue(i.exercise == nil || i.low != nil || i.seconds != nil || i.waves != nil, "\(p.id): no dose for \(i.ref)")
                    XCTAssertFalse(i.dose.isEmpty)
                    if p.kind == .athlete { XCTAssertNotNil(i.basis, "\(p.id) \(i.ref): say where the line comes from") }
                }
            }
        }
    }

    func testTheKneeFormHasNoHardKneeWork() {
        for id in PlanMaker.hardOnKnee { XCTAssertTrue(ExerciseCatalog.exercise(id) != nil || MobilityCatalog.move(id) != nil, "unknown \(id)") }
        for (from, to) in PlanMaker.kneeSwap { for x in to + [from] { XCTAssertTrue(ExerciseCatalog.exercise(x) != nil || MobilityCatalog.move(x) != nil, "unknown \(x)") } }
        for p in PlanCatalog.all { XCTAssertTrue(p.easyOnTheKnee().days.flatMap(\.items).allSatisfy { !PlanMaker.hardOnKnee.contains($0.ref) }, p.id) }
        let a = PlanCatalog.fiveByFive.easyOnTheKnee().days[0]
        XCTAssertEqual(a.items[0].ref, "leg-press"); XCTAssertEqual(a.items[0].sets, 5); XCTAssertEqual(a.items.count, 3)
    }

    func testTheWeightGoesUpAndDown() {
        let i = PlanItem("barbell-bench-press", 5, 5), rule = PlanRule(missesToDrop: 3)
        XCTAssertNil(PlanMath.target(i, rule: rule, sessions: [], unit: .lb)?.kg)
        XCTAssertEqual(lb(PlanMath.target(i, rule: rule, sessions: [session(0, i.ref, 135, [5, 5, 5, 5, 5])], unit: .lb)), 140)
        let miss = (0..<3).map { session(Double($0), i.ref, 135, [5, 5, 5, 4, 3]) }
        XCTAssertEqual(lb(PlanMath.target(i, rule: rule, sessions: Array(miss.prefix(2)), unit: .lb)), 135)
        XCTAssertEqual(lb(PlanMath.target(i, rule: rule, sessions: miss, unit: .lb)), 120)            // 121.5 to the nearest 5 lb
        XCTAssertEqual(lb(PlanMath.target(i, rule: rule, sessions: [session(0, i.ref, 135, [5, 5, 5])], unit: .lb)), 135, "not all sets")
        XCTAssertEqual(lb(PlanMath.target(PlanItem("deadlift", 1, 5), rule: rule, sessions: [session(0, "deadlift", 225, [8])], unit: .lb)), 235)
        XCTAssertNil(PlanMath.target(PlanItem("push-up", 3, 10), rule: rule, sessions: [], unit: .lb))
    }

    func testRepetitionsGoUpBeforeTheWeight() {
        let i = PlanItem("lat-pulldown", 3, 8, 12), t = PlanMath.target(i, rule: PlanRule(), sessions: [session(0, i.ref, 100, [10, 9, 9])], unit: .lb)
        XCTAssertEqual(lb(t), 100); XCTAssertEqual(t?.reps, 10)
        XCTAssertEqual(lb(PlanMath.target(i, rule: PlanRule(), sessions: [session(0, i.ref, 100, [12, 12, 12])], unit: .lb)), 105)
    }

    func testHeavyAndLightDaysOfOneExerciseDoNotMix() {
        let log = [session(0, "overhead-press", 100, [5, 5, 5, 5, 5]), session(3, "overhead-press", 70, [12, 12, 12])]
        XCTAssertEqual(lb(PlanMath.target(PlanItem("overhead-press", 5, 5), rule: PlanRule(), sessions: log, unit: .lb)), 105)
        XCTAssertEqual(lb(PlanMath.target(PlanItem("overhead-press", 3, 8, 12), rule: PlanRule(), sessions: log, unit: .lb)), 75)
        let first = PlanMath.target(PlanItem("overhead-press", 3, 8, 12), rule: PlanRule(), sessions: [log[0]], unit: .lb)
        XCTAssertEqual(lb(first), 80, "an estimate: 116.7 / 1.467")
    }

    func testFiveThreeOneUsesPartsOfTheTrainingMaximum() {
        let i = PlanCatalog.fiveThreeOne.days[0].items[0]
        let t = PlanMath.target(i, rule: PlanRule(), sessions: [session(0, i.ref, 300, [1])], unit: .lb)       // best 310, training maximum 263.5
        XCTAssertEqual(t?.each.map { WeightUnit.lb.fromKg($0).rounded() }, [170, 200, 225])
    }

    func testThePlaceInThePlan() throws {
        var log = PlanLog(), s = StrengthLog(), m = MobilityLog()
        log.use(PlanCatalog.fiveByFive)
        let t = Date(timeIntervalSince1970: 1_790_000_000)
        s.start(now: t); let id = s.addExercise("back-squat")!
        log.begin(day: 0, strengthID: s.draft?.id, now: t)
        log.check(strength: s, mobility: m); XCTAssertEqual(log.next, 0, "still open")
        s.addSet(SetEntry(reps: 5, weightKg: 60, at: t.addingTimeInterval(60)), to: id); s.finish(now: t.addingTimeInterval(1800))
        log.check(strength: s, mobility: m); XCTAssertEqual(log.next, 1); XCTAssertNil(log.open); XCTAssertEqual(log.doneDays.count, 1)
        log.markDone(now: t); XCTAssertEqual(log.next, 0, "after the last day comes the first")

        log.use(PlanCatalog.zlatan); log.begin(day: 0, strengthID: nil, now: t)
        m.sessions = [MobilitySession(start: t, end: t.addingTimeInterval(600), routineID: PlanLog.routineID(PlanCatalog.zlatan, 0), routineName: "Hips", items: [])]
        log.check(strength: s, mobility: m); XCTAssertEqual(log.next, 1)

        let e = JSONEncoder(), d = JSONDecoder()
        XCTAssertEqual(try d.decode(PlanLog.self, from: e.encode(log)), log)
        XCTAssertEqual(try d.decode(PlanLog.self, from: Data("{}".utf8)), PlanLog())
    }

    func testAnOwnPlanMixesStrengthAndMobility() {
        var log = PlanLog(), p = Plan(name: "Mine", days: [PlanDay("One", [PlanItem("hip-thrust", 3, 8), PlanItem("hip-cars", 2)]), PlanDay("Two", [PlanItem("plank", 2, seconds: 30)])])
        XCTAssertEqual(p.days[0].strength.count, 1); XCTAssertEqual(p.days[0].mobility.count, 1)
        log.save(p); log.use(p); log.markDone(now: Date()); p.days.removeLast(); log.save(p)
        XCTAssertEqual(log.next, 0); XCTAssertEqual(log.active?.days.count, 1); XCTAssertEqual(log.own.count, 1)
        log.delete(p.id); XCTAssertNil(log.active)
    }

    func testAChangedPlanStaysEasyOnTheKnee() {
        var log = PlanLog(), p = Plan(name: "Legs", days: [PlanDay("One", [PlanItem("back-squat", 3, 5)])])
        log.save(p); log.use(p, easy: true)
        XCTAssertEqual(log.active?.days[0].items[0].ref, "leg-press")
        p.days[0].items.append(PlanItem("walking-lunge", 3, 10)); log.save(p)
        XCTAssertEqual(log.active?.days[0].items.map(\.ref), ["leg-press", "glute-bridge"])
        XCTAssertEqual(log.own[0].days[0].items.map(\.ref), ["back-squat", "walking-lunge"], "the user's own list does not change")
    }

    func testTheMakerFollowsTheChoices() {
        for goal in PlanMaker.Goal.allCases { for days in 2...6 { for gear in [Set(Equipment.allCases), [.dumbbell], [.machine, .cable]] {
            let p = PlanMaker.make(goal: goal, days: days, equipment: gear, easyOnKnee: true, mobility: true)
            XCTAssertEqual(p.days.count, days)
            for d in p.days {
                XCTAssertGreaterThanOrEqual(d.strength.count, 3, "\(p.name) \(d.name) \(gear)"); XCTAssertEqual(d.mobility.count, 2)
                XCTAssertEqual(Set(d.items.map(\.ref)).count, d.items.count)
                for i in d.items { XCTAssertFalse(PlanMaker.hardOnKnee.contains(i.ref)); if let e = i.exercise { XCTAssertTrue(gear.contains(e.equipment) || e.equipment == .bodyweight, e.id) } }
            }
        } } }
        XCTAssertNotEqual(PlanMaker.make(goal: .muscle, days: 6, equipment: Set(Equipment.allCases), easyOnKnee: false, mobility: false).days[0].items.map(\.ref),
                          PlanMaker.make(goal: .muscle, days: 6, equipment: Set(Equipment.allCases), easyOnKnee: false, mobility: false).days[3].items.map(\.ref))
        XCTAssertTrue(PlanMaker.alternatives("back-squat", easyOnKnee: true).prefix(4).contains("leg-press"))
        XCTAssertFalse(PlanMaker.alternatives("hip-cars").isEmpty)
        XCTAssertTrue(PlanMaker.gaps(PlanCatalog.fiveByFive, easyOnKnee: true).contains { $0.muscle == .calves })
    }
}
