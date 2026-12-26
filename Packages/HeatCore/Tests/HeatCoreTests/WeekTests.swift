import XCTest
@testable import HeatCore

final class WeekTests: XCTestCase {
    let t0 = Date(timeIntervalSince1970: 1_800_000_000)
    var cal: Calendar { var c = Calendar(identifier: .gregorian); c.timeZone = TimeZone(identifier: "UTC")!; return c }
    func w(_ id: String, _ hour: Double, _ min: Double, _ k: TrainingKind, hard: Bool = false, e: Double? = nil, h: Double? = nil) -> WeekWorkout {
        let s = t0.addingTimeInterval(hour * 3600)
        return WeekWorkout(id: id, start: s, end: s.addingTimeInterval(min * 60), kind: k, usuallyHard: hard, easyMinutes: e, hardMinutes: h)
    }

    func testMinutesByHeartRate() {
        let z = HeartZones(maxBPM: 200)
        // 10 min at 140 (70%: easy), 5 min at 160 (80%: hard), 5 min at 100 (50%: neither), one sample each 5 s
        let s = (0..<240).map { HeartSample(t: Double($0) * 5, bpm: $0 < 120 ? 140 : $0 < 180 ? 160 : 100) }
        let m = z.aerobicMinutes(s, end: 1200)
        XCTAssertEqual(m.easy, 10, accuracy: 0.01); XCTAssertEqual(m.hard, 5, accuracy: 0.01); XCTAssertEqual(m.covered, 20, accuracy: 0.01)
        XCTAssertEqual(z.zoneSeconds(s, end: 1200), [0, 300, 0, 600, 300, 0])
        XCTAssertEqual([99.0, 100, 119, 120, 180, 230].map(z.zone), [0, 1, 1, 2, 5, 5])
    }

    func testALongGapIsNotFilled() {
        let m = HeartZones(maxBPM: 200).aerobicMinutes([HeartSample(t: 0, bpm: 170), HeartSample(t: 3600, bpm: 170)], end: 3660)
        XCTAssertEqual(m.hard, 2, accuracy: 0.01)
    }

    func testSummaryCountsEachEventOnce() {
        let week = DateInterval(start: t0, duration: 7 * 86_400)
        let s = WeekMath.summary([
            w("strava", 1, 40, .aerobic, hard: true), w("watch", 1.02, 38, .aerobic, hard: true, e: 20, h: 15),
            w("walk", 30, 30, .aerobic), w("lift", 50, 60, .strength), w("lift2", 51.5, 10, .strength),
            w("stretch", 1.2, 10, .mobility), w("before", -5, 50, .aerobic)],
            steps: [t0: 6000, t0.addingTimeInterval(86_400): 10_000, t0.addingTimeInterval(-86_400): 99_999], in: week, calendar: cal)
        XCTAssertEqual(s.easyMinutes, 50, accuracy: 0.01); XCTAssertEqual(s.hardMinutes, 15, accuracy: 0.01)
        XCTAssertEqual(s.aerobicCredit, 80, accuracy: 0.01); XCTAssertEqual(s.estimated, 1)
        XCTAssertEqual(s.strengthDays, 1); XCTAssertEqual(s.strengthMinutes, 70, accuracy: 0.01)
        XCTAssertEqual(s.mobilityDays, 1); XCTAssertEqual(s.stepsPerDay, 8000)
    }
}
