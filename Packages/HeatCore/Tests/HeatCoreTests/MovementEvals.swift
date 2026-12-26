import Foundation
import XCTest
@testable import HeatCore

/// Evals for laps, long runs and court-length runs on made-up sessions with watch-like GPS error.
final class MovementEvals: XCTestCase {
    typealias RNG = FieldDetectEvals.RNG

    /// Watch-like recording of a true path given as (t, XY): drifting error σ, 1 m jitter, Doppler speed ± 0.3 m/s,
    /// 3% dropouts.
    static func record(_ truth: [(t: Double, p: XY, v: Double)], frame: LocalFrame, sigma: Double = 4,
                       doppler: Bool = true, seed: UInt64) -> [Fix] {
        var rng = RNG(s: seed)
        var e = XY(sigma * rng.normal(), sigma * rng.normal())
        let rho = 0.97, step = sigma * sqrt(1 - rho * rho)
        var out: [Fix] = []
        for x in truth {
            e = XY(rho * e.x + step * rng.normal(), rho * e.y + step * rng.normal())
            guard rng.next() > 0.03 else { continue }
            let ll = frame.unproject(XY(x.p.x + e.x + rng.normal(), x.p.y + e.y + rng.normal()))
            out.append(Fix(t: x.t, lat: ll.lat, lon: ll.lon, accuracy: 5,
                           speed: doppler ? max(0, x.v + 0.3 * rng.normal()) : -1))
        }
        return out
    }

    /// Follows `waypoints` at speeds from `speedAt`, 1 sample/s.
    static func walk(_ waypoints: [XY], from t0: Double, speed: (Int) -> Double) -> [(t: Double, p: XY, v: Double)] {
        var out: [(t: Double, p: XY, v: Double)] = []
        var t = t0, pos = waypoints[0], k = 1
        while k < waypoints.count {
            let v = speed(k)
            var left = v
            let before = pos
            while left > 0 && k < waypoints.count {
                let g = waypoints[k], d = hypot(g.x - pos.x, g.y - pos.y)
                if d <= left { pos = g; left -= d; k += 1 } else {
                    pos = XY(pos.x + (g.x - pos.x) / d * left, pos.y + (g.y - pos.y) / d * left); left = 0
                }
            }
            t += 1
            out.append((t, pos, hypot(pos.x - before.x, pos.y - before.y)))   // true speed this second
        }
        return out
    }

    /// A stadium-shaped loop of `length` metres (straights + semicircles), as dense waypoints.
    static func loop(length: Double, angle: Double = 0.4) -> [XY] {
        let r = length / (2 * .pi + 2 * 2.3), straight = 2.3 * r
        var pts: [XY] = []
        for k in 0..<200 {
            let s = Double(k) / 200 * length
            var p: XY
            if s < straight { p = XY(-straight / 2 + s, -r) }
            else if s < straight + .pi * r { let a = -Double.pi / 2 + (s - straight) / r; p = XY(straight / 2 + r * cos(a), r * sin(a)) }
            else if s < 2 * straight + .pi * r { p = XY(straight / 2 - (s - straight - .pi * r), r) }
            else { let a = Double.pi / 2 + (s - 2 * straight - .pi * r) / r; p = XY(-straight / 2 + r * cos(a), r * sin(a)) }
            pts.append(XY(p.x * cos(angle) - p.y * sin(angle), p.x * sin(angle) + p.y * cos(angle)))
        }
        return pts
    }

