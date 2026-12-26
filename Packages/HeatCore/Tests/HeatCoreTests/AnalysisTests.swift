import XCTest
@testable import HeatCore

final class AnalysisTests: XCTestCase {
    let lat0 = 50.0, lon0 = -30.0

    /// Fixes at 1 Hz along field-coordinate waypoints (u, v) on a field turned by `angle`, `speed` m/s.
    func game(_ waypoints: [(Double, Double)], angle: Double, speed: Double, pauseAt: [Int: Int] = [:],
              noise: Double = 0) -> [Fix] {
        let frame = LocalFrame(lat0: lat0, lon0: lon0)
        let field = Field(center: XY(0, 0), angle: angle, length: 1, width: 1)
        var out: [Fix] = []
        var t = 0.0
        var rng = SystemRandomNumberGenerator()
        func emit(_ u: Double, _ v: Double) {
            let p = field.fromField(XY(u + (noise > 0 ? Double.random(in: -noise...noise, using: &rng) : 0),
                                       v + (noise > 0 ? Double.random(in: -noise...noise, using: &rng) : 0)))
            let ll = frame.unproject(p)
            out.append(Fix(t: t, lat: ll.lat, lon: ll.lon, accuracy: 4))
            t += 1
        }
        for k in 0..<(waypoints.count - 1) {
            let a = waypoints[k], b = waypoints[k + 1]
            let d = hypot(b.0 - a.0, b.1 - a.1)
            let n = max(1, Int((d / speed).rounded()))
            for s in 0..<n { emit(a.0 + (b.0 - a.0) * Double(s) / Double(n), a.1 + (b.1 - a.1) * Double(s) / Double(n)) }
            for _ in 0..<(pauseAt[k + 1] ?? 0) { emit(b.0, b.1) }
        }
        emit(waypoints.last!.0, waypoints.last!.1)
        return out
    }

    func testProjectionRoundTrip() {
        let f = LocalFrame(lat0: lat0, lon0: lon0)
        let p = f.project(lat: lat0 + 0.001, lon: lon0 + 0.001)
        XCTAssertEqual(p.y, 111.32, accuracy: 0.01)
        XCTAssertEqual(p.x, 111.32 * cos(lat0 * .pi / 180), accuracy: 0.01)
        let back = f.unproject(p)
        XCTAssertEqual(back.lat, lat0 + 0.001, accuracy: 1e-9)
        XCTAssertEqual(back.lon, lon0 + 0.001, accuracy: 1e-9)
    }

    func testSoccerFieldFollowsThePlayDirectionAndSize() {
        let angle = 0.6
        let runs = (0..<6).flatMap { _ in [(-40.0, -10.0), (40.0, 10.0), (-40.0, 10.0), (40.0, -10.0)] }
        let a = GameAnalysis.analyze(fixes: game(runs, angle: angle, speed: 4), sport: .soccer)!
        // the long axis is the play direction (an angle and the angle + π are the same axis)
        let diff = abs(remainder(a.field.angle - angle, .pi))
        XCTAssertLessThan(diff, 0.08)
        XCTAssertEqual(a.field.length, 80, accuracy: 8)
        XCTAssertGreaterThanOrEqual(a.field.width, Sport.soccerMinimum.width)
        // the true centre (lat0, lon0) in the analysis frame, which starts at the first fix
        let truth = a.frame.project(lat: lat0, lon: lon0)
        XCTAssertEqual(a.field.center.x, truth.x, accuracy: 4)
        XCTAssertEqual(a.field.center.y, truth.y, accuracy: 4)
    }

    func testPickleballUsesTheCourtSize() {
        let pts = (0..<20).flatMap { _ in [(-6.0, -2.0), (-6.0, 2.0), (-2.0, 0.0)] }
        let a = GameAnalysis.analyze(fixes: game(pts, angle: 1.2, speed: 1.5), sport: .pickleball)!
        XCTAssertEqual(a.field.length, 13.41)
        XCTAssertEqual(a.field.width, 6.10)
    }

    func testHeatmapIsHotWhereThePlayerStood() {
        // a known court; 3 minutes at (10, 3), short walks elsewhere
        let field = Field(center: XY(0, 0), angle: 0, length: 28, width: 15)
        var samples: [Sample] = []
        var t = 0.0
        for _ in 0..<180 { samples.append(Sample(t: t, p: XY(10, 3), speed: 0)); t += 1 }
        for k in 0..<20 { samples.append(Sample(t: t, p: XY(10 - Double(k), 3 - Double(k) * 0.15), speed: 1)); t += 1 }
        let h = Heatmap.build(samples, field: field, cell: 1)
        var best = (c: 0, r: 0, v: -1.0)
        for r in 0..<h.rows { for c in 0..<h.cols where h.value(col: c, row: r) > best.v { best = (c, r, h.value(col: c, row: r)) } }
        let peak = XY(h.origin.x + (Double(best.c) + 0.5) * h.cell, h.origin.y + (Double(best.r) + 0.5) * h.cell)
        XCTAssertEqual(peak.x, 10, accuracy: 1)
        XCTAssertEqual(peak.y, 3, accuracy: 1)
        // the blur keeps time: the total stays close to the game length
        XCTAssertEqual(h.values.reduce(0, +), t, accuracy: 2)
    }

    func testCourtIsCentredOnThePlayNotOnWhereThePlayerStood() {
        // long wait at one end, then runs to the other end
        var w: [(Double, Double)] = [(12, 0)]
        for _ in 0..<4 { w += [(-12, 2), (12, -2)] }
        let fixes = game(w, angle: 0.3, speed: 3, pauseAt: [1: 1, 2: 120])
        let a = GameAnalysis.analyze(fixes: fixes, sport: .basketball)!
        let truth = a.frame.project(lat: lat0, lon: lon0)
        XCTAssertEqual(hypot(a.field.center.x - truth.x, a.field.center.y - truth.y), 0, accuracy: 3)
        XCTAssertGreaterThan(a.halves.max()!, 0.6, "most time in one half")
    }

