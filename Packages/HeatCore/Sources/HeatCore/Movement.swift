import Foundation

/// A sustained run (not just a burst): at or above the sport's run speed for a while.
public struct Run: Equatable, Sendable {
    public var start: Double
    public var end: Double
    public var distance: Double
    public var topSpeed: Double
    public var meanSpeed: Double
    /// Local metres (x east, y north).
    public var from: XY
    public var to: XY
    /// Straight-line distance ÷ path distance (1 = dead straight).
    public var straightness: Double
    /// Along the field's long axis: the share of the run's displacement that is along the length (0…1);
    /// nil when no field direction is known.
    public var alongField: Double?
    /// Covers most of the court length (basketball: a fast break or getting back on defence).
    public var courtLength: Bool
    public var isLong: Bool
    public var duration: Double { end - start }
}

/// One lap of a loop (a track, or any route run round and round).
public struct Lap: Equatable, Sendable {
    public var number: Int
    public var start: Double
    public var end: Double
    public var distance: Double
    public var time: Double { end - start }
    /// Seconds per kilometre.
    public var pace: Double { distance > 0 ? time / distance * 1000 : 0 }
}

/// Seconds in each speed zone.
public struct SpeedZones: Equatable, Sendable {
    public var walk: Double, jog: Double, run: Double, sprint: Double
    public var limits: (Double, Double, Double)
    public var total: Double { walk + jog + run + sprint }
    public static func == (a: SpeedZones, b: SpeedZones) -> Bool {
        a.walk == b.walk && a.jog == b.jog && a.run == b.run && a.sprint == b.sprint
    }
}

public enum Movement {
    /// Seconds each sample stands for (half the gap on each side, capped so a GPS gap does not count as time).
    public static func dwell(_ s: [Sample], _ i: Int) -> Double {
        let prev = i > 0 ? s[i].t - s[i - 1].t : 1, next = i + 1 < s.count ? s[i + 1].t - s[i].t : 1
        return min(5, max(0, prev / 2)) + min(5, max(0, next / 2))
    }

    public static func zones(_ s: [Sample], sport: Sport) -> SpeedZones {
        let (a, b, c) = sport.zoneLimits
        var z = SpeedZones(walk: 0, jog: 0, run: 0, sprint: 0, limits: (a, b, c))
        for i in s.indices {
            let d = dwell(s, i), v = max(0, s[i].speed)
            if v < a { z.walk += d } else if v < b { z.jog += d } else if v < c { z.run += d } else { z.sprint += d }
        }
        return z
    }

    /// Runs: stretches at or above `sport.runSpeed` lasting 3 s or more; dips under 1.5 s do not split a run.
    /// `fieldAngle`/`fieldLength` (when a field is known) give direction and "court length".
    public static func runs(_ s: [Sample], sport: Sport, fieldAngle: Double? = nil,
                            fieldLength: Double? = nil) -> [Run] {
        guard let v0 = sport.runSpeed, s.count > 2 else { return [] }
        var out: [Run] = []
        var i = 0
        while i < s.count {
            guard s[i].speed >= v0 else { i += 1; continue }
            var j = i, k = i + 1
            while k < s.count {
                if s[k].speed >= v0 { j = k; k += 1; continue }
                if s[k].t - s[j].t < 1.5 { k += 1; continue }    // short dip: keep looking
                break
            }
            // the run starts at the sample before the first fast one: the movement into sample i is already fast
            let i0 = (i > 0 && s[i].t - s[i - 1].t <= 2) ? i - 1 : i
            if s[j].t - s[i0].t >= 3 {
                let i = i0
                var d = 0.0
                for q in (i + 1)...j where s[q].t - s[q - 1].t <= 5 {
                    d += hypot(s[q].p.x - s[q - 1].p.x, s[q].p.y - s[q - 1].p.y)
                }
                let dx = s[j].p.x - s[i].p.x, dy = s[j].p.y - s[i].p.y, disp = hypot(dx, dy)
                var along: Double?
                var courtLength = false
                if let a = fieldAngle, disp > 0 {
                    let u = abs(dx * cos(a) + dy * sin(a))
                    along = u / disp
                    if let len = fieldLength { courtLength = u >= 0.55 * len }   // paint to paint is ~55–70% of a court
                }
                out.append(Run(start: s[i].t, end: s[j].t, distance: d, topSpeed: s[i...j].map(\.speed).max() ?? 0,
                               meanSpeed: d / max(1, s[j].t - s[i].t), from: s[i].p, to: s[j].p,
                               straightness: d > 0 ? disp / d : 0, alongField: along, courtLength: courtLength,
                               isLong: d >= sport.longRunDistance))
            }
            i = j + 1
        }
        return out
    }

