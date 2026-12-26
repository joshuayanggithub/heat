import Foundation
import XCTest
@testable import HeatCore

/// Evals for finding the real field: made-up games on the shapes of real fields (OpenStreetMap, moved to made-up places, saved in
/// Fixtures/pitches.json). Every pitch that suits a sport is the true field in turn; the method must pick it out of
/// every pitch in that park. Nothing here, and nothing in FieldDetect, knows a park by name.
final class FieldDetectEvals: XCTestCase {
    struct Park { var name: String; var pitches: [Pitch] }

    static func loadParks() throws -> [Park] {
        let url = URL(fileURLWithPath: #filePath).deletingLastPathComponent()
            .appendingPathComponent("Fixtures/pitches.json")
        let root = try JSONSerialization.jsonObject(with: Data(contentsOf: url)) as! [String: Any]
        return (root["parks"] as! [[String: Any]]).map { p in
            Park(name: p["park"] as! String, pitches: (p["pitches"] as! [[String: Any]]).map { q in
                Pitch(id: "\(q["id"]!)",
                      sports: ((q["sport"] as? String) ?? "").split(separator: ";").map(String.init),
                      name: q["name"] as? String,
                      outline: (q["polygon"] as! [[Double]]).map { ($0[0], $0[1]) })
            })
        }
    }

    // MARK: made-up games

    struct RNG { var s: UInt64
        mutating func next() -> Double {
            s &+= 0x9E3779B97F4A7C15; var z = s
            z = (z ^ (z >> 30)) &* 0xBF58476D1CE4E5B9; z = (z ^ (z >> 27)) &* 0x94D049BB133111EB
            return Double((z ^ (z >> 31)) >> 11) / Double(1 << 53)
        }
        mutating func normal() -> Double { sqrt(-2 * log(max(1e-12, next()))) * cos(2 * .pi * next()) }
        mutating func range(_ a: Double, _ b: Double) -> Double { a + (b - a) * next() }
    }

    enum Scenario: String, CaseIterable {
        case full, oneHalf, smallSided, benchBreaks, noisyGPS
    }

    /// The pitch's own rectangle (smallest area over all directions), from its corners.
    static func rect(of poly: [XY]) -> PlayRect {
        // dense points along the outline so the percentile trim keeps the corners
        var pts: [Sample] = []
        for i in poly.indices {
            let a = poly[i], b = poly[(i + 1) % poly.count]
            for k in 0..<20 { let t = Double(k) / 20
                pts.append(Sample(t: Double(pts.count), p: XY(a.x + (b.x - a.x) * t, a.y + (b.y - a.y) * t), speed: 2)) }
        }
        return FieldDetect.playRect(pts, trim: 0)
    }

    /// A game on `r`: move between random targets inside the played part (walk, jog, sprint, stop), 1 fix/s,
    /// GPS error that drifts slowly (σ metres) plus jitter. Bench breaks: sit 6 m outside the long side.
    static func game(on r: PlayRect, sport: Sport, scenario: Scenario, seed: UInt64, frame: LocalFrame,
                     minutes: Double = 25) -> [Fix] {
        var rng = RNG(s: seed)
        let field = Field(center: r.center, angle: r.angle, length: r.length, width: r.width)
        let L = r.length / 2, W = r.width / 2
        var (u0, u1, v0, v1) = (-L, L, -W, W)
        switch scenario {
        case .oneHalf: if rng.next() < 0.5 { u1 = 0 } else { u0 = 0 }
        case .smallSided: u0 = -L * 0.55; u1 = L * 0.55; v0 = -W * 0.6; v1 = W * 0.6
        default: break
        }
        if sport == .pickleball { if rng.next() < 0.5 { u1 = 0.5 } else { u0 = -0.5 } } // one side of the net
        let sigma = scenario == .noisyGPS ? 7.0 : 4.0
        var fixes: [Fix] = []
        var pos = XY(rng.range(u0, u1), rng.range(v0, v1))
        var err = XY(sigma * rng.normal(), sigma * rng.normal())
        let rho = 0.97, step = sigma * sqrt(1 - rho * rho)
        var t = 0.0, benchUntil = -1.0, nextBench = rng.range(300, 600)
        let bench = XY(0, -W - 6)
        var target = pos, speed = 2.0, pause = 0.0
        while t < minutes * 60 {
            let onBench = scenario == .benchBreaks && t >= nextBench
            if onBench && benchUntil < 0 { benchUntil = t + rng.range(120, 240) }
            if onBench && t >= benchUntil { nextBench = t + rng.range(300, 600); benchUntil = -1 }
            let goal = (onBench && benchUntil > 0) ? bench : target
            let d = hypot(goal.x - pos.x, goal.y - pos.y)
            if pause > 0 { pause -= 1 } else if d < 0.5 {
                if !(onBench && benchUntil > 0) {
                    target = XY(rng.range(u0, u1), rng.range(v0, v1))
                    let k = rng.next()
                    speed = k < 0.1 ? rng.range(5.5, 7.5) : k < 0.6 ? rng.range(1.8, 3.2) : rng.range(0.8, 1.4)
                    if sport != .soccer { speed = min(speed, 6) }
                    pause = rng.next() < 0.3 ? rng.range(1, 8) : 0
                }
            } else {
                let s = min(d, (onBench ? 1.2 : speed))
                pos = XY(pos.x + (goal.x - pos.x) / d * s, pos.y + (goal.y - pos.y) / d * s)
            }
            err = XY(rho * err.x + step * rng.normal(), rho * err.y + step * rng.normal())
            let world = field.fromField(pos)
            let ll = frame.unproject(XY(world.x + err.x + rng.normal(), world.y + err.y + rng.normal()))
            if rng.next() > 0.03 { fixes.append(Fix(t: t, lat: ll.lat, lon: ll.lon, accuracy: 5)) }  // 3% dropouts
            t += 1
        }
        return fixes
    }

    // MARK: evals

    func truthPitches(_ park: Park, _ sport: Sport, _ frame: LocalFrame) -> [Pitch] {
        park.pitches.filter { p in
            let a = abs(Geometry.area(p.outline.map { frame.project(lat: $0.lat, lon: $0.lon) }))
            switch sport {
            case .soccer: return p.sports.contains("soccer") && a > 1500
            case .basketball: return p.sports.contains("basketball") && a > 150 && a < 1500
            case .pickleball: return (p.sports.contains("pickleball") || p.sports.contains("tennis")) && a < 800
            case .run: return false   // laps have their own evals
            }
        }
    }

    func testFindTheRealFieldAcrossParks() throws {
        let parks = try Self.loadParks()
        var lines: [String] = []
        var totals: [Sport: (ok: Int, n: Int)] = [:]
        var rectIoU: [Double] = []
        var unmapped = (wrong: 0, n: 0)
        for park in parks {
            let c = park.pitches[0].outline[0]
            let frame = LocalFrame(lat0: c.lat, lon0: c.lon)
            for sport in Sport.allCases {
                for truth in truthPitches(park, sport, frame) {
                    let poly = truth.outline.map { frame.project(lat: $0.lat, lon: $0.lon) }
                    let r = Self.rect(of: poly)
                    for scenario in Scenario.allCases where !(sport != .soccer && scenario == .smallSided) {
                        for seed in UInt64(1)...2 {
                            let fixes = Self.game(on: r, sport: sport, scenario: scenario,
                                                  seed: seed &* 7919 &+ UInt64(abs(truth.id.hashValue % 1000)),
                                                  frame: frame)
                            let g = LocalFrame(lat0: fixes[0].lat, lon0: fixes[0].lon)
                            let samples = Track.smooth(Track.clean(fixes, frame: g))
                            let m = FieldDetect.match(samples, sport: sport, frame: g, candidates: park.pitches)
                            let ok = m.source == .mapped(id: truth.id, name: truth.name)
                            totals[sport, default: (0, 0)].n += 1
                            if ok { totals[sport, default: (0, 0)].ok += 1 } else {
                                lines.append("MISS \(park.name) · \(sport) · \(truth.name ?? truth.id) · \(scenario) "
                                    + "seed \(seed) → \(m.source) inside \(Int(m.inside * 100))% "
                                    + "runner-up \(Int(m.runnerUp * 100))%")
                            }
                            // Same game, but this field is not on the map: it must not snap to a neighbour.
                            if scenario == .full || scenario == .benchBreaks {
                                let others = park.pitches.filter { $0.id != truth.id }
                                let u = FieldDetect.match(samples, sport: sport, frame: g, candidates: others)
                                unmapped.n += 1
                                if u.source != .gps {
                                    // snapping to an area that contains the true field is acceptable
                                    let picked = others.first { if case .mapped(let id, _) = u.source { return $0.id == id }; return false }!
                                    let pp = g.projectAll(picked.outline)
                                    let truthInPick = g.projectAll(truth.outline).allSatisfy {
                                        Geometry.contains(pp, $0) || Geometry.distanceToEdge(pp, $0) < 3 }
                                    if !truthInPick {
                                        unmapped.wrong += 1
                                        lines.append("WRONG SNAP \(park.name) · \(sport) · \(truth.name ?? truth.id) "
                                            + "missing → \(picked.name ?? picked.id) inside \(Int(u.inside * 100))%")
                                    }
                                }
                            }
                            if scenario == .full && sport == .soccer {
                                let tr = Self.rect(of: g.projectAll(truth.outline))
                                rectIoU.append(Self.iou(tr, m.playRect))
                            }
                        }
                    }
                }
            }
        }
        for l in lines.prefix(40) { print(l) }
        for (sport, t) in totals.sorted(by: { $0.key.rawValue < $1.key.rawValue }) {
            print("EVAL \(sport): \(t.ok)/\(t.n) correct field (\(Int(Double(t.ok) / Double(max(1, t.n)) * 100))%)")
        }
        print("EVAL field not on the map: \(unmapped.wrong)/\(unmapped.n) snapped to a wrong field")
        let meanIoU = rectIoU.reduce(0, +) / Double(max(1, rectIoU.count))
        print("EVAL soccer full games: GPS-only rectangle overlaps the true field by \(Int(meanIoU * 100))% (IoU)")
        XCTAssertGreaterThanOrEqual(Double(totals[.soccer]!.ok) / Double(totals[.soccer]!.n), 0.95)
        XCTAssertGreaterThanOrEqual(Double(totals[.basketball]!.ok) / Double(totals[.basketball]!.n), 0.95)
        XCTAssertGreaterThanOrEqual(Double(totals[.pickleball]!.ok) / Double(totals[.pickleball]!.n), 0.90)
        XCTAssertLessThanOrEqual(Double(unmapped.wrong) / Double(unmapped.n), 0.05)
    }

    /// Without any mapped pitch the GPS rectangle is used, and it sits on the true field.
    func testNoMapGivesGPSRectangle() throws {
        let park = try Self.loadParks().first { $0.pitches.contains { $0.sports.contains("soccer") } }!
        let truth = park.pitches.first { $0.sports.contains("soccer") }!
        let frame = LocalFrame(lat0: truth.outline[0].lat, lon0: truth.outline[0].lon)
        let r = Self.rect(of: frame.projectAll(truth.outline))
        let fixes = Self.game(on: r, sport: .soccer, scenario: .full, seed: 42, frame: frame)
        let g = LocalFrame(lat0: fixes[0].lat, lon0: fixes[0].lon)
        let m = FieldDetect.match(Track.smooth(Track.clean(fixes, frame: g)), sport: .soccer, frame: g, candidates: [])
        XCTAssertEqual(m.source, .gps)
        XCTAssertGreaterThan(Self.iou(Self.rect(of: g.projectAll(truth.outline)), m.playRect), 0.6)
    }

    /// Intersection over union of two rectangles, by sampling a grid.
    static func iou(_ a: PlayRect, _ b: PlayRect) -> Double {
        let ca = a.corners, cb = b.corners
        let xs = (ca + cb).map(\.x), ys = (ca + cb).map(\.y)
        var both = 0, either = 0
        let n = 120
        for i in 0..<n { for j in 0..<n {
            let p = XY(xs.min()! + (xs.max()! - xs.min()!) * (Double(i) + 0.5) / Double(n),
                       ys.min()! + (ys.max()! - ys.min()!) * (Double(j) + 0.5) / Double(n))
            let ia = Geometry.contains(ca, p), ib = Geometry.contains(cb, p)
            if ia && ib { both += 1 }; if ia || ib { either += 1 }
        } }
        return Double(both) / Double(max(1, either))
    }
}

extension LocalFrame {
    func projectAll(_ ll: [(lat: Double, lon: Double)]) -> [XY] { ll.map { project(lat: $0.lat, lon: $0.lon) } }
}
