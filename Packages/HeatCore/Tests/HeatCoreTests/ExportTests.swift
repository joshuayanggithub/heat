import XCTest
@testable import HeatCore

final class ExportTests: XCTestCase {
    let zone = TimeZone(identifier: "America/Los_Angeles")!
    let t0 = ISO8601DateFormatter().date(from: "2026-12-20T07:30:00Z")!     // 23:30 on 19 Dec in Los Angeles

    func logs() -> (StrengthLog, MobilityLog, BodyLog) {
        var s = StrengthLog()
        s.sessions = [StrengthSession(title: "Legs, \"A\"", start: t0, end: t0.addingTimeInterval(3600), items: [
            LoggedExercise(exerciseID: "back-squat", sets: [SetEntry(reps: 5, weightKg: WeightUnit.lb.toKg(135), warmup: true),
                                                            SetEntry(reps: 5, weightKg: WeightUnit.lb.toKg(227.5), effort: 8.5)])]),
                      StrengthSession(start: t0.addingTimeInterval(9000))]          // still open
        var m = MobilityLog()
        m.sessions = [MobilitySession(start: t0, end: t0.addingTimeInterval(600), routineName: "=Hips",
                                      items: [MobilityDoneItem(moveID: "couch-stretch", sets: 2, seconds: 60)], kneePain: 2)]
        var b = BodyLog()
        b.save(BodyEntry(date: t0, values: [.weight: 80.25, .leftArm: 36]))
        return (s, m, b)
    }

    func testTheMessageHasTheFinishedSessionsAndLocalDays() throws {
        let (s, m, b) = logs()
        let e = HeatExport(strength: s, mobility: m, body: b, health: nil, timeZone: zone)
        XCTAssertEqual(e.sessions.count, 2, "an open session is not sent")
        let legs = try XCTUnwrap(e.sessions.first { $0.kind == "Strength" })
        XCTAssertEqual(legs.exercises?.first?.name, ExerciseCatalog.exercise("back-squat")?.name)
        XCTAssertEqual(legs.exercises?.first?.sets.map(\.type), ["warmup", "normal"])
        XCTAssertEqual(e.body, ["2026-12-19": ["weight": 80.25, "leftArm": 36]])
        XCTAssertNil(e.health)
        let d = JSONDecoder(); d.dateDecodingStrategy = .iso8601
        XCTAssertEqual(try d.decode(HeatExport.self, from: try e.json()), e)
        XCTAssertEqual(try e.json(), try HeatExport(strength: s, mobility: m, body: b, health: nil, timeZone: zone).json(), "equal data gives equal bytes")
    }

