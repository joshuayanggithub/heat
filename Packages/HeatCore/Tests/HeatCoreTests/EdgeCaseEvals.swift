import Foundation
import XCTest
@testable import HeatCore

/// GPS edge cases for heatmaps and numbers: standing still, wrist-down gaps, multipath jumps, leaving the field,
/// indoor play.
final class EdgeCaseEvals: XCTestCase {
    typealias M = MovementEvals
    let frame = LocalFrame(lat0: 50.0, lon0: -30.0)
    let field = PlayRect(center: XY(0, 0), angle: 0.3, length: 100, width: 60)

    static func trueDistance(_ t: [(t: Double, p: XY, v: Double)]) -> Double {
        zip(t, t.dropFirst()).map { hypot($1.p.x - $0.p.x, $1.p.y - $0.p.y) }.reduce(0, +)
    }

    func testDistanceIsRightWithAndWithoutDoppler() {
        for doppler in [true, false] {
            var errs: [Double] = []
            for seed in UInt64(1)...5 {
                let g = M.playWithRuns(field: field, runs: 8, runLength: 30...50, runSpeed: 5...7, seed: seed)
                let a = GameAnalysis.analyze(fixes: M.record(g.truth, frame: frame, doppler: doppler, seed: seed),
                                             sport: .soccer)!
                errs.append(a.distance / Self.trueDistance(g.truth) - 1)
            }
            print("EDGE distance error, Doppler \(doppler): " + errs.map { String(format: "%+.0f%%", $0 * 100) }.joined(separator: " "))
            // the watch always gives Doppler (within ±3%); routes without it are within ±15%
            for e in errs { XCTAssertLessThan(abs(e), doppler ? 0.03 : 0.15) }
        }
    }

    func testStandingStillAddsNoDistanceRunsOrLaps() {
        for doppler in [true, false] {
            let truth = (0..<600).map { (t: Double($0), p: XY(5, 5), v: 0.0) }
            let a = GameAnalysis.analyze(fixes: M.record(truth, frame: frame, doppler: doppler, seed: 9), sport: .soccer)!
            print("EDGE standing 10 min, Doppler \(doppler): \(Int(a.distance)) m, \(a.runs.count) runs, \(a.laps.count) laps")
            XCTAssertLessThan(a.distance, doppler ? 20 : 60)
            XCTAssertTrue(a.runs.isEmpty)
            XCTAssertTrue(a.laps.isEmpty)
            XCTAssertGreaterThan(a.zones.walk / a.zones.total, 0.95)
        }
    }

    func testWristDownGapIsNotAStraightLine() {
        let g = M.playWithRuns(field: field, runs: 8, runLength: 30...50, runSpeed: 5...7, seed: 4)
        var fixes = M.record(g.truth, frame: frame, seed: 4)
        let t0 = fixes[fixes.count / 2].t
        fixes.removeAll { $0.t > t0 && $0.t < t0 + 120 }            // 2 minutes with no GPS
        let a = GameAnalysis.analyze(fixes: fixes, sport: .soccer)!
        let truthNoGap = g.truth.filter { !($0.t > t0 && $0.t < t0 + 120) }
        // distance must not include a jump across the gap, and must not count the missing 2 minutes
        var expected = 0.0
        for (p, q) in zip(truthNoGap, truthNoGap.dropFirst()) where q.t - p.t <= 10 { expected += hypot(q.p.x - p.p.x, q.p.y - p.p.y) }
        print("EDGE 2-min gap: distance \(Int(a.distance)) m vs \(Int(expected)) m expected")
        XCTAssertEqual(a.distance, expected, accuracy: expected * 0.12)
        XCTAssertLessThan(a.zones.total, a.duration - 100)   // the gap is not counted as time in a zone
    }

