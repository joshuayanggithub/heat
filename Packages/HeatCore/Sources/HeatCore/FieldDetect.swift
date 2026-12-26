import Foundation

/// A mapped playing area near the game (from OpenStreetMap `leisure=pitch`, or saved by the player).
public struct Pitch: Equatable, Sendable {
    public var id: String
    /// OSM `sport` values, e.g. ["soccer", "american_football"]; empty = not tagged.
    public var sports: [String]
    public var name: String?
    /// Outline in lat/lon (closed or open ring).
    public var outline: [(lat: Double, lon: Double)]

    public init(id: String, sports: [String], name: String?, outline: [(lat: Double, lon: Double)]) {
        self.id = id; self.sports = sports; self.name = name; self.outline = outline
    }

    public static func == (a: Pitch, b: Pitch) -> Bool { a.id == b.id }

    /// Can this sport be played here? Untagged and multi-use areas count; pickleball is often on tennis courts.
    public func allows(_ sport: Sport) -> Bool {
        if sports.isEmpty || sports.contains("multi") { return true }
        switch sport {
        case .soccer: return !Set(sports).isDisjoint(with: ["soccer", "american_football", "lacrosse", "rugby",
                                                            "rugby_union", "field_hockey", "ultimate"])
        case .basketball: return sports.contains("basketball")
        case .pickleball: return !Set(sports).isDisjoint(with: ["pickleball", "tennis", "padel"])
        case .run: return !Set(sports).isDisjoint(with: ["athletics", "running"])
        }
    }
}

/// The rectangle a game covered, turned to the direction of play.
public struct PlayRect: Equatable, Sendable {
    public var center: XY
    /// Long-axis direction, radians from east.
    public var angle: Double
    public var length: Double
    public var width: Double
    public var area: Double { length * width }

    public var corners: [XY] {
        let f = Field(center: center, angle: angle, length: length, width: width)
        return [XY(-length / 2, -width / 2), XY(length / 2, -width / 2), XY(length / 2, width / 2),
                XY(-length / 2, width / 2)].map(f.fromField)
    }
}

public enum FieldSource: Equatable, Sendable {
    /// A mapped pitch matched the play.
    case mapped(id: String, name: String?)
    /// No mapped pitch fits: the rectangle from the GPS points alone.
    case gps
}

public struct FieldMatch: Equatable, Sendable {
    public var source: FieldSource
    /// Outline of the chosen area in the game's local frame (metres, x east, y north).
    public var outline: [XY]
    /// Share of moving time inside the outline (plus the sport's margin).
    public var inside: Double
    /// The GPS-only rectangle (always computed; drawn when nothing is mapped).
    public var playRect: PlayRect
    /// Runner-up share, to tell how sure the choice is.
    public var runnerUp: Double
    /// Every mapped field that held a real part of the session (20% of moving time or more), largest share
    /// first: one for a normal game, two or more when the player moved fields.
    public var used: [UsedField] = []
}

public struct UsedField: Equatable, Sendable {
    public var id: String
    public var name: String?
    public var outline: [XY]
    /// Share of moving time on this field and on no field listed before it.
    public var share: Double
}

public enum FieldDetect {
    /// Metres outside the lines still counted as "on this field": players stand behind the baseline, and GPS is off
    /// by a few metres.
    public static func margin(_ sport: Sport) -> Double {
        switch sport { case .soccer, .run: 4; case .basketball: 2.5; case .pickleball: 2.5 }
    }

    /// A field is accepted only if this share of moving time falls on it.
    public static let minInside = 0.55

    /// Weight of each sample for "where the game was": moving time only, so sitting on a bench or standing at the
    /// water bottle does not pull the field over. Falls back to plain time if the player hardly moved.
    static func weights(_ s: [Sample]) -> [Double] {
        guard s.count > 1 else { return s.map { _ in 1 } }
        var w = [Double](repeating: 0, count: s.count)
        for i in s.indices {
            let prev = i > 0 ? s[i].t - s[i - 1].t : 1, next = i + 1 < s.count ? s[i + 1].t - s[i].t : 1
            let dt = min(5, max(0, prev / 2)) + min(5, max(0, next / 2))
            w[i] = s[i].speed >= 0.7 ? dt : 0
        }
        if w.reduce(0, +) < 60 { return s.map { _ in 1 } }
        return w
    }