    /// A receiver can keep this message as a test file, so both programs use the same format. Without that file only the encoding runs.
    /// To make it again: HEAT_FIXTURE=<path> swift test --filter testTheMessageForTheDashboard
    func testTheMessageForTheDashboard() throws {
        let (s, _, b) = logs()
        var m = MobilityLog()
        m.sessions = [MobilitySession(id: UUID(uuidString: "00000000-0000-0000-0000-000000000002")!, start: t0, end: t0.addingTimeInterval(600), routineName: "Ankle",
                                      items: [MobilityDoneItem(moveID: "banded-ankle-inversion", sets: 3, seconds: 90, load: MoveLoad(band: .extraLight, reps: 11)),
                                              MobilityDoneItem(moveID: "couch-stretch", sets: 2, seconds: 60)], kneePain: 2)]
        var one = s; one.sessions[0].id = UUID(uuidString: "00000000-0000-0000-0000-000000000001")!
        let soccer = SyncWorkout(id: "00000000-0000-0000-0000-000000000003", source: "Apple Health", title: "Soccer", kind: "Soccer",
                                 start: t0.addingTimeInterval(86_400), end: t0.addingTimeInterval(91_800), meters: 8000.5, kcal: 700)
        let data = try HeatExport(strength: one, mobility: m, body: b, health: [soccer], timeZone: zone).json()
        if let path = ProcessInfo.processInfo.environment["HEAT_FIXTURE"] { try data.write(to: URL(fileURLWithPath: path)) }
        let kept = URL(fileURLWithPath: #filePath).deletingLastPathComponent().appendingPathComponent("../../../../../Dashboard/tests/heat_message.json")
        if let old = try? Data(contentsOf: kept) { XCTAssertEqual(String(decoding: old, as: UTF8.self), String(decoding: data, as: UTF8.self), "make the file again") }
    }

    func testCSV() {
        let (s, m, b) = logs()
        let sets = CSVExport.strength(s, zone: zone).split(separator: "\n").map(String.init)
        XCTAssertEqual(sets.count, 3)
        XCTAssertEqual(sets[0], "title,start_time,end_time,exercise_title,set_index,set_type,weight_lbs,reps,duration_seconds,rpe")
        XCTAssertTrue(sets[2].hasPrefix("\"Legs, \"\"A\"\"\",2026-12-19T23:30:00-08:00,2026-12-20T00:30:00-08:00,"), sets[2])
        XCTAssertTrue(sets[2].hasSuffix(",1,normal,227.5,5,,8.5"), sets[2])
        XCTAssertTrue(CSVExport.mobility(m, zone: zone).contains("\n'=Hips,"), "a spreadsheet must not run a text as a formula")
        XCTAssertTrue(CSVExport.body(b, zone: zone).contains("\n2026-12-19,80.25,"))
        XCTAssertEqual(CSVExport.number(100), "100"); XCTAssertEqual(CSVExport.number(100, 0), "100"); XCTAssertEqual(CSVExport.number(nil), "")
    }

    func testSetupCode() {
        let token = String(repeating: "a", count: 32)
        let t = SyncTarget(" https://computer.example:8382/heat#\(token)\n")
        XCTAssertEqual(t?.url.absoluteString, "https://computer.example:8382/heat")
        XCTAssertEqual(t?.request(Data()).value(forHTTPHeaderField: "Authorization"), "Bearer \(token)")
        XCTAssertEqual(t?.request(nil).httpMethod, "GET")
        for bad in ["", "https://computer.example/heat", "http://computer.example/heat#\(token)", "https://computer.example/heat#short", "https:///heat#\(token)"] {
            XCTAssertNil(SyncTarget(bad), bad)
        }
    }

    func testFindExercises() {
        let hams = ExerciseCatalog.find(muscle: .hamstrings)
        XCTAssertFalse(hams.isEmpty)
        XCTAssertTrue(hams.allSatisfy { ($0.primary + $0.secondary).contains(.hamstrings) })
        XCTAssertTrue(hams[0].primary.contains(.hamstrings), "the main muscle comes first")
        XCTAssertTrue(ExerciseCatalog.find("squat", equipment: .barbell).contains { $0.id == "back-squat" })
        XCTAssertEqual(ExerciseCatalog.find().count, ExerciseCatalog.all.count)
        for e in ExerciseCatalog.all { XCTAssertFalse(e.primary.isEmpty, e.id) }
    }

    func testFindMoves() {
        XCTAssertEqual(MobilityCatalog.find().count, MobilityCatalog.all.count)
        XCTAssertTrue(MobilityCatalog.find(tag: .hipInternal).contains { $0.id == "hip-90-90-switch" })
        XCTAssertTrue(MobilityCatalog.find("hip cars").contains { $0.id == "hip-cars" })      // the short name, not in the title
        XCTAssertTrue(MobilityCatalog.find("internal rotation").contains { $0.id == "hip-90-90-switch" })
        XCTAssertTrue(MobilityCatalog.find(area: .hip, tag: .hipFlexor).contains { $0.id == "couch-stretch" })
        for m in MobilityCatalog.all {
            XCTAssertFalse(m.areas.isEmpty, m.id)
            XCTAssertFalse(m.muscles.isEmpty, "\(m.id) has no muscle")
        }
        let known = Set(MobilityCatalog.all.map(\.id))
        for t in MoveTag.allCases { XCTAssertEqual(t.ids.subtracting(known), [], "\(t) names moves that do not exist") }
    }
}