    func testMultipathJumpsAreDropped() throws {
        let park = try FieldDetectEvals.loadParks()[0]
        let truthPitch = park.pitches.first { $0.sports.contains("soccer") }!
        let pf = LocalFrame(lat0: truthPitch.outline[0].lat, lon0: truthPitch.outline[0].lon)
        let r = FieldDetect.rect(ofOutline: pf.projectAll(truthPitch.outline))
        var fixes = FieldDetectEvals.game(on: r, sport: .soccer, scenario: .full, seed: 5, frame: pf)
        var rng = FieldDetectEvals.RNG(s: 77)
        for k in stride(from: 100, to: fixes.count, by: fixes.count / 25) {     // 25 jumps of 60–150 m
            let p = pf.project(lat: fixes[k].lat, lon: fixes[k].lon)
            let a = rng.range(0, 2 * .pi), d = rng.range(60, 150)
            let ll = pf.unproject(XY(p.x + d * cos(a), p.y + d * sin(a)))
            fixes[k] = Fix(t: fixes[k].t, lat: ll.lat, lon: ll.lon, accuracy: 5)
        }
        let a = GameAnalysis.analyze(fixes: fixes, sport: .soccer, pitches: park.pitches)!
        print("EDGE 25 jumps: dropped \(a.droppedFixes), field \(a.fieldMatch.source)")
        XCTAssertGreaterThanOrEqual(a.droppedFixes, 23)
        XCTAssertEqual(a.fieldMatch.source, .mapped(id: truthPitch.id, name: truthPitch.name))
    }

    func testWalkingToTheCarStaysOffTheHeatmap() throws {
        let park = try FieldDetectEvals.loadParks()[0]
        let truthPitch = park.pitches.first { $0.sports.contains("soccer") }!
        let pf = LocalFrame(lat0: truthPitch.outline[0].lat, lon0: truthPitch.outline[0].lon)
        let r = FieldDetect.rect(ofOutline: pf.projectAll(truthPitch.outline))
        var fixes = FieldDetectEvals.game(on: r, sport: .soccer, scenario: .full, seed: 6, frame: pf)
        // then 6 minutes walking 450 m away to the car park, still recording
        let last = pf.project(lat: fixes.last!.lat, lon: fixes.last!.lon)
        let t1 = fixes.last!.t
        for k in 1...360 {
            let ll = pf.unproject(XY(last.x + 1.25 * Double(k), last.y + 0.4 * Double(k)))
            fixes.append(Fix(t: t1 + Double(k), lat: ll.lat, lon: ll.lon, accuracy: 5))
        }
        let a = GameAnalysis.analyze(fixes: fixes, sport: .soccer, pitches: park.pitches)!
        let areaSize = (Double(a.mapHeatmap.cols) * a.mapHeatmap.cell, Double(a.mapHeatmap.rows) * a.mapHeatmap.cell)
        print("EDGE walk to car: field \(a.fieldMatch.source), heat area \(Int(areaSize.0)) × \(Int(areaSize.1)) m, "
              + "off the field \(Int(a.offFieldSeconds / 60)) min")
        XCTAssertEqual(a.fieldMatch.source, .mapped(id: truthPitch.id, name: truthPitch.name))
        XCTAssertLessThan(max(areaSize.0, areaSize.1), max(r.length, r.width) + 80)
        XCTAssertGreaterThan(a.offFieldSeconds, 4 * 60)
    }

    func testIndoorPoorGPSGivesNoMap() {
        var rng = FieldDetectEvals.RNG(s: 3)
        let fixes = (0..<1200).map { k -> Fix in
            let ll = frame.unproject(XY(rng.range(-30, 30), rng.range(-30, 30)))
            return Fix(t: Double(k), lat: ll.lat, lon: ll.lon, accuracy: rng.range(25, 65))
        }
        XCTAssertNil(GameAnalysis.analyze(fixes: fixes, sport: .basketball))
    }

    // MARK: more edge cases (19 Dec)

    /// Cold start: for the first minute the fix is 35 m off and closes in, with poor accuracy.
    func testGPSWarmUpDoesNotMoveTheField() throws {
        let park = try FieldDetectEvals.loadParks()[0]
        let truthPitch = park.pitches.first { $0.sports.contains("soccer") }!
        let pf = LocalFrame(lat0: truthPitch.outline[0].lat, lon0: truthPitch.outline[0].lon)
        let r = FieldDetect.rect(ofOutline: pf.projectAll(truthPitch.outline))
        let g = M.playWithRuns(field: r, runs: 8, runLength: 30...50, runSpeed: 5...7, seed: 8)
        var fixes = M.record(g.truth, frame: pf, seed: 8)        // watch-like, with Doppler speed
        let clean = GameAnalysis.analyze(fixes: fixes, sport: .soccer, pitches: park.pitches)!
        let t0 = fixes[0].t
        for k in fixes.indices where fixes[k].t - t0 < 60 {
            let p = pf.project(lat: fixes[k].lat, lon: fixes[k].lon)
            let off = 35 * (1 - (fixes[k].t - t0) / 60)
            let ll = pf.unproject(XY(p.x + off * 0.8, p.y + off * 0.6))
            fixes[k] = Fix(t: fixes[k].t, lat: ll.lat, lon: ll.lon, accuracy: 15 + off / 2, speed: fixes[k].speed)
        }
        let a = GameAnalysis.analyze(fixes: fixes, sport: .soccer, pitches: park.pitches)!
        print("EDGE warm-up: field \(a.fieldMatch.source), distance \(Int(a.distance)) vs \(Int(clean.distance)) m")
        XCTAssertEqual(a.fieldMatch.source, .mapped(id: truthPitch.id, name: truthPitch.name))
        XCTAssertEqual(a.distance, clean.distance, accuracy: clean.distance * 0.03)
    }

