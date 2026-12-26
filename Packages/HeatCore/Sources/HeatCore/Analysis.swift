import Foundation

/// One GPS fix, as HealthKit's workout route gives it.
public struct Fix: Equatable, Sendable {
    public var t: Double          // seconds (any epoch)
    public var lat: Double
    public var lon: Double
    public var accuracy: Double   // horizontal, metres; negative = unknown
    /// Doppler speed from the GPS chip, m/s; negative = unknown. More exact than a speed from positions.
    public var speed: Double
    public init(t: Double, lat: Double, lon: Double, accuracy: Double = 5, speed: Double = -1) {
        self.t = t; self.lat = lat; self.lon = lon; self.accuracy = accuracy; self.speed = speed
    }
}

/// A point in metres in a flat frame around an origin: x east, y north.
public struct XY: Equatable, Sendable {
    public var x: Double
    public var y: Double
    public init(_ x: Double, _ y: Double) { self.x = x; self.y = y }
}

/// Equirectangular projection. Within a few hundred metres the error is far below GPS error.
public struct LocalFrame: Sendable {
    public let lat0: Double
    public let lon0: Double
    private let mPerDegLat = 111_320.0
    private let mPerDegLon: Double

    public init(lat0: Double, lon0: Double) {
        self.lat0 = lat0; self.lon0 = lon0
        mPerDegLon = 111_320.0 * cos(lat0 * .pi / 180)
    }

    public func project(lat: Double, lon: Double) -> XY {
        XY((lon - lon0) * mPerDegLon, (lat - lat0) * mPerDegLat)
    }

    public func unproject(_ p: XY) -> (lat: Double, lon: Double) {
        (lat0 + p.y / mPerDegLat, lon0 + p.x / mPerDegLon)
    }
}

/// A sample after cleaning and smoothing, in the local frame.
public struct Sample: Equatable, Sendable {
    public var t: Double
    public var p: XY
    public var speed: Double      // m/s, from the smoothed track
    /// The speed is the chip's Doppler measurement (not derived from positions).
    public var doppler: Bool
    public init(t: Double, p: XY, speed: Double, doppler: Bool = false) {
        self.t = t; self.p = p; self.speed = speed; self.doppler = doppler
    }
}

public enum Track {
    /// Fixes worse than this are dropped (metres). Sports need the watch's best fixes.
    public static let maxAccuracy = 20.0
    /// Faster than this between two fixes is a GPS jump (m/s). Usain Bolt peaks near 12.4.
    public static let maxSpeed = 11.0

    /// Accuracy gate, then drop fixes that need an impossible speed from the last kept fix.
    public static func clean(_ fixes: [Fix], frame: LocalFrame) -> [(t: Double, p: XY, v: Double)] {
        var out: [(t: Double, p: XY, v: Double)] = []
        for f in fixes.sorted(by: { $0.t < $1.t }) {
            if f.accuracy > maxAccuracy { continue }
            let p = frame.project(lat: f.lat, lon: f.lon)
            if let last = out.last {
                let dt = f.t - last.t
                if dt <= 0 { continue }
                if hypot(p.x - last.p.x, p.y - last.p.y) / dt > maxSpeed { continue }
            }
            out.append((f.t, p, f.speed))
        }
        return out
    }

    /// Distance from the Doppler speed of fixes whose position was too poor to keep (GPS warm-up, tree cover):
    /// speed stays good when position is not. Only pairs where at least one fix was dropped for accuracy.
    public static func poorFixDistance(_ fixes: [Fix]) -> Double {
        let f = fixes.sorted { $0.t < $1.t }
        var total = 0.0
        for i in f.indices.dropFirst() {
            let a = f[i - 1], b = f[i], dt = b.t - a.t
            guard dt > 0, dt <= 10, a.speed >= 0, b.speed >= 0,
                  a.accuracy > maxAccuracy || b.accuracy > maxAccuracy,
                  a.accuracy <= 65, b.accuracy <= 65 else { continue }
            let v = (a.speed + b.speed) / 2
            if v >= restSpeed, v <= maxSpeed { total += v * dt }
        }
        return total
    }