    func testLapsOnLoopsOfAnySize() {
        let frame = LocalFrame(lat0: 50.3, lon0: -30.0)
        var report: [String] = []
        for (length, laps, pace) in [(400.0, 6, 3.8), (200.0, 8, 4.2), (1200.0, 3, 3.2), (400.0, 4, 2.2)] {
            for seed in UInt64(1)...4 {
                var rng = RNG(s: seed)
                let ring = Self.loop(length: length)
                // walk 60 m to the loop, then run the laps, each lap at its own pace (±6%)
                let approach = [XY(ring[0].x - 60, ring[0].y - 20), ring[0]]
                var truth = Self.walk(approach, from: 0) { _ in 1.3 }
                let lapSpeeds = (0..<laps).map { _ in pace * (1 + 0.06 * (rng.next() * 2 - 1)) }
                var path: [XY] = []
                for _ in 0..<laps { path += ring }
                path.append(ring[0])
                truth += Self.walk(path, from: truth.last!.t) { k in lapSpeeds[min(laps - 1, (k - 1) / ring.count)] }
                let fixes = Self.record(truth, frame: frame, seed: seed)
                let a = GameAnalysis.analyze(fixes: fixes, sport: .run)!
                let found = a.laps
                let expectTimes = lapSpeeds.map { length / $0 }
                report.append("LAPS \(Int(length)) m × \(laps), seed \(seed): found \(found.count), distances "
                    + found.map { "\(Int($0.distance))" }.joined(separator: "/")
                    + "; times " + found.map { "\(Int($0.time))s" }.joined(separator: "/")
                    + " (true " + expectTimes.map { "\(Int($0))s" }.joined(separator: "/") + ")")
                // the gate may sit anywhere on the loop: laps - 1 or laps full laps
                XCTAssertGreaterThanOrEqual(found.count, laps - 1, "\(length) m seed \(seed)")
                XCTAssertLessThanOrEqual(found.count, laps)
                for l in found { XCTAssertEqual(l.distance, length, accuracy: length * 0.12) }
                let meanTrue = expectTimes.reduce(0, +) / Double(laps)
                let meanFound = found.map(\.time).reduce(0, +) / Double(max(1, found.count))
                XCTAssertEqual(meanFound, meanTrue, accuracy: meanTrue * 0.08)
            }
        }
        report.forEach { print($0) }
    }

    func testRandomPlayMakesNoLaps() throws {
        let park = try FieldDetectEvals.loadParks()[0]
        let truth = park.pitches.first { $0.sports.contains("soccer") }!
        let frame = LocalFrame(lat0: truth.outline[0].lat, lon0: truth.outline[0].lon)
        let r = FieldDetect.rect(ofOutline: frame.projectAll(truth.outline))
        var falseLaps = 0
        for seed in UInt64(1)...10 {
            for scenario in FieldDetectEvals.Scenario.allCases {
                let fixes = FieldDetectEvals.game(on: r, sport: .soccer, scenario: scenario, seed: seed, frame: frame)
                let laps = GameAnalysis.analyze(fixes: fixes, sport: .soccer)!.laps
                if !laps.isEmpty {
                    falseLaps += 1
                    print("FALSE LAPS seed \(seed) \(scenario): " + laps.map { "\(Int($0.distance))m/\(Int($0.time))s" }.joined(separator: " "))
                }
            }
        }
        print("EVAL random soccer play: \(falseLaps)/50 games with false laps")
        XCTAssertEqual(falseLaps, 0)
    }

