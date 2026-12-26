import XCTest
@testable import HeatCore

final class BodyTests: XCTestCase {
    let t0 = Date(timeIntervalSince1970: 1_800_000_000)
    func day(_ n: Double) -> Date { t0.addingTimeInterval(n * 86_400) }

    func testStateKeepsTheLastValueOfEachNumber() {
        var log = BodyLog()
        log.save(BodyEntry(date: day(30), values: [.weight: 82, .leftArm: 38]))
        log.save(BodyEntry(date: day(0), values: [.weight: 80, .bodyFat: 20, .waist: 85]))
        XCTAssertEqual(log.state()[.weight], 82); XCTAssertEqual(log.state()[.waist], 85)
        XCTAssertNil(log.state(at: day(10))[.leftArm]); XCTAssertEqual(log.state(at: day(10))[.weight], 80)
        XCTAssertEqual(log.series(.weight).map(\.value), [80, 82])
        XCTAssertEqual(log.leanSeries.map(\.value)[0], 64, accuracy: 1e-9)
        XCTAssertEqual(log.leanSeries.map(\.value)[1], 65.6, accuracy: 1e-9)
    }

    func testChangeAndEmptyEntry() {
        var log = BodyLog(), e = BodyEntry(date: day(0), values: [.neck: 38])
        log.save(e); e[.neck] = 39; log.save(e)
        XCTAssertEqual(log.series(.neck).map(\.value), [39])
        e[.neck] = nil; log.save(e)
        XCTAssertTrue(log.entries.isEmpty)
    }

    /// Worked by hand: man, 178 cm, neck 38, waist 86: 495 / (1.0324 − 0.19077·log10 48 + 0.15456·log10 178) − 450 = 17.2
    func testTapeBodyFat() throws {
        XCTAssertEqual(try XCTUnwrap(BodyMath.tapeBodyFat(sex: .male, heightCm: 178, neck: 38, waist: 86, hips: nil)), 17.2, accuracy: 0.3)
        XCTAssertNil(BodyMath.tapeBodyFat(sex: .male, heightCm: 178, neck: 40, waist: 41, hips: nil))
        XCTAssertNil(BodyMath.tapeBodyFat(sex: .female, heightCm: 165, neck: 32, waist: 70, hips: nil))
    }

    func testGoalProgressBothWays() {
        XCTAssertEqual(BodyMath.progress(first: 90, now: 85, goal: 80), 0.5)       // less is the goal
        XCTAssertEqual(BodyMath.progress(first: 36, now: 37, goal: 40), 0.25)
        XCTAssertEqual(BodyMath.progress(first: 36, now: 35, goal: 40), 0)
        XCTAssertNil(BodyMath.progress(first: 40, now: 41, goal: 40))
    }

    func testUnitsAndFile() throws {
        XCTAssertEqual(LengthUnit.inch.toCm(15), 38.1, accuracy: 1e-9); XCTAssertEqual(LengthUnit.inch.text(cm: 38.1), "15 in")
        var log = BodyLog(); log.heightCm = 180; log.goal = BodyEntry(date: day(100), values: [.bodyFat: 12])
        log.save(BodyEntry(date: day(0), values: [.waist: 80]))
        let url = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try log.write(url); defer { try? FileManager.default.removeItem(at: url) }
        XCTAssertEqual(BodyLog.read(url), log)
        XCTAssertEqual(try JSONDecoder().decode(BodyLog.self, from: Data("{}".utf8)), BodyLog())
    }
}