    /// Below this a speed is standing still: a watch at rest still reports a few tenths of a m/s.
    public static let restSpeed = 0.4

    /// Distance covered, as speed × time, never across a gap of more than 10 s. Speed: the chip's Doppler speed
    /// (no position jitter) when given; else the straight distance over about 5 s, which GPS wander while standing
    /// does not fake. Speeds under `restSpeed` (Doppler), or under 0.6 m/s over ±5 s (positions), count as standing.
    public static func distance(_ s: [Sample]) -> Double { steps(s).reduce(0, +) }

    /// Distance of each step (step i = from sample i-1 to i; step 0 is 0), by the rule of `distance`.
    public static func steps(_ s: [Sample]) -> [Double] {
        var out = [Double](repeating: 0, count: s.count)
        guard s.count > 1 else { return out }
        for i in 1..<s.count {
            let dt = s[i].t - s[i - 1].t
            guard dt <= 10 else { continue }
            if s[i].doppler && s[i - 1].doppler {
                let v = (s[i].speed + s[i - 1].speed) / 2
                if v >= restSpeed { out[i] = v * dt }
            } else {
                // moving at all? judged over ±5 s, where wander while standing stays near 0.3 m/s
                if chordSpeed(s, i, half: 5) >= 0.6 { out[i] = chordSpeed(s, i) * dt }
            }
        }
        return out
    }

    /// Straight-line speed over the samples within ±`half` s of `i` (no jumps over gaps).
    static func chordSpeed(_ s: [Sample], _ i: Int, half: Double = 2.5) -> Double {
        var a = i, b = i
        while a > 0 && s[i].t - s[a - 1].t <= half && s[a].t - s[a - 1].t <= 3 { a -= 1 }
        while b < s.count - 1 && s[b + 1].t - s[i].t <= half && s[b + 1].t - s[b].t <= 3 { b += 1 }
        let dt = s[b].t - s[a].t
        return dt > 0 ? hypot(s[b].p.x - s[a].p.x, s[b].p.y - s[a].p.y) / dt : 0
    }

    /// Centred moving average over `window` fixes (odd). Speed: the GPS chip's Doppler speed when it gave one,
    /// else from the smoothed neighbours about 2 s apart.
    public static func smooth(_ pts: [(t: Double, p: XY, v: Double)], window: Int = 3) -> [Sample] {
        guard !pts.isEmpty else { return [] }
        let h = max(0, window / 2)
        var sm: [XY] = []
        sm.reserveCapacity(pts.count)
        for i in pts.indices {
            let lo = max(0, i - h), hi = min(pts.count - 1, i + h)
            var sx = 0.0, sy = 0.0
            for j in lo...hi { sx += pts[j].p.x; sy += pts[j].p.y }
            let n = Double(hi - lo + 1)
            sm.append(XY(sx / n, sy / n))
        }
        var out: [Sample] = []
        for i in pts.indices {
            var a = i, b = i
            while a > 0 && pts[i].t - pts[a].t < 1 { a -= 1 }
            while b < pts.count - 1 && pts[b].t - pts[i].t < 1 { b += 1 }
            let dt = pts[b].t - pts[a].t
            let v = pts[i].v >= 0 ? pts[i].v : (dt > 0 ? hypot(sm[b].x - sm[a].x, sm[b].y - sm[a].y) / dt : 0)
            out.append(Sample(t: pts[i].t, p: sm[i], speed: v, doppler: pts[i].v >= 0))
        }
        return out
    }
}

/// The playing area: a rectangle in the local frame, centred and turned to fit the data.
public struct Field: Equatable, Sendable {
    public var center: XY
    /// Direction of the long axis, radians from east, counter-clockwise.
    public var angle: Double
    public var length: Double
    public var width: Double

    public init(center: XY, angle: Double, length: Double, width: Double) {
        self.center = center; self.angle = angle; self.length = length; self.width = width
    }

