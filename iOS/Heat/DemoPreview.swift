#if DEBUG
import HeatCore
import SwiftUI

/// Debug builds only: `-demo <sport>` shows a made-up session on a real field outline, for screenshots and UI tests
/// in the simulator. Never in Release. The analysis gets the nearby outlines, as if found on OpenStreetMap.
enum DemoPreview {
    static var sport: Sport? {
        let a = ProcessInfo.processInfo.arguments
        guard let i = a.firstIndex(of: "-demo"), i + 1 < a.count else { return nil }
        return Sport(rawValue: a[i + 1])
    }

    struct RNG { var s: UInt64
        mutating func next() -> Double {
            s &+= 0x9E3779B97F4A7C15; var z = s
            z = (z ^ (z >> 30)) &* 0xBF58476D1CE4E5B9; z = (z ^ (z >> 27)) &* 0x94D049BB133111EB
            return Double((z ^ (z >> 31)) >> 11) / Double(1 << 53)
        }
        mutating func normal() -> Double { sqrt(-2 * log(max(1e-12, next()))) * cos(2 * .pi * next()) }
        mutating func range(_ a: Double, _ b: Double) -> Double { a + (b - a) * next() }
    }

    static func analysis(_ sport: Sport) -> GameAnalysis {
        let (fieldId, nearby): (String, [String]) = switch sport {
        case .soccer: ("294260274", ["294260274", "97433562", "294260268", "97432058"])
        case .basketball: ("1204807770", ["1204807770", "1204807769", "1204807771"])
        case .pickleball: ("1490354744", ["1490354744", "1490354743", "1490354745"])
        case .run: ("97433562", ["97433562", "294260274"])   // laps around a pitch
        }
        let pitch = DemoFields.pitch(fieldId)
        let frame = LocalFrame(lat0: pitch.outline[0].lat, lon0: pitch.outline[0].lon)
        let rect = FieldDetect.rect(ofOutline: pitch.outline.map { frame.project(lat: $0.lat, lon: $0.lon) })
        var truth = sport == .run ? laps(rect) : play(rect, sport: sport)
        if sport == .soccer, ProcessInfo.processInfo.arguments.contains("-demo-two-fields") {
            // half the session here, a walk, then half on the next field
            let other = DemoFields.pitch("97433562")
            let r2 = FieldDetect.rect(ofOutline: other.outline.map { frame.project(lat: $0.lat, lon: $0.lon) })
            truth = Array(truth.prefix(truth.count / 2))
            var t = truth.last!.t
            let from = truth.last!.p
            for k in 1...60 {
                let q = Double(k) / 60
                t += 1; truth.append((t, XY(from.x + (r2.center.x - from.x) * q, from.y + (r2.center.y - from.y) * q), 1.3))
            }
            let second = play(r2, sport: sport)
            truth += second.prefix(second.count / 2).map { (t: t + $0.t, p: $0.p, v: $0.v) }
        }
        // watch-like recording: slowly drifting error, jitter, Doppler speed, a few dropouts
        var rng = RNG(s: 11)
        var e = XY(0, 0)
        var fixes: [Fix] = []
        for x in truth {
            e = XY(0.97 * e.x + 0.9 * rng.normal(), 0.97 * e.y + 0.9 * rng.normal())
            guard rng.next() > 0.02 else { continue }
            let ll = frame.unproject(XY(x.p.x + e.x + 0.8 * rng.normal(), x.p.y + e.y + 0.8 * rng.normal()))
            fixes.append(Fix(t: x.t, lat: ll.lat, lon: ll.lon, accuracy: 4, speed: max(0, x.v + 0.2 * rng.normal())))
        }
        // heart rate follows effort
        var hr = 95.0
        var heart: [HeartSample] = []
        for x in truth where Int(x.t) % 5 == 0 {
            hr += ((100 + 13 * x.v) - hr) * 0.08
            heart.append(HeartSample(t: x.t, bpm: hr + 2 * rng.normal()))
        }
        return GameAnalysis.analyze(fixes: fixes, sport: sport, heart: heart,
                                    pitches: nearby.map(DemoFields.pitch))!
    }