    /// Wandering play (short moves, walking and jogging) with `k` planned straight runs of 40–60 m.
    static func playWithRuns(field: PlayRect, runs k: Int, runLength: ClosedRange<Double>, runSpeed: ClosedRange<Double>,
                             endToEnd: Bool = false, seed: UInt64) -> (truth: [(t: Double, p: XY, v: Double)], runs: Int) {
        var rng = RNG(s: seed)
        let f = Field(center: field.center, angle: field.angle, length: field.length, width: field.width)
        var pos = XY(0, 0), t = 0.0
        var out: [(t: Double, p: XY, v: Double)] = []
        var planned = 0
        let runAt = Set((0..<k).map { $0 * 12 + 6 })      // every 12th move is a run
        for move in 0..<(k * 12 + 6) {
            var goal: XY, v: Double
            if runAt.contains(move) {
                let len = rng.range(runLength.lowerBound, runLength.upperBound)
                if endToEnd {
                    // jog to one baseline first (a real player does not jump there), then break to the other end
                    let side: Double = pos.x < 0 ? 1 : -1
                    let base = XY(-side * (field.length / 2 - 2), pos.y)
                    out += walk([pos, base], from: t) { _ in 2.0 }.map { ($0.t, f.fromField($0.p), $0.v) }
                    t = out.last?.t ?? t
                    for _ in 0..<3 { t += 1; out.append((t, f.fromField(base), 0)) }
                    pos = base
                    goal = XY(side * (field.length / 2 - 2), rng.range(-field.width / 3, field.width / 3))
                } else {
                    // run towards the open side of the field, so the edge does not cut the run short
                    let dir = pos.x > 0 ? Double.pi : 0.0
                    let a = dir + rng.range(-0.4, 0.4)
                    goal = XY(max(-field.length / 2, min(field.length / 2, pos.x + len * cos(a))),
                              max(-field.width / 2, min(field.width / 2, pos.y + len * sin(a))))
                }
                v = rng.range(runSpeed.lowerBound, runSpeed.upperBound)
                planned += 1
            } else {
                let a = rng.range(0, 2 * .pi), d = rng.range(3, 10)
                goal = XY(max(-field.length / 2, min(field.length / 2, pos.x + d * cos(a))),
                          max(-field.width / 2, min(field.width / 2, pos.y + d * sin(a))))
                v = rng.next() < 0.5 ? 1.2 : 2.4
            }
            let seg = walk([pos, goal], from: t) { _ in v }.map { ($0.t, f.fromField($0.p), $0.v) }
            out += seg
            t = out.last?.t ?? t
            pos = goal
            // stand still a moment
            for _ in 0..<Int(rng.range(2, 6)) { t += 1; out.append((t, f.fromField(pos), 0)) }
        }
        return (out, planned)
    }

    func testLongRunsInSoccer() {
        let frame = LocalFrame(lat0: 50.0, lon0: -30.0)
        let field = PlayRect(center: XY(0, 0), angle: 0.3, length: 100, width: 60)
        var found = 0, planned = 0, extra = 0
        for seed in UInt64(1)...6 {
            let g = Self.playWithRuns(field: field, runs: 10, runLength: 40...60, runSpeed: 5.5...7, seed: seed)
            let a = GameAnalysis.analyze(fixes: Self.record(g.truth, frame: frame, seed: seed), sport: .soccer)!
            let long = a.runs.filter(\.isLong)
            if seed == 1 { print("RUNS seed 1: " + a.runs.map { "\(Int($0.distance))m@\(String(format: "%.1f", $0.topSpeed))" }.joined(separator: " ")) }
            found += min(long.count, g.runs); planned += g.runs; extra += max(0, long.count - g.runs)
        }
        print("EVAL soccer long runs: found \(found)/\(planned), extra \(extra)")
        XCTAssertGreaterThanOrEqual(Double(found) / Double(planned), 0.9)
        XCTAssertLessThanOrEqual(Double(extra) / Double(planned), 0.1)
    }

    func testCourtLengthRunsInBasketball() throws {
        // a real court outline, so the direction comes from the map
        let park = try FieldDetectEvals.loadParks()[0]
        let court = park.pitches.first { $0.sports.contains("basketball") && $0.name == "1" }!
        let frame = LocalFrame(lat0: court.outline[0].lat, lon0: court.outline[0].lon)
        let r = FieldDetect.rect(ofOutline: frame.projectAll(court.outline))
        var found = 0, planned = 0, extra = 0
        for seed in UInt64(1)...6 {
            let g = Self.playWithRuns(field: r, runs: 8, runLength: 20...26, runSpeed: 4.5...6, endToEnd: true, seed: seed)
            let a = GameAnalysis.analyze(fixes: Self.record(g.truth, frame: frame, sigma: 3, seed: seed),
                                         sport: .basketball, pitches: park.pitches)!
            XCTAssertEqual(a.fieldMatch.source, .mapped(id: court.id, name: court.name))
            let cl = a.runs.filter(\.courtLength)
            if seed == 1 {
                print("COURT \(String(format: "%.1f × %.1f", a.field.length, a.field.width)) runs: " + a.runs.map {
                    "\(Int($0.distance))m along \(Int(($0.alongField ?? 0) * 100))% \($0.courtLength ? "CL" : "")" }.joined(separator: " | "))
            }
            found += min(cl.count, g.runs); planned += g.runs; extra += max(0, cl.count - g.runs)
        }
        print("EVAL basketball court-length runs: found \(found)/\(planned), extra \(extra)")
        XCTAssertGreaterThanOrEqual(Double(found) / Double(planned), 0.85)
        XCTAssertLessThanOrEqual(Double(extra) / Double(planned), 0.15)
    }