    /// Laps of a loop. The gate is the point passed most often (each pass at least `minLap` metres after the last);
    /// a lap counts only if it follows the shape of the lap before (mean gap under `samePath` metres), its length is
    /// within 25% of the typical lap, and it is part of `minChain` such laps in a row. Random play does not make laps.
    public static func laps(_ s: [Sample], radius: Double = 15, minLap: Double = 120, samePath: Double = 12,
                            minChain: Int = 3) -> [Lap] {
        guard s.count > 30 else { return [] }
        var cd = [Double](repeating: 0, count: s.count)
        for i in 1..<s.count {
            let step = hypot(s[i].p.x - s[i - 1].p.x, s[i].p.y - s[i - 1].p.y)
            cd[i] = cd[i - 1] + (s[i].t - s[i - 1].t <= 10 ? step : 0)
        }
        guard cd.last! >= 2 * minLap else { return [] }

        func gap(_ i: Int, _ g: XY) -> Double { hypot(s[i].p.x - g.x, s[i].p.y - g.y) }
        func passes(gate g: XY) -> [Int] {
            var out: [Int] = []
            var i = 0
            while i < s.count {
                guard hypot(s[i].p.x - g.x, s[i].p.y - g.y) < radius else { i += 1; continue }
                var best = i, bestD = Double.infinity, j = i
                while j < s.count && hypot(s[j].p.x - g.x, s[j].p.y - g.y) < radius {
                    let d = hypot(s[j].p.x - g.x, s[j].p.y - g.y)
                    if d < bestD { bestD = d; best = j }
                    j += 1
                }
                if out.isEmpty || cd[best] - cd[out.last!] >= minLap { out.append(best) }
                i = j + 1
            }
            return out
        }

        // the gate passed most often; among equals, the one passed closest (a point on the approach to the loop
        // is passed at a distance every lap and would put the first lap's start too early)
        let stepIdx = max(1, s.count / 300)
        var bestPasses: [Int] = [], bestGap = Double.infinity
        for g in stride(from: 0, to: s.count, by: stepIdx) {
            let p = passes(gate: s[g].p)
            let meanGap = p.map { gap($0, s[g].p) }.reduce(0, +) / Double(max(1, p.count))
            if p.count > bestPasses.count || (p.count == bestPasses.count && meanGap < bestGap) {
                bestPasses = p; bestGap = meanGap
            }
        }
        guard bestPasses.count >= 3 else { return [] }

        var raw: [(a: Int, b: Int)] = []
        for k in 1..<bestPasses.count { raw.append((bestPasses[k - 1], bestPasses[k])) }
        let dists = raw.map { cd[$0.b] - cd[$0.a] }.sorted()
        let typical = dists[dists.count / 2]

        /// The lap resampled to 40 points evenly along its distance (both laps start at the gate).
        func shape(_ r: (a: Int, b: Int)) -> [XY] {
            let total = cd[r.b] - cd[r.a]
            var out: [XY] = [], i = r.a
            for k in 0..<40 {
                let target = cd[r.a] + total * Double(k) / 39
                while i < r.b && cd[i + 1] < target { i += 1 }
                out.append(s[i].p)
            }
            return out
        }
        /// Mean distance between the two laps, point by point in order: a real loop follows the same shape;
        /// two stretches of random play do not.
        func shapeGap(_ a: (a: Int, b: Int), _ b: (a: Int, b: Int)) -> Double {
            // each point may match the other lap within ±4 of 40 places: GPS error stretches laps a little
            let x = shape(a), y = shape(b)
            var sum = 0.0
            for k in x.indices {
                sum += (max(0, k - 4)...min(y.count - 1, k + 4)).map { hypot(x[k].x - y[$0].x, x[k].y - y[$0].y) }.min()!
            }
            return sum / Double(x.count)
        }
        /// A loop goes away from the gate and comes back: its farthest point is well out.
        func reach(_ r: (a: Int, b: Int)) -> Double {
            let g = s[r.a].p
            return stride(from: r.a, through: r.b, by: 1).map { gap($0, g) }.max() ?? 0
        }

        /// Does the lap contain a stop: 5 s or more with under 2.5 m of movement (by position, so it works without
        /// Doppler speed and through GPS jitter)? Laps are steady movement; play stops all the time.
        func hasStop(_ r: (a: Int, b: Int)) -> Bool {
            var j = r.a
            for i in r.a...r.b {
                while j <= r.b && s[j].t - s[i].t < 5 { j += 1 }
                guard j <= r.b else { break }
                if s[j].t - s[i].t <= 7 && gap(j, s[i].p) < 2.5 { return true }
            }
            return false
        }

        var good = [Bool](repeating: false, count: raw.count)
        for (k, r) in raw.enumerated() {
            let d = cd[r.b] - cd[r.a]
            guard d >= 0.75 * typical, d <= 1.25 * typical else { continue }
            // same path as a neighbouring lap (the one before, or the one after for the first lap)
            let other = k > 0 ? raw[k - 1] : (raw.count > 1 ? raw[1] : r)
            guard shapeGap(r, other) <= samePath, reach(r) >= d / 8, !hasStop(r) else { continue }
            good[k] = true
        }
        // keep only chains of `minChain` or more good laps in a row: two stretches of random play can look alike
        // by chance, three in a row hardly ever do
        var laps: [Lap] = []
        var k = 0
        while k < raw.count {
            guard good[k] else { k += 1; continue }
            var e = k
            while e + 1 < raw.count && good[e + 1] { e += 1 }
            if e - k + 1 >= minChain {
                for q in k...e {
                    laps.append(Lap(number: laps.count + 1, start: s[raw[q].a].t, end: s[raw[q].b].t,
                                    distance: cd[raw[q].b] - cd[raw[q].a]))
                }
            }
            k = e + 1
        }
        return laps
    }

    /// Share of running time per direction, 12 bins of 30° (bin 0 = east, counter-clockwise), relative to the
    /// field's long axis when `fieldAngle` is given (bin 0 = along the field).
    public static func directions(_ s: [Sample], minSpeed: Double, fieldAngle: Double? = nil) -> [Double] {
        var bins = [Double](repeating: 0, count: 12)
        for i in 1..<max(1, s.count) where s[i].speed >= minSpeed && s[i].t - s[i - 1].t <= 2 {
            // bin k is centred on k × 30° from the field axis, so bin 0 is straight along it
            var a = atan2(s[i].p.y - s[i - 1].p.y, s[i].p.x - s[i - 1].p.x) - (fieldAngle ?? 0) + .pi / 12
            a = a.truncatingRemainder(dividingBy: 2 * .pi); if a < 0 { a += 2 * .pi }
            bins[min(11, Int(a / (2 * .pi) * 12))] += s[i].t - s[i - 1].t
        }
        let total = bins.reduce(0, +)
        return total > 0 ? bins.map { $0 / total } : bins
    }
}