    /// Field coordinates: u along the length (−length/2 … +length/2), v across.
    public func toField(_ p: XY) -> XY {
        let dx = p.x - center.x, dy = p.y - center.y
        let c = cos(angle), s = sin(angle)
        return XY(dx * c + dy * s, -dx * s + dy * c)
    }

    public func fromField(_ q: XY) -> XY {
        let c = cos(angle), s = sin(angle)
        return XY(center.x + q.x * c - q.y * s, center.y + q.x * s + q.y * c)
    }

    /// Centre = median position; direction = main axis of the positions (PCA); size from the sport, or for
    /// soccer from the spread of the data (2nd to 98th percentile), never smaller than a small-sided field.
    public static func fit(_ samples: [Sample], sport: Sport) -> Field {
        guard !samples.isEmpty else { return Field(center: XY(0, 0), angle: 0, length: 1, width: 1) }
        let xs = samples.map(\.p.x).sorted(), ys = samples.map(\.p.y).sorted()
        let center = XY(xs[xs.count / 2], ys[ys.count / 2])
        var sxx = 0.0, syy = 0.0, sxy = 0.0
        for s in samples {
            let dx = s.p.x - center.x, dy = s.p.y - center.y
            sxx += dx * dx; syy += dy * dy; sxy += dx * dy
        }
        let angle = 0.5 * atan2(2 * sxy, sxx - syy)
        var field = Field(center: center, angle: angle, length: 1, width: 1)
        let us = samples.map { field.toField($0.p).x }.sorted()
        let vs = samples.map { field.toField($0.p).y }.sorted()
        func pct(_ a: [Double], _ q: Double) -> Double { a[Int(Double(a.count - 1) * q)] }
        // centre on the middle of the play (2nd to 98th percentile), not on the median: a player who stays at
        // one end must not pull the court onto themselves
        let uMid = (pct(us, 0.02) + pct(us, 0.98)) / 2, vMid = (pct(vs, 0.02) + pct(vs, 0.98)) / 2
        field.center = field.fromField(XY(uMid, vMid))
        if let t = sport.templateSize {
            field.length = t.length; field.width = t.width
        } else {
            field.length = max(Sport.soccerMinimum.length, pct(us, 0.98) - pct(us, 0.02) + 6)
            field.width = max(Sport.soccerMinimum.width, pct(vs, 0.98) - pct(vs, 0.02) + 6)
        }
        return field
    }
}

/// Time spent per cell of a grid over the field (plus a margin around it), blurred to show GPS uncertainty.
public struct Heatmap: Equatable, Sendable {
    public var cols: Int
    public var rows: Int
    public var cell: Double
    /// Field coordinates of the grid's lower-left corner.
    public var origin: XY
    /// Seconds per cell after the blur, row-major from the lower-left.
    public var values: [Double]
    public var maxValue: Double { values.max() ?? 0 }

    public func value(col: Int, row: Int) -> Double { values[row * cols + col] }

    /// `margin`: metres outside the lines (players stand behind the baseline). `sigmaCells`: blur radius.
    public static func build(_ samples: [Sample], field: Field, cell: Double, margin: Double = 3,
                             sigmaCells: Double = 1.5) -> Heatmap {
        let w = field.length + 2 * margin, h = field.width + 2 * margin
        let cols = max(1, Int((w / cell).rounded(.up))), rows = max(1, Int((h / cell).rounded(.up)))
        let origin = XY(-w / 2, -h / 2)
        var raw = [Double](repeating: 0, count: cols * rows)
        for (i, s) in samples.enumerated() {
            // dwell: half the gap to each neighbour, capped so a GPS gap does not paint one cell
            let prev = i > 0 ? s.t - samples[i - 1].t : 1
            let next = i + 1 < samples.count ? samples[i + 1].t - s.t : 1
            let dwell = min(5, max(0, prev / 2)) + min(5, max(0, next / 2))
            let q = field.toField(s.p)
            let c = Int(((q.x - origin.x) / cell).rounded(.down)), r = Int(((q.y - origin.y) / cell).rounded(.down))
            guard c >= 0, c < cols, r >= 0, r < rows else { continue }
            raw[r * cols + c] += dwell
        }
        let blurred = gaussianBlur(raw, cols: cols, rows: rows, sigma: sigmaCells)
        return Heatmap(cols: cols, rows: rows, cell: cell, origin: origin, values: blurred)
    }