    func testZonesAddUpAndDirectionsFollowTheField() {
        let frame = LocalFrame(lat0: 50.0, lon0: -30.0)
        let field = PlayRect(center: XY(0, 0), angle: 0.3, length: 100, width: 60)
        let g = Self.playWithRuns(field: field, runs: 10, runLength: 40...60, runSpeed: 5.5...7, seed: 3)
        let a = GameAnalysis.analyze(fixes: Self.record(g.truth, frame: frame, seed: 3), sport: .soccer)!
        XCTAssertEqual(a.zones.total, a.duration, accuracy: a.duration * 0.05)
        XCTAssertGreaterThan(a.zones.sprint, 0)
        XCTAssertEqual(a.directions.reduce(0, +), 1, accuracy: 1e-6)
    }

    // MARK: periods, splits, field zones

    func testSplitsOnALoopMatchThePace() {
        // 5 km at 4 m/s on a 400 m loop: each km takes 250 s
        let frame = LocalFrame(lat0: 50.3, lon0: -30.0)
        var path: [XY] = []
        for _ in 0..<13 { path += Self.loop(length: 400) }
        let truth = Self.walk(path, from: 0) { _ in 4 }
        let a = GameAnalysis.analyze(fixes: Self.record(truth, frame: frame, seed: 4), sport: .run)!
        print("EVAL splits: " + a.splits.map { "\($0.km): \(Int($0.seconds)) s" }.joined(separator: ", "))
        XCTAssertGreaterThanOrEqual(a.splits.count, 4)
        for sp in a.splits { XCTAssertEqual(sp.seconds, 250, accuracy: 15) }
    }

    func testPeriodsShowAFadingGame() {
        let frame = LocalFrame(lat0: 50.0, lon0: -30.0)
        // first half fast, second half slow: the periods must show less distance later
        let field = PlayRect(center: XY(0, 0), angle: 0, length: 100, width: 60)
        var a1 = Self.playWithRuns(field: field, runs: 12, runLength: 30...50, runSpeed: 6...7, seed: 1).truth
        let a2 = Self.playWithRuns(field: field, runs: 2, runLength: 30...50, runSpeed: 5...6, seed: 2).truth
        let off = (a1.last?.t ?? 0) + 1
        a1 += a2.map { (t: $0.t + off, p: $0.p, v: $0.v * 0.7) }
        let a = GameAnalysis.analyze(fixes: Self.record(a1, frame: frame, seed: 1), sport: .soccer)!
        let p = a.periods()
        let half = p.count / 2
        let early = p.prefix(half).map { $0.runningSeconds }.reduce(0, +)
        let late = p.suffix(half).map { $0.runningSeconds }.reduce(0, +)
        print("EVAL periods: " + p.map { "\(Int($0.startMinute))′ \(Int($0.distance)) m \(Int($0.runningSeconds)) s run" }.joined(separator: " | "))
        XCTAssertGreaterThan(early, late)
        XCTAssertEqual(p.map { $0.distance }.reduce(0, +), a.distance, accuracy: 1)
    }

