import XCTest
@testable import HeatCore

final class MobilityTests: XCTestCase {
    let t0 = Date(timeIntervalSince1970: 1_800_000_000) // Fri 15 Jan 2027, 08:00 UTC
    func at(days: Double, hours: Double = 0) -> Date { t0.addingTimeInterval(days * 86_400 + hours * 3600) }

    var utcMonday: Calendar {
        var c = Calendar(identifier: .gregorian)
        c.timeZone = TimeZone(identifier: "UTC")!
        c.firstWeekday = 2
        return c
    }

    // MARK: Catalog

    func testIDsAreUniqueAndTextIsComplete() {
        let ids = MobilityCatalog.all.map(\.id)
        XCTAssertEqual(Set(ids).count, ids.count, "move ids are unique")
        let routineIDs = MobilityCatalog.routines.map(\.id)
        XCTAssertEqual(Set(routineIDs).count, routineIDs.count, "routine ids are unique")
        XCTAssertGreaterThanOrEqual(MobilityCatalog.all.count, 35)
        for m in MobilityCatalog.all {
            XCTAssert((3...6).contains(m.steps.count), "\(m.id): 3 to 6 steps")
            XCTAssert((2...4).contains(m.mistakes.count), "\(m.id): 2 to 4 mistakes")
            XCTAssert((1...3).contains(m.tips.count), "\(m.id): 1 to 3 tips")
            XCTAssertFalse(m.areas.isEmpty, m.id)
            XCTAssert((m.seconds == nil) != (m.reps == nil), "\(m.id): seconds or reps, not both")
            XCTAssertGreaterThanOrEqual(m.sets, 1, m.id)
            if m.kind == .hold { XCTAssertNotNil(m.seconds, m.id) }
            // The planks of the FIFA 11+ are work, not a stretch.
            if m.timing == .beforeSport, !m.stretched.isEmpty { XCTAssertNotEqual(m.kind, .hold, "\(m.id): no static holds before sport") }
            if let s = m.seconds, m.kind == .hold, m.areas.first != .balance {
                XCTAssert((10...60).contains(s), "\(m.id): hold of 10 to 60 s")
            }
        }
        for area in BodyArea.allCases where area != .wholeBody {
            XCTAssertFalse(MobilityCatalog.moves(in: area).isEmpty, "\(area) has moves")
        }
    }

    func testElevenPlusBeforeAMatchHasNoStrengthPart() {
        let strength = Set(MobilityCatalog.elevenStrength.map(\.id))
        XCTAssertTrue(strength.isDisjoint(with: MobilityCatalog.elevenMatch.steps.map(\.moveID)))
        XCTAssertTrue(strength.isSubset(of: MobilityCatalog.elevenFull.steps.map(\.moveID)))
        for r in [MobilityCatalog.elevenFull, MobilityCatalog.elevenMatch] { print(r.name, GuidedTimeline.make(r).totalSeconds / 60, "min") }
    }

    func testEveryRoutineRefersToMovesThatExist() {
        for r in MobilityCatalog.routines {
            XCTAssertFalse(r.steps.isEmpty, r.id)
            for s in r.steps { XCTAssertNotNil(MobilityCatalog.move(s.moveID), "\(r.id) → \(s.moveID)") }
            XCTAssertTrue(GuidedTimeline.make(r).missingMoveIDs.isEmpty, r.id)
        }
    }

    func testBuiltInRoutinesFollowTheirRules() {
        let before = MobilityCatalog.beforeGame.steps.compactMap { MobilityCatalog.move($0.moveID) }
        XCTAssertFalse(before.contains { $0.kind == .hold }, "no static holds before a game")
        let after = MobilityCatalog.afterGame.steps.compactMap { MobilityCatalog.move($0.moveID) }
        XCTAssertTrue(after.allSatisfy { $0.kind == .hold }, "slow stretches after a game")

        let daily = MobilityCatalog.daily
        let minutes = GuidedTimeline.make(daily).totalSeconds / 60
        XCTAssert((8...10).contains(minutes), "short daily is 8 to 10 minutes, is \(minutes)")
        let firstTwo = daily.steps.prefix(2).compactMap { MobilityCatalog.move($0.moveID)?.areas.first }
        XCTAssertEqual(Set(firstTwo), [.hip, .ankle], "hips and ankles first")

        let beforeMin = GuidedTimeline.make(MobilityCatalog.beforeGame).totalSeconds / 60
        XCTAssert((8...15).contains(beforeMin), "before a game: \(beforeMin) min")
        let afterMin = GuidedTimeline.make(MobilityCatalog.afterGame).totalSeconds / 60
        XCTAssert((10...16).contains(afterMin), "after a game: \(afterMin) min")
    }