    func testGPSJumpsAndPoorFixesAreDropped() {
        var fixes = game([(-20, 0), (20, 0)], angle: 0, speed: 2)
        let frame = LocalFrame(lat0: lat0, lon0: lon0)
        let far = frame.unproject(XY(300, 300))
        fixes.insert(Fix(t: 5.5, lat: far.lat, lon: far.lon, accuracy: 4), at: 6)      // impossible speed
        fixes.insert(Fix(t: 7.5, lat: lat0, lon: lon0, accuracy: 65), at: 9)            // poor accuracy
        let a = GameAnalysis.analyze(fixes: fixes, sport: .soccer)!
        XCTAssertEqual(a.droppedFixes, 2)
        XCTAssertEqual(a.distance, 40, accuracy: 4)
    }

    func testSprintsAreFoundAndShortBurstsAreNot() {
        // walk, a 5 s sprint at 7 m/s, walk, a 1 s burst
        let w: [(Double, Double)] = [(-40, 0), (-30, 0), (5, 0), (10, 0), (17, 0), (22, 0)]
        var fixes: [Fix] = []
        let frame = LocalFrame(lat0: lat0, lon0: lon0)
        var t = 0.0
        let speeds = [1.0, 7.0, 1.0, 7.0, 1.0]
        for k in 0..<5 {
            let a = w[k], b = w[k + 1]
            let n = Int(((b.0 - a.0) / speeds[k]).rounded())
            for s in 0..<n {
                let ll = frame.unproject(XY(a.0 + (b.0 - a.0) * Double(s) / Double(n), 0))
                fixes.append(Fix(t: t, lat: ll.lat, lon: ll.lon)); t += 1
            }
        }
        let a = GameAnalysis.analyze(fixes: fixes, sport: .soccer)!
        XCTAssertEqual(a.sprints.count, 1, "from positions only")
        guard let first = a.sprints.first else { return }
        XCTAssertEqual(first.end - first.start, 3, accuracy: 2)
        XCTAssertEqual(a.topSpeed, 7, accuracy: 1.5)
        // with the GPS chip's Doppler speed the sprint has its full length
        let withSpeed = fixes.enumerated().map { i, f -> Fix in
            var g = f; g.speed = (i >= 10 && i < 15) || (i >= 20 && i < 21) ? 7 : 1; return g }
        let b = GameAnalysis.analyze(fixes: withSpeed, sport: .soccer)!
        XCTAssertEqual(b.sprints.count, 1)
        XCTAssertEqual(b.sprints.first.map { $0.end - $0.start } ?? 0, 4, accuracy: 0.01)
    }

    func testHeartRateOnlyInsideTheGame() {
        let fixes = game([(-10, 0), (10, 0)], angle: 0, speed: 1)
        let heart = [HeartSample(t: -100, bpm: 60), HeartSample(t: 5, bpm: 140), HeartSample(t: 10, bpm: 160)]
        let a = GameAnalysis.analyze(fixes: fixes, sport: .basketball, heart: heart)!
        XCTAssertEqual(a.heart.count, 2)
        XCTAssertEqual(a.meanHeart!, 150, accuracy: 0.001)
        XCTAssertEqual(a.maxHeart, 160)
    }

    func testTooFewFixesGivesNothing() {
        XCTAssertNil(GameAnalysis.analyze(fixes: [], sport: .soccer))
        XCTAssertNil(GameAnalysis.analyze(fixes: [Fix(t: 0, lat: lat0, lon: lon0)], sport: .soccer))
    }

    /// The map heatmap is north-up and its hot spot is where the player stood, in real map coordinates.
    func testMapHeatmapHotSpotIsAtTheRealPlace() {
        let lat0 = 50.0, lon0 = -30.0
        let frame = LocalFrame(lat0: lat0, lon0: lon0)
        var fixes: [Fix] = []
        // 10 minutes standing 20 m east and 10 m north of the start, then a walk back and forth along a 40 m line
        for k in 0..<600 {
            let ll = frame.unproject(XY(20 + Double(k % 2) * 0.3, 10))
            fixes.append(Fix(t: Double(k), lat: ll.lat, lon: ll.lon))
        }
        for k in 0..<200 {
            let x = -20 + Double(k % 40)
            let ll = frame.unproject(XY(x, -10))
            fixes.append(Fix(t: 600 + Double(k), lat: ll.lat, lon: ll.lon))
        }
        let a = GameAnalysis.analyze(fixes: fixes, sport: .soccer)!
        let h = a.mapHeatmap
        let best = h.values.indices.max { h.values[$0] < h.values[$1] }!
        let c = best % h.cols, r = best / h.cols
        // cell centre -> local metres -> lat/lon -> metres from the true spot
        let local = XY(a.mapArea.center.x + h.origin.x + (Double(c) + 0.5) * h.cell,
                       a.mapArea.center.y + h.origin.y + (Double(r) + 0.5) * h.cell)
        let ll = a.frame.unproject(local)
        let truth = frame.project(lat: ll.lat, lon: ll.lon)
        XCTAssertEqual(truth.x, 20, accuracy: 2.5)
        XCTAssertEqual(truth.y, 10, accuracy: 2.5)
        XCTAssertEqual(a.mapArea.angle, 0)
        // the grid covers every point
        XCTAssertGreaterThanOrEqual(Double(h.cols) * h.cell, 40)
    }
}