    /// A heatmap for the map: north-up (x east, y north, no turning), over the area you actually covered plus
    /// `margin`. Nothing is assumed about a court. `area.toField(p)` is then just `p - area.center`.
    public static func onMap(_ samples: [Sample], cell: Double, margin: Double = 4,
                             sigmaCells: Double = 1.5) -> (area: Field, heatmap: Heatmap) {
        guard let first = samples.first else {
            let f = Field(center: XY(0, 0), angle: 0, length: 1, width: 1)
            return (f, build([], field: f, cell: cell, margin: margin, sigmaCells: sigmaCells))
        }
        var x0 = first.p.x, x1 = x0, y0 = first.p.y, y1 = y0
        for s in samples { x0 = min(x0, s.p.x); x1 = max(x1, s.p.x); y0 = min(y0, s.p.y); y1 = max(y1, s.p.y) }
        let area = Field(center: XY((x0 + x1) / 2, (y0 + y1) / 2), angle: 0,
                         length: max(cell, x1 - x0), width: max(cell, y1 - y0))
        return (area, build(samples, field: area, cell: cell, margin: margin, sigmaCells: sigmaCells))
    }

    static func gaussianBlur(_ a: [Double], cols: Int, rows: Int, sigma: Double) -> [Double] {
        guard sigma > 0 else { return a }
        let r = Int((3 * sigma).rounded(.up))
        var k = (-r...r).map { exp(-Double($0 * $0) / (2 * sigma * sigma)) }
        let sum = k.reduce(0, +); k = k.map { $0 / sum }
        var tmp = [Double](repeating: 0, count: a.count), out = tmp
        for y in 0..<rows { for x in 0..<cols {
            var v = 0.0
            for d in -r...r { let xx = x + d; if xx >= 0 && xx < cols { v += a[y * cols + xx] * k[d + r] } }
            tmp[y * cols + x] = v
        } }
        for y in 0..<rows { for x in 0..<cols {
            var v = 0.0
            for d in -r...r { let yy = y + d; if yy >= 0 && yy < rows { v += tmp[yy * cols + x] * k[d + r] } }
            out[y * cols + x] = v
        } }
        return out
    }
}

public struct Sprint: Equatable, Sendable {
    public var start: Double
    public var end: Double
    public var topSpeed: Double
    public var distance: Double
    /// Field coordinates where it began and ended (for arrows).
    public var from: XY
    public var to: XY
}

public struct HeartSample: Equatable, Sendable {
    public var t: Double
    public var bpm: Double
    public init(t: Double, bpm: Double) { self.t = t; self.bpm = bpm }
}

public struct GameAnalysis: Sendable {
    public var sport: Sport
    public var frame: LocalFrame
    public var samples: [Sample]
    public var field: Field
    public var heatmap: Heatmap
    /// North-up heatmap over the covered area, for drawing on the satellite map.
    public var mapArea: Field
    public var mapHeatmap: Heatmap
    public var sprints: [Sprint]
    /// Which field the game was on (a mapped pitch, or the GPS rectangle).
    public var fieldMatch: FieldMatch
    public var runs: [Run]
    public var laps: [Lap]
    public var zones: SpeedZones
    /// Running time per direction (12 × 30°), relative to the field's long axis when one is known.
    public var directions: [Double]
    /// Mapped fields played on, largest share first (two or more when the player moved fields).
    public var fieldsUsed: [UsedField] { fieldMatch.used }
    /// Seconds spent away from the field (walking to the car, sitting far off): not in the heatmap.
    public var offFieldSeconds: Double
    public var distance: Double
    public var duration: Double
    public var topSpeed: Double
    /// Mean field position (the white dot).
    public var meanPosition: XY
    /// Share of time in the left, middle and right third along the length.
    public var thirds: [Double]
    /// Share of time in each half along the length (left, right).
    public var halves: [Double]
    public var heart: [HeartSample]
    public var meanHeart: Double?
    public var maxHeart: Double?
    public var droppedFixes: Int