    /// Half the session on one field, a 2-minute walk, half on the next field: never snap to just one of them
    /// unless one clearly holds the game; the heat must show both.
    func testMovingToASecondField() throws {
        let park = try FieldDetectEvals.loadParks()[0]
        let soccer = park.pitches.filter { $0.sports.contains("soccer") }
        let pf = LocalFrame(lat0: soccer[0].outline[0].lat, lon0: soccer[0].outline[0].lon)
        let rects = soccer.map { FieldDetect.rect(ofOutline: pf.projectAll($0.outline)) }
        // the nearest other soccer field that does not overlap the first
        let ra = rects[0]
        let j = rects.indices.dropFirst()
            .filter { hypot(rects[$0].center.x - ra.center.x, rects[$0].center.y - ra.center.y) > 60 }
            .min { hypot(rects[$0].center.x - ra.center.x, rects[$0].center.y - ra.center.y)
                 < hypot(rects[$1].center.x - ra.center.x, rects[$1].center.y - ra.center.y) }!
        let rb = rects[j]
        var fixes = FieldDetectEvals.game(on: ra, sport: .soccer, scenario: .full, seed: 2, frame: pf)
        fixes = Array(fixes.prefix(fixes.count / 2))
        var t = fixes.last!.t
        let from = pf.project(lat: fixes.last!.lat, lon: fixes.last!.lon)
        for k in 1...60 {
            let q = Double(k) / 60
            let ll = pf.unproject(XY(from.x + (rb.center.x - from.x) * q, from.y + (rb.center.y - from.y) * q))
            t += 1; fixes.append(Fix(t: t, lat: ll.lat, lon: ll.lon, accuracy: 5, speed: 1.3))
        }
        let second = FieldDetectEvals.game(on: rb, sport: .soccer, scenario: .full, seed: 3, frame: pf)
        let t2 = second[0].t
        fixes += second.prefix(second.count / 2).map { Fix(t: t + 1 + $0.t - t2, lat: $0.lat, lon: $0.lon,
                                                          accuracy: $0.accuracy, speed: $0.speed) }
        let a = GameAnalysis.analyze(fixes: fixes, sport: .soccer, pitches: park.pitches)!
        let ids = Set([soccer[0].id, soccer[j].id])
        print("EDGE two fields: field \(a.fieldMatch.source), inside \(Int(a.fieldMatch.inside * 100))%, "
              + "fields used \(a.fieldsUsed.map(\.name))")
        if case .mapped(let id, _) = a.fieldMatch.source { XCTAssertTrue(ids.contains(id), "a field that was played on") }
        XCTAssertEqual(Set(a.fieldsUsed.map(\.id)), ids, "both fields are named")
        // the heat area holds both field centres
        for r in [ra, rb] {
            let c = XY(r.center.x - a.mapArea.center.x, r.center.y - a.mapArea.center.y)
            let h = a.mapHeatmap
            XCTAssertTrue(c.x >= h.origin.x && c.x <= h.origin.x + Double(h.cols) * h.cell
                          && c.y >= h.origin.y && c.y <= h.origin.y + Double(h.rows) * h.cell, "heat covers both fields")
        }
    }

    func testVeryShortSessionStillWorks() {
        let g = M.playWithRuns(field: field, runs: 1, runLength: 20...30, runSpeed: 5...6, seed: 1)
        let fixes = Array(M.record(g.truth, frame: frame, seed: 1).prefix(90))
        let a = GameAnalysis.analyze(fixes: fixes, sport: .soccer)
        print("EDGE 90 s session: \(a == nil ? "no map" : "map, \(Int(a!.distance)) m, \(a!.laps.count) laps")")
        XCTAssertNotNil(a, "90 s of good GPS still draws")
        XCTAssertTrue(a?.laps.isEmpty ?? true)
    }