    /// "The largest rectangle I travelled": the smallest-area rectangle, over all directions, that holds the
    /// central 96% of moving time on each axis.
    public static func playRect(_ s: [Sample], trim: Double = 0.02) -> PlayRect {
        guard !s.isEmpty else { return PlayRect(center: XY(0, 0), angle: 0, length: 1, width: 1) }
        let w = weights(s)
        func rect(_ deg: Double) -> PlayRect {
            let a = deg * .pi / 180, c = cos(a), sn = sin(a)
            let u = s.map { $0.p.x * c + $0.p.y * sn }, v = s.map { -$0.p.x * sn + $0.p.y * c }
            let (u0, u1) = trimmedRange(u, w, trim), (v0, v1) = trimmedRange(v, w, trim)
            let len = max(1, u1 - u0), wid = max(1, v1 - v0)
            let cu = (u0 + u1) / 2, cv = (v0 + v1) / 2
            let center = XY(cu * c - cv * sn, cu * sn + cv * c)
            return len >= wid ? PlayRect(center: center, angle: a, length: len, width: wid)
                              : PlayRect(center: center, angle: a + .pi / 2, length: wid, width: len)
        }
        // coarse search every 6°, then every 1° around the best
        var bestDeg = 0.0, best = rect(0)
        for deg in stride(from: 6.0, to: 180.0, by: 6.0) { let r = rect(deg); if r.area < best.area { best = r; bestDeg = deg } }
        for deg in stride(from: bestDeg - 5, through: bestDeg + 5, by: 1.0) where deg != bestDeg {
            let r = rect(deg); if r.area < best.area { best = r }
        }
        return best
    }

    /// Weighted (q, 1−q) percentiles with one sort.
    static func trimmedRange(_ values: [Double], _ w: [Double], _ q: Double) -> (Double, Double) {
        let order = values.indices.sorted { values[$0] < values[$1] }
        let total = w.reduce(0, +)
        var acc = 0.0, lo = values[order.first!], hi = values[order.last!], gotLo = false
        for i in order {
            acc += w[i]
            if !gotLo && acc >= q * total { lo = values[i]; gotLo = true }
            if acc >= (1 - q) * total { hi = values[i]; break }
        }
        return (lo, hi)
    }

    /// The rectangle of an outline (smallest area over all directions).
    public static func rect(ofOutline poly: [XY]) -> PlayRect {
        var pts: [Sample] = []
        for i in poly.indices {
            let a = poly[i], b = poly[(i + 1) % poly.count]
            for k in 0..<20 {
                let t = Double(k) / 20
                pts.append(Sample(t: Double(pts.count), p: XY(a.x + (b.x - a.x) * t, a.y + (b.y - a.y) * t), speed: 2))
            }
        }
        return playRect(pts, trim: 0)
    }

    /// Picks the mapped pitch that holds most of the moving time (within the sport's margin). Among pitches that
    /// hold almost as much (within 5 points), the smallest wins, so a soccer field beats the park around it and a
    /// court beats the whole court block. Nothing fits → the GPS rectangle.
    public static func match(_ s: [Sample], sport: Sport, frame: LocalFrame, candidates: [Pitch]) -> FieldMatch {
        let rect = playRect(s)
        let w = weights(s), total = max(1e-9, w.reduce(0, +))
        let m = margin(sport)
        var scored: [(pitch: Pitch, poly: [XY], inside: Double, area: Double)] = []
        var member: [String: [Bool]] = [:]
        for p in candidates where p.allows(sport) && p.outline.count >= 3 {
            let poly = p.outline.map { frame.project(lat: $0.lat, lon: $0.lon) }
            // cheap reject: the pitch is far from the play
            guard let d = poly.map({ hypot($0.x - rect.center.x, $0.y - rect.center.y) }).min(),
                  d < 400 else { continue }
            var inside = 0.0
            var inMask = [Bool](repeating: false, count: s.count)
            for (i, smp) in s.enumerated() where w[i] > 0 {
                if Geometry.contains(poly, smp.p) || Geometry.distanceToEdge(poly, smp.p) <= m { inside += w[i]; inMask[i] = true }
            }
            member[p.id] = inMask
            scored.append((p, poly, inside / total, abs(Geometry.area(poly))))
        }
        let used = usedFields(scored.map { ($0.pitch, $0.poly, $0.area) }, member: member, w: w, total: total)
        scored.sort { $0.inside > $1.inside }
        let top = scored.first?.inside ?? 0
        let runnerUp = scored.count > 1 ? scored[1].inside : 0
        // Accept a clear winner, or, with poor GPS on a small court, a winner that holds at least 40% of the
        // time and twice as much as any other pitch.
        let clearLeader = top >= 0.4 && top >= 2 * runnerUp
        if top >= minInside || clearLeader {
            // Rank: share of time, plus a bonus for a pitch tagged with this very sport (an untagged park area
            // around a soccer field must not win because it also holds the bench). Then the smallest of the near-best.
            func rank(_ c: (pitch: Pitch, poly: [XY], inside: Double, area: Double)) -> Double {
                c.inside + (c.pitch.sports.contains(sport.rawValue) ? 0.12 : 0)
            }
            let bestRank = scored.map(rank).max()!
            let near = scored.filter { rank($0) >= bestRank - 0.05 }
            let pick = near.min { $0.area < $1.area }!
            let second = scored.first { $0.pitch.id != pick.pitch.id }?.inside ?? 0
            return FieldMatch(source: .mapped(id: pick.pitch.id, name: pick.pitch.name), outline: pick.poly,
                              inside: pick.inside, playRect: rect, runnerUp: second, used: used)
        }
        // GPS rectangle, with the margin added so the lines sit outside the players
        let grown = PlayRect(center: rect.center, angle: rect.angle, length: rect.length + 2, width: rect.width + 2)
        var inside = 0.0
        for (i, smp) in s.enumerated() where Geometry.contains(grown.corners, smp.p) { inside += w[i] }
        return FieldMatch(source: .gps, outline: grown.corners, inside: inside / total, playRect: rect,
                          runnerUp: runnerUp, used: used)
    }