    public static func analyze(fixes: [Fix], sport: Sport, heart: [HeartSample] = [], pitches: [Pitch] = [],
                               sprintMin: Double = 1.5) -> GameAnalysis? {
        guard let first = fixes.min(by: { $0.t < $1.t }) else { return nil }
        let frame = LocalFrame(lat0: first.lat, lon0: first.lon)
        let cleaned = Track.clean(fixes, frame: frame)
        guard cleaned.count >= 10 else { return nil }
        let all = Track.smooth(cleaned)
        let match = FieldDetect.match(all, sport: sport, frame: frame, candidates: pitches)
        // With a known field, the game runs from the first arrival near it to the last time there: a walk from the
        // car before, or a drive home with the watch still recording after, is not game time.
        let near = 15.0
        func isNear(_ p: XY) -> Bool { Geometry.contains(match.outline, p) || Geometry.distanceToEdge(match.outline, p) <= near }
        var samples = all
        var trimmed = 0.0
        var span = -Double.infinity...Double.infinity      // time range of fixes that count
        let known: Bool = { if case .mapped = match.source { return true }; return match.used.count >= 2 }()
        if known, let i0 = all.firstIndex(where: { isNear($0.p) }), let i1 = all.lastIndex(where: { isNear($0.p) }),
           i1 - i0 >= 10 {
            samples = Array(all[i0...i1])
            trimmed = (all[i0].t - all[0].t) + (all.last!.t - all[i1].t)
            // a cut end starts or ends the span; an uncut end keeps poor fixes beyond it (GPS warm-up)
            span = (i0 > 0 ? all[i0].t : -Double.infinity)...(i1 < all.count - 1 ? all[i1].t : Double.infinity)
        }
        let field: Field
        if case .mapped = match.source {
            let r = FieldDetect.rect(ofOutline: match.outline)
            field = Field(center: r.center, angle: r.angle, length: r.length, width: r.width)
        } else {
            field = Field.fit(samples, sport: sport)
        }
        let hasDirection: Bool = { if case .mapped = match.source { return true }; return sport != .soccer && sport != .run }()
        let heat = Heatmap.build(samples, field: field, cell: sport.cellSize, sigmaCells: sport.blurCells)

        let distance = Track.distance(samples) + Track.poorFixDistance(fixes.filter { span.contains($0.t) })
        let sprints = findSprints(samples, field: field, threshold: sport.sprintSpeed, minSeconds: sprintMin)
        var su = 0.0, sv = 0.0
        var thirds = [0.0, 0.0, 0.0], halves = [0.0, 0.0]
        for s in samples {
            let q = field.toField(s.p)
            su += q.x; sv += q.y
            let rel = (q.x + field.length / 2) / field.length
            thirds[min(2, max(0, Int(rel * 3)))] += 1
            halves[q.x < 0 ? 0 : 1] += 1
        }
        let n = Double(samples.count)
        let inGame = heart.filter { $0.t >= samples.first!.t && $0.t <= samples.last!.t }
        // The map heatmap covers the field (plus 15 m) when one is known, so a walk to the car does not stretch it;
        // time farther out (and time cut off before and after the game) is reported as off the field.
        let onField = samples.filter { isNear($0.p) }
        var offField = trimmed
        for i in samples.indices where !isNear(samples[i].p) { offField += Movement.dwell(samples, i) }
        let onMap = Heatmap.onMap(onField.count >= 10 ? onField : samples, cell: sport.cellSize, sigmaCells: sport.blurCells)
        return GameAnalysis(
            sport: sport, frame: frame, samples: samples, field: field, heatmap: heat,
            mapArea: onMap.area, mapHeatmap: onMap.heatmap, sprints: sprints, fieldMatch: match,
            runs: Movement.runs(samples, sport: sport, fieldAngle: hasDirection ? field.angle : nil,
                                fieldLength: hasDirection ? field.length : nil),
            laps: Movement.laps(samples), zones: Movement.zones(samples, sport: sport),
            directions: Movement.directions(samples, minSpeed: sport.runSpeed ?? sport.zoneLimits.1,
                                            fieldAngle: hasDirection ? field.angle : nil),
            offFieldSeconds: offField, distance: distance, duration: samples.last!.t - samples.first!.t,
            topSpeed: samples.map(\.speed).max() ?? 0, meanPosition: XY(su / n, sv / n),
            thirds: thirds.map { $0 / n }, halves: halves.map { $0 / n }, heart: inGame,
            meanHeart: inGame.isEmpty ? nil : inGame.map(\.bpm).reduce(0, +) / Double(inGame.count),
            maxHeart: inGame.map(\.bpm).max(), droppedFixes: fixes.count - cleaned.count)
    }