    // MARK: Timeline

    func testTimelineOrderSidesPausesAndTotal() {
        let r = MobilityRoutine(id: "t", name: "Test", steps: [
            RoutineStep("calf-stretch-straight", seconds: 30, sets: 2), // per side, hold
            RoutineStep("cat-cow", reps: 5),                             // not per side, 4 s a repetition
            RoutineStep("no-such-move"),
        ])
        let tl = GuidedTimeline.make(r)
        let kinds = tl.steps.map(\.kind)
        XCTAssertEqual(kinds, [.work, .switchSides, .work, .restBetweenSets, .work, .switchSides, .work, .nextMove, .work])
        XCTAssertEqual(tl.steps.map(\.side), [.left, nil, .right, nil, .left, nil, .right, nil, nil])
        XCTAssertEqual(tl.steps[4].set, 2)
        XCTAssertEqual(tl.steps[0].holdSeconds, 30)
        XCTAssertEqual(tl.steps[8].reps, 5)
        XCTAssertNil(tl.steps[8].holdSeconds)
        // 4 × 30 + 2 × 5 + 10 + 10 + 5 × 4
        XCTAssertEqual(tl.totalSeconds, 120 + 10 + 10 + 10 + 20)
        XCTAssertEqual(tl.workSeconds, 140)
        XCTAssertEqual(tl.missingMoveIDs, ["no-such-move"])
        // Each step starts where the one before it ends.
        for (a, b) in zip(tl.steps, tl.steps.dropFirst()) { XCTAssertEqual(a.startsAt + a.seconds, b.startsAt) }
        XCTAssertEqual(tl.steps.first?.startsAt, 0)
        XCTAssertNotEqual(tl.steps.last?.kind, .nextMove, "no pause at the end")

        let done = tl.doneItems
        XCTAssertEqual(done.map(\.moveID), ["calf-stretch-straight", "cat-cow"])
        XCTAssertEqual(done[0].sets, 2)
        XCTAssertEqual(done[0].seconds, 120)
        XCTAssertEqual(done[1].seconds, 20)
    }

    func testTimelineUsesMoveDefaultsAndEmptyRoutine() {
        let move = MobilityCatalog.move("butterfly-stretch")!
        let tl = GuidedTimeline.make(MobilityRoutine(name: "x", steps: [RoutineStep(move.id)]))
        XCTAssertEqual(tl.steps.filter { $0.kind == .work }.count, move.sets)
        XCTAssertEqual(tl.steps.first?.holdSeconds, move.seconds)
        XCTAssertEqual(tl.steps.first?.side, nil, "butterfly is not per side")

        let empty = GuidedTimeline.make(MobilityRoutine(name: "e", steps: []))
        XCTAssertTrue(empty.steps.isEmpty)
        XCTAssertEqual(empty.totalSeconds, 0)
    }

    // MARK: Numbers

    func testDaysPerWeek() {
        var log = MobilityLog()
        // t0 is a Friday. Two sessions on the same day count as one day.
        for d in [0.0, 0.0, -1, -4, -7, -14] {
            log.add(MobilitySession(start: at(days: d), end: at(days: d, hours: 0.2)))
        }
        let weeks = log.daysPerWeek(weeks: 3, now: t0, calendar: utcMonday)
        XCTAssertEqual(weeks.count, 3)
        XCTAssertEqual(weeks.map(\.days), [1, 1, 3])
        XCTAssertEqual(utcMonday.component(.weekday, from: weeks[2].weekStart), 2, "weeks start on Monday")
        XCTAssertLessThan(weeks[0].weekStart, weeks[1].weekStart)
        XCTAssertTrue(log.daysPerWeek(weeks: 0, now: t0).isEmpty)
    }