    /// Routes merged from more than one source can repeat a time or come out of order.
    func testRepeatedAndUnorderedFixes() {
        let g = M.playWithRuns(field: field, runs: 6, runLength: 30...50, runSpeed: 5...7, seed: 7)
        let fixes = M.record(g.truth, frame: frame, seed: 7)
        let clean = GameAnalysis.analyze(fixes: fixes, sport: .soccer)!
        var messy = fixes
        for k in stride(from: 50, to: messy.count - 1, by: 40) { messy.swapAt(k, k + 1) }
        messy += fixes.enumerated().filter { $0.offset % 30 == 0 }.map(\.element)   // repeats
        let a = GameAnalysis.analyze(fixes: messy, sport: .soccer)!
        print("EDGE messy order: distance \(Int(a.distance)) vs \(Int(clean.distance)) m, top \(a.topSpeed) vs \(clean.topSpeed)")
        XCTAssertEqual(a.distance, clean.distance, accuracy: clean.distance * 0.02)
        XCTAssertEqual(a.topSpeed, clean.topSpeed, accuracy: 0.3)
        XCTAssertEqual(a.duration, clean.duration, accuracy: 1)
    }

    /// Forgot to stop: walk to the car, then 12 minutes of driving (8 km), then home. The game must stay as it was.
    func testForgotToStopAndDroveHome() throws {
        let park = try FieldDetectEvals.loadParks()[0]
        let truthPitch = park.pitches.first { $0.sports.contains("soccer") }!
        let pf = LocalFrame(lat0: truthPitch.outline[0].lat, lon0: truthPitch.outline[0].lon)
        let r = FieldDetect.rect(ofOutline: pf.projectAll(truthPitch.outline))
        let g = M.playWithRuns(field: r, runs: 8, runLength: 30...50, runSpeed: 5...7, seed: 12)
        let game = M.record(g.truth, frame: pf, seed: 12)
        let clean = GameAnalysis.analyze(fixes: game, sport: .soccer, pitches: park.pitches)!
        var fixes = game
        var p = pf.project(lat: game.last!.lat, lon: game.last!.lon), t = game.last!.t
        func add(_ v: Double, _ dir: XY, _ n: Int) {
            for _ in 0..<n { p = XY(p.x + v * dir.x, p.y + v * dir.y); t += 1
                let ll = pf.unproject(p); fixes.append(Fix(t: t, lat: ll.lat, lon: ll.lon, accuracy: 5, speed: v)) }
        }
        add(1.3, XY(0.6, 0.8), 180)        // walk to the car
        add(11.5, XY(1, 0), 700)           // drive, 41 km/h
        add(1.2, XY(0, 1), 30)             // walk into the house
        for _ in 0..<600 { t += 1; let ll = pf.unproject(p); fixes.append(Fix(t: t, lat: ll.lat, lon: ll.lon, accuracy: 8, speed: 0)) }
        let a = GameAnalysis.analyze(fixes: fixes, sport: .soccer, pitches: park.pitches)!
        let h = a.mapHeatmap
        print("EDGE drove home: field \(a.fieldMatch.source), distance \(Int(a.distance)) vs \(Int(clean.distance)) m, "
              + "top \(String(format: "%.1f", a.topSpeed)) vs \(String(format: "%.1f", clean.topSpeed)), "
              + "heat \(Int(Double(h.cols) * h.cell)) × \(Int(Double(h.rows) * h.cell)) m, off \(Int(a.offFieldSeconds / 60)) min, "
              + "runs \(a.runs.count) vs \(clean.runs.count)")
        XCTAssertEqual(a.fieldMatch.source, .mapped(id: truthPitch.id, name: truthPitch.name))
        XCTAssertLessThan(a.distance, clean.distance + 400, "the drive is not running distance")
        XCTAssertGreaterThan(a.offFieldSeconds, 20 * 60, "the time after is reported as off the field")
        XCTAssertEqual(a.topSpeed, clean.topSpeed, accuracy: 0.5, "driving speed is not top speed")
        XCTAssertLessThan(Double(max(h.cols, h.rows)) * h.cell, max(r.length, r.width) + 80)
        XCTAssertEqual(a.runs.count, clean.runs.count, "no runs from the car")
        XCTAssertEqual(a.duration, clean.duration, accuracy: 60, "game time ends when the game ends")
        XCTAssertEqual(a.distance, clean.distance, accuracy: 100, "the walk to the car is cut once off the field")
    }
}