    /// Runs at or above `threshold` for `minSeconds` or longer; dips under 1 s do not split a sprint.
    public static func findSprints(_ s: [Sample], field: Field, threshold: Double, minSeconds: Double) -> [Sprint] {
        var out: [Sprint] = []
        var i = 0
        while i < s.count {
            guard s[i].speed >= threshold else { i += 1; continue }
            var j = i
            var k = i + 1
            while k < s.count {
                if s[k].speed >= threshold { j = k; k += 1; continue }
                var m = k
                while m < s.count && s[m].speed < threshold && s[m].t - s[j].t < 1 { m += 1 }
                if m < s.count && s[m].speed >= threshold && s[m].t - s[j].t < 1 { j = m; k = m + 1 } else { break }
            }
            if s[j].t - s[i].t >= minSeconds {
                var d = 0.0
                for q in stride(from: i + 1, through: j, by: 1) { d += hypot(s[q].p.x - s[q - 1].p.x, s[q].p.y - s[q - 1].p.y) }
                out.append(Sprint(start: s[i].t, end: s[j].t, topSpeed: s[i...j].map(\.speed).max() ?? 0,
                                  distance: d, from: field.toField(s[i].p), to: field.toField(s[j].p)))
            }
            i = j + 1
        }
        return out
    }
}


private func last(_ s: [Sample]) -> Sample { s[s.count - 1] }

// MARK: - More views of a game

public struct Period: Equatable, Sendable {
    /// Minutes from the start of the game.
    public var startMinute: Double
    public var distance: Double
    public var topSpeed: Double
    /// Seconds at running speed or faster.
    public var runningSeconds: Double
    /// Length of this block (the last one can be longer: a short tail is joined to it).
    public var minutes: Double = 5
    public var metresPerMinute: Double { minutes > 0 ? distance / minutes : 0 }
}

public struct Split: Equatable, Sendable {
    public var km: Int
    public var seconds: Double
}

extension GameAnalysis {
    /// Effort per block of `minutes`: distance, top speed, time running. Shows how a game faded (or did not).
    public func periods(minutes: Double = 5) -> [Period] {
        guard let t0 = samples.first?.t else { return [] }
        let step = Track.steps(samples), block = minutes * 60
        let runAt = sport.runSpeed ?? sport.zoneLimits.1
        var out: [Int: Period] = [:]
        for (i, s) in samples.enumerated() {
            let k = Int((s.t - t0) / block)
            var p = out[k] ?? Period(startMinute: Double(k) * minutes, distance: 0, topSpeed: 0, runningSeconds: 0)
            p.distance += step[i]
            p.topSpeed = max(p.topSpeed, s.speed)
            if i > 0, s.speed >= runAt, s.t - samples[i - 1].t <= 3 { p.runningSeconds += s.t - samples[i - 1].t }
            out[k] = p
        }
        // a last block shorter than a third of the length is joined to the one before
        var list = out.keys.sorted().map { out[$0]! }
        if list.count > 1, let last = samples.last, (last.t - t0) - list.last!.startMinute * 60 < block / 3 {
            let tail = list.removeLast()
            list[list.count - 1].distance += tail.distance
            list[list.count - 1].topSpeed = max(list[list.count - 1].topSpeed, tail.topSpeed)
            list[list.count - 1].runningSeconds += tail.runningSeconds
        }
        // true length of each block, from its samples
        for k in list.indices {
            let from = t0 + list[k].startMinute * 60
            let to = k + 1 < list.count ? t0 + list[k + 1].startMinute * 60 : last(samples).t
            list[k].minutes = max(0.5, (to - from) / 60)
        }
        return list
    }