    func testMinutesPerArea() {
        // knee-to-wall has two areas (ankle, calf); cat-cow has one (back).
        let s1 = MobilitySession(start: at(days: 0), end: at(days: 0, hours: 0.2), items: [
            MobilityDoneItem(moveID: "knee-to-wall", sets: 1, seconds: 120),
            MobilityDoneItem(moveID: "cat-cow", sets: 1, seconds: 60),
            MobilityDoneItem(moveID: "deleted-own-move", sets: 1, seconds: 600),
        ])
        let old = MobilitySession(start: at(days: -30), end: at(days: -30, hours: 0.2), items: [
            MobilityDoneItem(moveID: "cat-cow", sets: 1, seconds: 600),
        ])
        let m = MobilityMath.minutesPerArea([s1, old], from: at(days: -7), to: at(days: 1))
        XCTAssertEqual(m[.ankle] ?? 0, 1, accuracy: 1e-9)
        XCTAssertEqual(m[.calf] ?? 0, 1, accuracy: 1e-9)
        XCTAssertEqual(m[.back] ?? 0, 1, accuracy: 1e-9)
        XCTAssertNil(m[.hip])
        XCTAssertEqual(m.values.reduce(0, +), 3, accuracy: 1e-9, "the shares add up to the known time")
    }

    func testPainTrend() {
        var log = MobilityLog()
        log.add(MobilitySession(start: at(days: -2), end: at(days: -2), kneePain: 4, note: "after game"))
        log.add(MobilitySession(start: at(days: -5), end: at(days: -5), kneePain: 12))
        log.add(MobilitySession(start: at(days: -1), end: at(days: -1)))
        log.add(MobilitySession(start: at(days: 0), end: at(days: 0), kneePain: 2))
        let p = log.painTrend()
        XCTAssertEqual(p.map(\.pain), [10, 4, 2], "oldest first, no-value sessions left out, clamped to 10")
        XCTAssertEqual(p[1].note, "after game")
        XCTAssertEqual(log.painTrend(from: at(days: -3), to: at(days: -0.5)).map(\.pain), [4])
    }

    func testRehabAndMeasures() {
        var log = MobilityLog()
        let item = RehabItem(name: "From my physio", sets: 3, reps: 10, timesPerWeek: 3)
        log.rehab.append(item)
        log.markRehabDone(item.id, at: at(days: 0))
        log.markRehabDone(item.id, at: at(days: -2))
        log.markRehabDone(item.id, at: at(days: -8))
        XCTAssertEqual(log.rehabTimesThisWeek(item.id, now: t0, calendar: utcMonday), 2)

        log.add(MobilityMeasure(kind: .kneeToWall, side: .left, date: at(days: 0), value: 11))
        log.add(MobilityMeasure(kind: .kneeToWall, side: .left, date: at(days: -10), value: 9))
        log.add(MobilityMeasure(kind: .kneeToWall, side: .right, date: at(days: -10), value: 8))
        XCTAssertEqual(log.series(.kneeToWall, side: .left).map(\.value), [9, 11])
        XCTAssertEqual(MeasureKind.kneeToWall.unit, "cm")
    }

    func testOwnRoutinesCannotReplaceBuiltIns() {
        var log = MobilityLog()
        var changed = MobilityCatalog.daily
        changed.steps = []
        log.save(changed)
        XCTAssertTrue(log.routines.isEmpty, "a built-in routine is not changed")
        var mine = MobilityRoutine(name: "Mine", steps: [RoutineStep("cat-cow")])
        log.save(mine)
        mine.name = "Mine 2"
        log.save(mine)
        XCTAssertEqual(log.routines.map(\.name), ["Mine 2"])
        XCTAssertEqual(log.allRoutines.count, MobilityCatalog.routines.count + 1)
        XCTAssertEqual(log.routine(mine.id)?.name, "Mine 2")
    }