    /// With a mapped field, the grid finds the side a right-back plays on. (With GPS only the field is fitted
    /// around the play, so the side cannot be known; the app shows the grid only for mapped fields.)
    func testZoneGridFindsTheSideYouPlayed() throws {
        let park = try FieldDetectEvals.loadParks()[0]
        let pitch = park.pitches.first { $0.sports.contains("soccer") }!
        let frame = LocalFrame(lat0: pitch.outline[0].lat, lon0: pitch.outline[0].lon)
        let r = FieldDetect.rect(ofOutline: frame.projectAll(pitch.outline))
        let f = Field(center: r.center, angle: r.angle, length: r.length, width: r.width)
        let L = r.length / 2, W = r.width / 2
        var rng = RNG(s: 3)
        var truth: [(t: Double, p: XY, v: Double)] = []
        var pos = XY(0, -W * 0.7)
        for k in 0..<1800 {
            let goal = XY(max(-L + 2, min(L - 2, pos.x + rng.range(-3, 3))), max(-W + 1, min(-W * 0.4, pos.y + rng.range(-1.5, 1.5))))
            let v = hypot(goal.x - pos.x, goal.y - pos.y); pos = goal
            truth.append((Double(k), f.fromField(pos), v))
        }
        let a = GameAnalysis.analyze(fixes: Self.record(truth, frame: frame, seed: 3), sport: .soccer, pitches: park.pitches)!
        let g = a.zoneGrid
        print("EVAL zone grid (rows across): " + g.map { $0.map { "\(Int($0 * 100))" }.joined(separator: " ") }.joined(separator: " / "))
        guard case .mapped = a.fieldMatch.source else { return XCTFail("field found") }
        let rows = g.map { $0.reduce(0, +) }
        // the side holds most of the time (which row depends on the outline's direction)
        XCTAssertGreaterThan(max(rows[0], rows[2]), 0.6)
        XCTAssertLessThan(rows[1], 0.4)
    }

    /// A player who defends in the first half and pushes forward in the second: the timeline must show the move,
    /// and a player who stays put must show none.
    func testFieldPositionShowsPushingForward() throws {
        let park = try FieldDetectEvals.loadParks()[0]
        let pitch = park.pitches.first { $0.sports.contains("soccer") }!
        let frame = LocalFrame(lat0: pitch.outline[0].lat, lon0: pitch.outline[0].lon)
        let r = FieldDetect.rect(ofOutline: frame.projectAll(pitch.outline))
        let f = Field(center: r.center, angle: r.angle, length: r.length, width: r.width)
        let L = r.length / 2, W = r.width / 2
        func game(_ centre: (Int) -> Double, seed: UInt64) -> GameAnalysis {
            var rng = RNG(s: seed)
            var truth: [(t: Double, p: XY, v: Double)] = []
            var pos = XY(centre(0) * L, 0)
            for k in 0..<2400 {
                let c = centre(k) * L
                // wander around this half's centre: a pull back toward it plus random steps
                let gx = pos.x + (c - pos.x) * 0.05 + rng.range(-3, 3)
                let goal = XY(max(-L + 1, min(L - 1, gx)), max(-W + 1, min(W - 1, pos.y + rng.range(-2, 2))))
                let v = hypot(goal.x - pos.x, goal.y - pos.y); pos = goal
                truth.append((Double(k), f.fromField(pos), v))
            }
            return GameAnalysis.analyze(fixes: Self.record(truth, frame: frame, seed: seed), sport: .soccer, pitches: park.pitches)!
        }
        let pushing = game({ $0 < 1200 ? -0.45 : 0.45 }, seed: 11)
        let steady = game({ _ in 0 }, seed: 12)
        guard case .mapped = pushing.fieldMatch.source else { return XCTFail("field found") }
        let p = pushing.fieldPositions()
        print("EVAL field position (median per minute): " + p.map { String(format: "%.2f", $0.middle) }.joined(separator: " "))
        print("EVAL half shift: pushing \(pushing.halfShift ?? .nan), steady \(steady.halfShift ?? .nan)")
        XCTAssertGreaterThanOrEqual(p.count, 35, "almost every minute has a position")
        // the outline's direction decides which end is 0, so test the size of the move
        XCTAssertGreaterThan(abs(pushing.halfShift ?? 0), 0.3, "the push forward shows")
        XCTAssertLessThan(abs(steady.halfShift ?? 1), 0.12, "no move shows none")
        XCTAssertTrue(p.allSatisfy { $0.low <= $0.middle && $0.middle <= $0.high }, "the band holds the middle")
    }

}