    /// Play on `r`: short moves, stops, runs (soccer: long runs; basketball: fast breaks; pickleball: one side).
    static func play(_ r: PlayRect, sport: Sport) -> [(t: Double, p: XY, v: Double)] {
        var rng = RNG(s: 5)
        let f = Field(center: r.center, angle: r.angle, length: r.length, width: r.width)
        let L = r.length / 2, W = r.width / 2
        var pos = XY(sport == .pickleball ? L * 0.6 : 0, 0), t = 0.0
        var out: [(t: Double, p: XY, v: Double)] = []
        func go(_ goal: XY, _ v: Double) {
            while hypot(goal.x - pos.x, goal.y - pos.y) > 0.01 {
                let d = hypot(goal.x - pos.x, goal.y - pos.y), s = min(d, v)
                pos = XY(pos.x + (goal.x - pos.x) / d * s, pos.y + (goal.y - pos.y) / d * s)
                t += 1; out.append((t, f.fromField(pos), s))
            }
        }
        func wait(_ n: Int) { for _ in 0..<n { t += 1; out.append((t, f.fromField(pos), 0)) } }
        let moves = sport == .soccer ? 260 : sport == .basketball ? 300 : 420
        for m in 0..<moves {
            switch sport {
            case .soccer where m % 14 == 7:
                let dir: Double = pos.x > 0 ? -1 : 1
                go(XY(pos.x + dir * rng.range(35, 55), max(-W, min(W, pos.y + rng.range(-12, 12)))), rng.range(5.5, 7.4))
            case .basketball where m % 18 == 9:
                let side: Double = pos.x < 0 ? 1 : -1
                go(XY(-side * (L - 4), pos.y), 2.2); wait(2)
                go(XY(side * (L - 4), rng.range(-W / 3, W / 3)), rng.range(4.8, 6.2))
            default:
                var goal: XY
                if sport == .pickleball {
                    goal = XY(rng.range(0.4, L + 1), rng.range(-W * 0.9, W * 0.9))   // own side, past the baseline
                } else {
                    let a = rng.range(0, 2 * .pi), d = rng.range(3, 12)
                    goal = XY(max(-L, min(L, pos.x + d * cos(a))), max(-W, min(W, pos.y + d * sin(a))))
                }
                go(goal, rng.next() < 0.5 ? rng.range(0.9, 1.5) : rng.range(2.0, 3.2))
                wait(Int(rng.range(1, 6)))
            }
        }
        return out
    }

    /// A 400 m track session: walk on, 6 laps at a varying pace, cool down.
    static func laps(_ r: PlayRect) -> [(t: Double, p: XY, v: Double)] {
        var rng = RNG(s: 9)
        let f = Field(center: r.center, angle: r.angle, length: r.length, width: r.width)
        // standard 400 m track around the field: 84.39 m straights, 36.5 m bends (lane 1)
        let radius = 36.5, straight = (400 - 2 * .pi * radius) / 2
        func onLoop(_ s: Double) -> XY {
            let s = s.truncatingRemainder(dividingBy: 400)
            if s < straight { return XY(-straight / 2 + s, -radius) }
            if s < straight + .pi * radius { let a = -Double.pi / 2 + (s - straight) / radius
                return XY(straight / 2 + radius * cos(a), radius * sin(a)) }
            if s < 2 * straight + .pi * radius { return XY(straight / 2 - (s - straight - .pi * radius), radius) }
            let a = Double.pi / 2 + (s - 2 * straight - .pi * radius) / radius
            return XY(-straight / 2 + radius * cos(a), radius * sin(a))
        }
        var out: [(t: Double, p: XY, v: Double)] = []
        var t = 0.0, s = 0.0
        for k in 0..<40 { t += 1; out.append((t, f.fromField(XY(-straight / 2 - 40 + Double(k), -radius - 8)), 1.2)) }
        for lap in 0..<6 {
            let v = (lap == 5 ? 5.2 : 4.0) * (1 + 0.05 * rng.normal())
            let end = Double(lap + 1) * 400
            while s < end { s = min(end, s + v); t += 1; out.append((t, f.fromField(onLoop(s)), v)) }
        }
        for _ in 0..<60 { s += 1.3; t += 1; out.append((t, f.fromField(onLoop(s)), 1.3)) }
        return out
    }
}

/// Debug-only launch flags for screenshots: `-demo-mode Runs`, `-demo-at <card id>`, `-demo-replay <seconds>`.
enum DebugArgs {
    static func value(_ flag: String) -> String? {
        let a = ProcessInfo.processInfo.arguments
        guard let i = a.firstIndex(of: flag), i + 1 < a.count else { return nil }
        return a[i + 1]
    }
    static var mapMode: MapMode? { value("-demo-mode").flatMap(MapMode.init(rawValue:)) }
    static var replayAt: Double? { value("-demo-replay").flatMap(Double.init) }
    /// `-demo-play`: the replay starts by itself (for the GIF of the README).
    static var play: Bool { ProcessInfo.processInfo.arguments.contains("-demo-play") }
}

struct DemoScreen: View {
    let a: GameAnalysis
    var body: some View {
        NavigationStack {
            ScrollViewReader { proxy in
                ScrollView { GameBody(a: a) }
                    .task {
                        guard let at = DebugArgs.value("-demo-at") else { return }
                        try? await Task.sleep(for: .milliseconds(600))
                        proxy.scrollTo(at, anchor: .top)
                    }
            }
                .background(Color(.systemGroupedBackground))
                .navigationTitle("\(a.sport.title) · demo").navigationBarTitleDisplayMode(.inline)
                .toolbar { ToolbarItem(placement: .topBarTrailing) { ShareHeatButton(a: a, title: a.sport.title) } }
                .task {
                    // -demo-share: write the share image to Documents/share.png for checking
                    guard ProcessInfo.processInfo.arguments.contains("-demo-share"),
                          let ui = try? await HeatImage.render(a, title: a.sport.title) else { return }
                    let url = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0].appendingPathComponent("share.png")
                    try? ui.pngData()?.write(to: url)
                }
        }
    }
}
#endif