    // MARK: File

    func testFileRoundTrip() throws {
        var log = MobilityLog()
        let tl = GuidedTimeline.make(MobilityCatalog.daily)
        log.add(MobilitySession(start: t0, end: t0.addingTimeInterval(tl.totalSeconds), routineID: MobilityCatalog.daily.id,
                                routineName: MobilityCatalog.daily.name, items: tl.doneItems, kneePain: 3, note: "ok",
                                workoutID: UUID()))
        log.save(MobilityRoutine(name: "Mine", summary: "s", steps: [RoutineStep("cat-cow", reps: 4, sets: 2)]))
        let item = RehabItem(name: "Clinician exercise", sets: 2, holdSeconds: 20, timesPerWeek: 5, note: "n")
        log.rehab.append(item)
        log.markRehabDone(item.id, at: t0)
        log.add(MobilityMeasure(kind: .deepSquatHold, side: .both, date: t0, value: 45))

        let url = FileManager.default.temporaryDirectory.appendingPathComponent("mobility-\(UUID().uuidString).json")
        defer { try? FileManager.default.removeItem(at: url) }
        try log.write(url)
        XCTAssertEqual(MobilityLog.read(url), log)
        XCTAssertEqual(MobilityLog.read(url.appendingPathExtension("missing")), MobilityLog(), "no file → empty log")
    }

    func testOldFileWithMissingFields() throws {
        let json = """
        {"sessions":[{"start":"2027-01-15T08:00:00Z","items":[{"moveID":"cat-cow","sets":1,"seconds":30}]}],
         "routines":[{"name":"Old","steps":[{"moveID":"cat-cow"}]}],
         "rehab":[{"name":"Old rehab"}]}
        """
        let url = FileManager.default.temporaryDirectory.appendingPathComponent("mobility-old-\(UUID().uuidString).json")
        defer { try? FileManager.default.removeItem(at: url) }
        try Data(json.utf8).write(to: url)
        let log = MobilityLog.read(url)
        XCTAssertEqual(log.sessions.count, 1)
        XCTAssertEqual(log.sessions[0].end, log.sessions[0].start)
        XCTAssertNil(log.sessions[0].kneePain)
        XCTAssertEqual(log.routines.first?.name, "Old")
        XCTAssertFalse(log.routines.first?.id.isEmpty ?? true)
        XCTAssertEqual(log.rehab.first?.timesPerWeek, 3)
        XCTAssertEqual(log.rehab.first?.active, true)
        XCTAssertTrue(log.measures.isEmpty)
        XCTAssertTrue(log.rehabDone.isEmpty)

        let empty = try JSONDecoder().decode(MobilityLog.self, from: Data("{}".utf8))
        XCTAssertEqual(empty, MobilityLog())
    }

    func testTheGuidedClockGoesOnWhileThePhoneIsLocked() {
        let t = GuidedTimeline.make(MobilityRoutine(name: "x", steps: [RoutineStep("half-kneeling-hip-flexor"), RoutineStep("cat-cow")]))
        let first = t.steps[0].seconds, pause = t.steps[1].seconds
        let a = t.advance(index: 0, left: first, by: first + pause + 3)
        XCTAssertEqual(a.index, 2); XCTAssertEqual(a.left, t.steps[2].seconds - 3, accuracy: 0.001); XCTAssertEqual(a.ended, [0, 1])
        let wait = t.steps.firstIndex(where: GuidedTimeline.waits)!
        XCTAssertEqual(t.advance(index: 0, left: first, by: 100_000).index, wait, "repetitions wait for a tap")
        XCTAssertEqual(t.signals(index: 0, left: first).count, wait)
        XCTAssertEqual(t.signals(index: 0, left: first)[1].seconds, first + pause)
        XCTAssertEqual(t.items(done: [0, 1]).map(\.seconds), [first], "a pause is no work")
        XCTAssertEqual(t.items(done: [0, 2])[0].seconds, first + t.steps[2].seconds)
    }
}