    /// Greedy cover: take the field that adds the most not-yet-covered moving time, while it adds 20% or more.
    /// A pitch that contains another candidate (a park area around fields, a court block) is left out, so the
    /// answer names the real fields.
    static func usedFields(_ c: [(pitch: Pitch, poly: [XY], area: Double)], member: [String: [Bool]],
                           w: [Double], total: Double) -> [UsedField] {
        let containers = Set(c.filter { big in
            c.contains { small in
                small.pitch.id != big.pitch.id && small.area < big.area * 0.8
                    && Double(small.poly.filter { Geometry.contains(big.poly, $0) }.count) >= 0.8 * Double(small.poly.count)
            }
        }.map(\.pitch.id))
        var covered = [Bool](repeating: false, count: w.count)
        var out: [UsedField] = []
        while true {
            var best: (Int, Double)?
            for (k, f) in c.enumerated() where !containers.contains(f.pitch.id) && !out.contains(where: { $0.id == f.pitch.id }) {
                guard let mask = member[f.pitch.id] else { continue }
                var gain = 0.0
                for i in w.indices where mask[i] && !covered[i] { gain += w[i] }
                if best == nil || gain > best!.1 + 1e-9 || (abs(gain - best!.1) < 1e-9 && f.area < c[best!.0].area) { best = (k, gain) }
            }
            guard let (k, gain) = best, gain / total >= 0.2 else { break }
            let f = c[k]
            for i in w.indices where member[f.pitch.id]![i] { covered[i] = true }
            out.append(UsedField(id: f.pitch.id, name: f.pitch.name, outline: f.poly, share: gain / total))
        }
        return out
    }
}

public enum Geometry {
    /// Even-odd ray test.
    public static func contains(_ poly: [XY], _ p: XY) -> Bool {
        var inside = false
        var j = poly.count - 1
        for i in poly.indices {
            let a = poly[i], b = poly[j]
            if (a.y > p.y) != (b.y > p.y), p.x < (b.x - a.x) * (p.y - a.y) / (b.y - a.y) + a.x { inside.toggle() }
            j = i
        }
        return inside
    }

    public static func distanceToEdge(_ poly: [XY], _ p: XY) -> Double {
        var best = Double.infinity
        for i in poly.indices {
            let a = poly[i], b = poly[(i + 1) % poly.count]
            let dx = b.x - a.x, dy = b.y - a.y, len2 = dx * dx + dy * dy
            let t = len2 > 0 ? max(0, min(1, ((p.x - a.x) * dx + (p.y - a.y) * dy) / len2)) : 0
            best = min(best, hypot(p.x - (a.x + t * dx), p.y - (a.y + t * dy)))
        }
        return best
    }

    /// Signed shoelace area.
    public static func area(_ poly: [XY]) -> Double {
        var s = 0.0
        for i in poly.indices { let a = poly[i], b = poly[(i + 1) % poly.count]; s += a.x * b.y - b.x * a.y }
        return s / 2
    }
}