    /// Time for each full kilometre.
    public var splits: [Split] {
        let step = Track.steps(samples)
        var out: [Split] = [], d = 0.0, tKm = samples.first?.t ?? 0
        for i in samples.indices.dropFirst() {
            let before = d
            d += step[i]
            if floor(d / 1000) > floor(before / 1000) {
                // time where the kilometre was passed, inside this step
                let k = floor(d / 1000) * 1000, f = step[i] > 0 ? (k - before) / step[i] : 1
                let t = samples[i - 1].t + f * (samples[i].t - samples[i - 1].t)
                out.append(Split(km: Int(k / 1000), seconds: t - tKm))
                tKm = t
            }
        }
        return out
    }

    /// Share of time in each third of the field: `[across][along]`, across 0 = right side when facing along +x.
    /// Only time on the field (within 5 m of the lines) counts. Thirds along the field are "this end / middle /
    /// that end": the app cannot know which way your team attacked.
    public var zoneGrid: [[Double]] {
        var g = [[Double]](repeating: [Double](repeating: 0, count: 3), count: 3)
        var total = 0.0
        for i in samples.indices.dropFirst() {
            let dt = samples[i].t - samples[i - 1].t
            guard dt <= 3 else { continue }
            let q = field.toField(samples[i].p)
            guard abs(q.x) <= field.length / 2 + 5, abs(q.y) <= field.width / 2 + 5 else { continue }
            let col = min(2, max(0, Int((q.x / field.length + 0.5) * 3)))
            let row = min(2, max(0, Int((q.y / field.width + 0.5) * 3)))
            g[row][col] += dt; total += dt
        }
        return total > 0 ? g.map { $0.map { $0 / total } } : g
    }

    /// Where along the field you were, minute by minute: 0 = one end line, 1 = the other.
    /// `low`/`high` are the 25th and 75th percentiles (the band you played in that minute); `middle` is the median.
    /// Minutes with under 20 s on the field are left out. Which end is "0" follows the outline's direction.
    public func fieldPositions(minutes step: Double = 1) -> [FieldPosition] {
        guard let first = samples.first else { return [] }
        var bins: [Int: [Double]] = [:]
        for s in samples {
            let q = field.toField(s.p)
            guard abs(q.x) <= field.length / 2 + 5, abs(q.y) <= field.width / 2 + 5 else { continue }
            let along = min(1, max(0, q.x / field.length + 0.5))
            bins[Int((s.t - first.t) / (step * 60)), default: []].append(along)
        }
        return bins.keys.sorted().compactMap { k in
            let v = bins[k]!.sorted()
            guard v.count >= 20 else { return nil }
            func pct(_ p: Double) -> Double { v[min(v.count - 1, Int(Double(v.count - 1) * p))] }
            return FieldPosition(minute: Double(k) * step, low: pct(0.25), middle: pct(0.5), high: pct(0.75))
        }
    }

    /// How far the middle of your play moved between the halves, as a share of the field length
    /// (positive = toward the "1" end). nil with under 6 minutes of positions.
    public var halfShift: Double? {
        let p = fieldPositions()
        guard p.count >= 6 else { return nil }
        func median(_ x: ArraySlice<FieldPosition>) -> Double {
            let v = x.map(\.middle).sorted(); return v[v.count / 2]
        }
        return median(p.suffix(p.count / 2)) - median(p.prefix(p.count / 2))
    }

}


public struct FieldPosition: Sendable, Hashable {
    public let minute: Double
    public let low: Double
    public let middle: Double
    public let high: Double
}
