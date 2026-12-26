import Charts
import HeatCore
import SwiftUI

/// Colours shared by the map and the cards.
enum Palette {
    /// The orange of Heat, for pictures and maps that are always dark.
    static let flame = Color(red: 1.0, green: 0.42, blue: 0.16)
    /// Below white text: 4.5 to 1 or better.
    static let accentFill = Color(red: 0.80, green: 0.28, blue: 0.04)
    // Colours for text and symbols: darker on a light page, so that small text stays readable.
    static let accent = adaptive(light: (0.80, 0.28, 0.04), dark: (1.0, 0.42, 0.16))
    static let red = adaptive(light: (0.78, 0.10, 0.08), dark: (1.0, 0.45, 0.40))
    static let orange = adaptive(light: (0.64, 0.35, 0.0), dark: (1.0, 0.68, 0.25))
    static let green = adaptive(light: (0.07, 0.47, 0.19), dark: (0.30, 0.82, 0.42))
    private static func adaptive(light l: (CGFloat, CGFloat, CGFloat), dark d: (CGFloat, CGFloat, CGFloat)) -> Color {
        Color(UIColor { t in let c = t.userInterfaceStyle == .dark ? d : l; return UIColor(red: c.0, green: c.1, blue: c.2, alpha: 1) })
    }

    /// Heat: violet → magenta → orange → pale yellow (like "inferno"). No green, so it stays visible on turf;
    /// brighter always means more time, which also reads with red–green colour blindness.
    static func heat(_ v: Double) -> (Double, Double, Double) {
        let stops: [(Double, (Double, Double, Double))] = [(0, (0.30, 0.15, 0.75)), (0.35, (0.85, 0.20, 0.55)),
                                                            (0.65, (1, 0.55, 0.10)), (1, (1, 0.95, 0.35))]
        var i = 1
        while i < stops.count - 1 && v > stops[i].0 { i += 1 }
        let (a, ca) = stops[i - 1], (b, cb) = stops[i]
        let k = max(0, min(1, (v - a) / (b - a)))
        return (ca.0 + (cb.0 - ca.0) * k, ca.1 + (cb.1 - ca.1) * k, ca.2 + (cb.2 - ca.2) * k)
    }

    /// Run colour by top speed: yellow (about 3.5 m/s) → orange → red-magenta (8 m/s and up).
    static func speedColor(_ v: Double) -> UIColor {
        let k = max(0, min(1, (v - 3.5) / 4.5))
        return UIColor(hue: 0.14 - 0.17 * k < 0 ? 0.97 + (0.14 - 0.17 * k) : 0.14 - 0.17 * k,
                       saturation: 0.9, brightness: 1, alpha: 0.95)
    }

    static let zoneColors: [Color] = [Color(white: 0.75), Color(red: 0.35, green: 0.75, blue: 0.95),
                                      Color(red: 1.0, green: 0.72, blue: 0.2), Color(red: 0.95, green: 0.25, blue: 0.3)]
}

func kmh(_ v: Double) -> String { String(format: "%.1f km/h", v * 3.6) }
func clock(_ s: Double) -> String {
    let n = Int(s.rounded()); return n >= 3600 ? String(format: "%d:%02d:%02d", n / 3600, n / 60 % 60, n % 60)
        : String(format: "%d:%02d", n / 60, n % 60)
}

/// A titled card.
struct Card<Content: View>: View {
    let title: String
    var subtitle: String?
    @ViewBuilder var content: Content
    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            VStack(alignment: .leading, spacing: 2) {
                Text(title).font(.headline)
                if let subtitle { Text(subtitle).font(.caption).foregroundStyle(.secondary) }
            }
            content
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(14)
        .background(Color(.secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 14))
    }
}

/// Which field the game was on, and how sure.
struct FieldLine: View {
    let match: FieldMatch
    var used: [UsedField] { match.used }
    var sport: Sport = .soccer
    var body: some View {
        HStack(spacing: 8) {
            Image(systemName: icon).foregroundStyle(.secondary)
            Text(text).font(.subheadline)
            Spacer(minLength: 0)
        }
        .accessibilityIdentifier("field-line")
    }
    func label(_ name: String?) -> String {
        let field = sport == .soccer || sport == .run
        guard let n = name, !n.isEmpty else { return field ? "a mapped field" : "a mapped court" }
        return n.allSatisfy(\.isNumber) ? (field ? "Field " : "Court ") + n : n
    }

    var icon: String {
        if used.count >= 2 { return "arrow.left.arrow.right" }; if case .mapped = match.source { return "mappin.and.ellipse" }; return "skew" }
    var text: String {
        switch match.source {
        case .mapped(_, let name):
            return "On \(label(name)) · \(Int(match.inside * 100))% of your moving time"
        case .gps where used.count >= 2:
            let names = used.map { label($0.name) }
            return "On \(names.dropLast().joined(separator: ", ")) and \(names.last!): you moved fields"
        case .gps:
            return sport == .run ? "Drawn where you ran" : "Field from your GPS: the area you covered (dashed)"
        }
    }
}

/// Time in each speed zone as one bar.
struct ZonesBar: View {
    let zones: SpeedZones
    var limits: (Double, Double, Double) = (2, 4, 5.5)
    var body: some View {
        let k = { (v: Double) in Int((v * 3.6).rounded()) }
        let parts = [("Walk", zones.walk), ("Jog", zones.jog), ("Run", zones.run), ("Sprint", zones.sprint)]
        let ranges = ["under \(k(limits.0))", "\(k(limits.0))–\(k(limits.1))", "\(k(limits.1))–\(k(limits.2))", "over \(k(limits.2))"]
        let total = max(1, zones.total)
        VStack(alignment: .leading, spacing: 8) {
            GeometryReader { g in
                HStack(spacing: 2) {
                    ForEach(Array(parts.enumerated()), id: \.offset) { i, p in
                        Palette.zoneColors[i].frame(width: max(0, g.size.width * p.1 / total - 2))
                    }
                }
                .clipShape(RoundedRectangle(cornerRadius: 5))
            }
            .frame(height: 14)
            ViewThatFits(in: .horizontal) {
                HStack {
                    ForEach(0..<4, id: \.self) { i in
                        legend(i, parts, ranges).fixedSize()
                        if i < 3 { Spacer(minLength: 6) }
                    }
                }
                Grid(alignment: .leading, horizontalSpacing: 24, verticalSpacing: 10) {
                    GridRow { legend(0, parts, ranges); legend(1, parts, ranges) }
                    GridRow { legend(2, parts, ranges); legend(3, parts, ranges) }
                }
            }
        }
        .accessibilityIdentifier("zones")
    }

    func legend(_ i: Int, _ parts: [(String, Double)], _ ranges: [String]) -> some View {
        VStack(alignment: .leading, spacing: 1) {
            HStack(spacing: 4) {
                Circle().fill(Palette.zoneColors[i]).frame(width: 7, height: 7)
                Text(parts[i].0).font(.caption2).foregroundStyle(.secondary)
            }
            Text(clock(parts[i].1)).font(.footnote.monospacedDigit().weight(.semibold))
            Text(ranges[i]).font(.caption2.monospacedDigit()).foregroundStyle(.secondary)
        }
        .accessibilityElement(children: .combine)
    }
}

/// Speed over the game in 20-second steps (mean), with long runs marked at their top speed.
struct IntensityTimeline: View {
    let a: GameAnalysis
    @ScaledMetric(relativeTo: .caption) private var chartHeight = 150.0
    var buckets: [(min: Double, kmh: Double)] {
        guard let t0 = a.samples.first?.t else { return [] }
        var sum: [Int: (Double, Int)] = [:]
        for s in a.samples { let k = Int((s.t - t0) / 20); let v = sum[k] ?? (0, 0); sum[k] = (v.0 + s.speed, v.1 + 1) }
        return sum.keys.sorted().map { (Double($0) / 3, sum[$0]!.0 / Double(sum[$0]!.1) * 3.6) }
    }
    var body: some View {
        let t0 = a.samples.first?.t ?? 0
        Chart {
            ForEach(Array(buckets.enumerated()), id: \.offset) { _, b in
                AreaMark(x: .value("min", b.min), y: .value("km/h", b.kmh))
                    .foregroundStyle(LinearGradient(colors: [Palette.accent.opacity(0.45), Palette.accent.opacity(0.08)],
                                                    startPoint: .top, endPoint: .bottom))
                    .interpolationMethod(.monotone)
                LineMark(x: .value("min", b.min), y: .value("km/h", b.kmh))
                    .foregroundStyle(Palette.accent).lineStyle(StrokeStyle(lineWidth: 1.5))
                    .interpolationMethod(.monotone)
            }
            ForEach(Array(a.runs.filter { $0.isLong || $0.courtLength }.enumerated()), id: \.offset) { _, r in
                // a tick under the curve where each long run starts
                RuleMark(x: .value("min", (r.start - t0) / 60), yStart: .value("km/h", 0), yEnd: .value("km/h", 2.5))
                    .foregroundStyle(Color.primary.opacity(0.55)).lineStyle(StrokeStyle(lineWidth: 1.5))
            }
        }
        .chartYAxis { AxisMarks(values: .automatic(desiredCount: 3)) }
        .chartYAxisLabel("km/h")
        .chartXAxisLabel("minutes")
        .frame(height: chartHeight)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Speed through the game")
        .accessibilityValue(spoken)
        .accessibilityIdentifier("intensity")
    }

    /// "Fastest stretch at 12 minutes, 17 km/h; 6 long runs marked."
    var spoken: String {
        guard let top = buckets.max(by: { $0.kmh < $1.kmh }) else { return "No data" }
        let long = a.runs.filter { $0.isLong || $0.courtLength }.count
        return "Fastest stretch at \(Int(top.min)) minutes, \(Int(top.kmh.rounded())) km/h; \(long) long runs marked."
    }
}

/// Lap list with a bar per lap (shorter bar = faster lap).
struct LapsCard: View {
    let laps: [Lap]
    var body: some View {
        let best = laps.map(\.time).min() ?? 1, worst = laps.map(\.time).max() ?? 1
        VStack(spacing: 6) {
            ForEach(laps, id: \.number) { l in
                HStack(spacing: 10) {
                    Text("\(l.number)").font(.footnote.monospacedDigit()).foregroundStyle(.secondary).frame(width: 20)
                    GeometryReader { g in
                        RoundedRectangle(cornerRadius: 4)
                            .fill(l.time == best ? Palette.accent : Palette.accent.opacity(0.35))
                            .frame(width: g.size.width * (0.45 + 0.55 * (l.time - best + 1) / (worst - best + 1)))
                    }
                    .frame(height: 12)
                    Text(clock(l.time)).font(.footnote.monospacedDigit().weight(l.time == best ? .bold : .regular))
                        .fixedSize()
                    Text("\(Int(l.distance)) m").font(.caption.monospacedDigit()).foregroundStyle(.secondary)
                        .fixedSize()
                }
            }
        }
        .accessibilityIdentifier("laps")
    }
}

/// Where the running goes: a rose of 12 directions. With a known field, up = along the field.
struct DirectionRose: View {
    let bins: [Double]
    let relativeToField: Bool
    @Environment(\.dynamicTypeSize) private var typeSize
    var body: some View {
        let layout = typeSize.isAccessibilitySize ? AnyLayout(VStackLayout(alignment: .leading, spacing: 12))
                                                  : AnyLayout(HStackLayout(spacing: 16))
        layout {
            Canvas { ctx, size in
                let c = CGPoint(x: size.width / 2, y: size.height / 2), R = min(size.width, size.height) / 2 - 4
                let m = max(bins.max() ?? 1, 1e-9)
                for ring in [0.5, 1.0] {
                    ctx.stroke(Path(ellipseIn: CGRect(x: c.x - R * ring, y: c.y - R * ring, width: 2 * R * ring, height: 2 * R * ring)),
                               with: .color(.secondary.opacity(0.25)), lineWidth: 1)
                }
                // on a field, bin 0 (along it) is drawn up; with no field, bin 0 is east and is drawn right,
                // so north is up as on a map. Angles go counter-clockwise in both.
                let turn = relativeToField ? Double.pi / 2 : 0
                for (i, v) in bins.enumerated() {
                    let a0 = Double(i) * .pi / 6 - .pi / 12, a1 = a0 + .pi / 6
                    let r = R * sqrt(v / m)
                    var p = Path(); p.move(to: c)
                    for k in 0...6 {
                        let a = a0 + (a1 - a0) * Double(k) / 6 + turn
                        p.addLine(to: CGPoint(x: c.x + r * cos(a), y: c.y - r * sin(a)))
                    }
                    p.closeSubpath()
                    ctx.fill(p, with: .color(Palette.accent.opacity(0.25 + 0.6 * v / m)))
                }
                if !relativeToField {
                    ctx.draw(Text("N").font(.caption2.weight(.semibold)).foregroundStyle(.secondary),
                             at: CGPoint(x: c.x, y: c.y - R + 6))
                }
            }
            .frame(width: 120, height: 120)
            VStack(alignment: .leading, spacing: 6) {
                let along = bins[0] + bins[1] + bins[11] + bins[5] + bins[6] + bins[7]
                let pct = Int((along * 100).rounded())
                Text("\(pct)%").font(.title2.weight(.semibold).monospacedDigit())
                Text(relativeToField ? "of running goes up or down the field" : "of running goes east–west")
                    .font(.footnote).foregroundStyle(.secondary)
                Text("\(100 - pct)% across it").font(.footnote.monospacedDigit())
            }
        }
        .accessibilityIdentifier("rose")
    }
}

/// Count and best of the runs.
struct RunsSummary: View {
    let a: GameAnalysis
    var body: some View {
        let long = a.runs.filter(\.isLong), court = a.runs.filter(\.courtLength)
        let longest = a.runs.map(\.distance).max() ?? 0
        let stats = [("\(a.runs.count)", "runs"),
                     ("\(a.sport == .basketball ? court.count : long.count)", a.sport == .basketball ? "court lengths" : "long runs"),
                     ("\(Int(longest)) m", "longest"), (kmh(a.runs.map(\.topSpeed).max() ?? a.topSpeed), "fastest")]
        ViewThatFits(in: .horizontal) {
            HStack(alignment: .top) {
                ForEach(stats.indices, id: \.self) { i in
                    stat(stats[i].0, stats[i].1)
                    if i < stats.count - 1 { Spacer(minLength: 8) }
                }
            }
            Grid(alignment: .leading, horizontalSpacing: 16, verticalSpacing: 12) {
                GridRow { stat(stats[0].0, stats[0].1); stat(stats[1].0, stats[1].1) }
                GridRow { stat(stats[2].0, stats[2].1); stat(stats[3].0, stats[3].1) }
            }
        }
        .accessibilityIdentifier("runs-summary")
    }
    func stat(_ v: String, _ label: String) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(v).font(.headline.monospacedDigit()).fixedSize()
            Text(label).font(.caption2).foregroundStyle(.secondary).fixedSize()
        }
        .accessibilityElement(children: .combine)
    }
}

/// Distance per 5 minutes, darker where more of it was running. Shows a strong start, a fade, or a second wind.
struct PeriodsChart: View {
    let periods: [Period]
    @ScaledMetric(relativeTo: .caption) private var chartHeight = 130.0
    var body: some View {
        let maxRun = max(1, periods.map(\.runningSeconds).max() ?? 1)
        VStack(alignment: .leading, spacing: 8) {
            Chart {
                ForEach(Array(periods.enumerated()), id: \.offset) { _, p in
                    BarMark(x: .value("from", "\(Int(p.startMinute))′"), y: .value("m", p.distance), width: .ratio(0.75))
                        .foregroundStyle(Palette.accent.opacity(0.35 + 0.65 * p.runningSeconds / maxRun))
                        .cornerRadius(3)
                }
            }
            .chartYAxis { AxisMarks(values: .automatic(desiredCount: 2)) }
            .frame(height: chartHeight)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("Metres covered in each 5-minute period")
            .accessibilityValue(periods.map { "from \(Int($0.startMinute)) minutes, \(Int($0.distance)) metres" }.joined(separator: "; "))
            if let summary { Text(summary)                    .font(.footnote).foregroundStyle(.secondary)
            }
        }
        .accessibilityIdentifier("periods")
    }

    /// One sentence: the busiest block and how the second half compared, per minute (the last block can be
    /// longer than 5 minutes).
    var summary: String? {
        guard periods.count >= 3, let best = periods.max(by: { $0.metresPerMinute < $1.metresPerMinute }) else { return nil }
        func rate(_ p: ArraySlice<Period>) -> Double {
            let m = p.map(\.minutes).reduce(0, +)
            return m > 0 ? p.map(\.distance).reduce(0, +) / m : 0
        }
        let first = rate(periods.prefix(periods.count / 2)), second = rate(periods.suffix(periods.count / 2))
        let change = first > 0 ? Int(((second / first) - 1) * 100) : 0
        let end = Int((best.startMinute + best.minutes).rounded())
        let busiest = "Busiest from \(Int(best.startMinute))′ to \(end)′ (\(Int(best.metresPerMinute)) m a minute). "
        if abs(change) < 8 { return busiest + "Even effort through the game." }
        return busiest + (change < 0 ? "Second half \(-change)% less ground a minute than the first."
                                     : "Second half \(change)% more ground a minute than the first.")
    }
}

/// Kilometre splits for runs: one bar per km, the best in full colour.
struct SplitsCard: View {
    let splits: [Split]
    var body: some View {
        let best = splits.map(\.seconds).min() ?? 1, worst = splits.map(\.seconds).max() ?? 1
        VStack(spacing: 6) {
            ForEach(splits, id: \.km) { s in
                HStack(spacing: 10) {
                    Text("\(s.km) km").font(.footnote.monospacedDigit()).foregroundStyle(.secondary).fixedSize()
                    GeometryReader { g in
                        RoundedRectangle(cornerRadius: 4)
                            .fill(s.seconds == best ? Palette.accent : Palette.accent.opacity(0.35))
                            .frame(width: g.size.width * (0.45 + 0.55 * (s.seconds - best + 1) / (worst - best + 1)))
                    }
                    .frame(height: 12)
                    Text(clock(s.seconds) + " /km").font(.footnote.monospacedDigit().weight(s.seconds == best ? .bold : .regular))
                        .fixedSize()
                }
                .accessibilityElement(children: .combine)
            }
        }
        .accessibilityIdentifier("splits")
    }
}

/// Time in each ninth of the field, drawn on the field's shape (long axis across the screen).
struct ZoneGridView: View {
    let grid: [[Double]]
    var body: some View {
        let m = max(grid.flatMap { $0 }.max() ?? 1, 1e-9)
        VStack(alignment: .leading, spacing: 8) {
            Grid(horizontalSpacing: 2, verticalSpacing: 2) {
                ForEach(0..<3, id: \.self) { r in
                    GridRow {
                        ForEach(0..<3, id: \.self) { c in
                            let v = grid[2 - r][c]      // row 2 (left side) on top
                            ZStack {
                                Rectangle().fill(Palette.accent.opacity(0.08 + 0.55 * v / m))
                                Text("\(Int((v * 100).rounded()))%")
                                    .font(.subheadline.monospacedDigit().weight(v == m ? .bold : .regular))
                                    .foregroundStyle(Color.primary)
                            }
                            .frame(height: 44)
                        }
                    }
                }
            }
            .clipShape(RoundedRectangle(cornerRadius: 8))
            .overlay(RoundedRectangle(cornerRadius: 8).strokeBorder(.secondary.opacity(0.4), lineWidth: 1))
            HStack {
                Text("one end"); Spacer(); Text("middle"); Spacer(); Text("other end")
            }
            .font(.caption2).foregroundStyle(.secondary)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Field zones. " + (0..<3).map { r in
            let side = ["top row", "middle row", "bottom row"][r]
            return side + ": " + zip(["one end", "middle", "other end"], (0..<3).map { grid[2 - r][$0] })
                .map { "\($0) \(Int(($1 * 100).rounded()))%" }.joined(separator: ", ")
        }.joined(separator: ". "))
        .accessibilityIdentifier("zone-grid")
    }
}


/// The game in one line, for the top of the page and the game list: what stood out, in the sport's own terms.
enum Headline {
    static func of(_ a: GameAnalysis, format: GameFormat? = nil) -> String {
        var parts: [String] = []
        switch a.sport {
        case .run:
            if a.laps.count >= 3, let best = a.laps.map(\.time).min() {
                parts.append("\(a.laps.count) laps of \(Int((a.laps.map(\.distance).reduce(0, +) / Double(a.laps.count) / 10).rounded()) * 10) m")
                parts.append("best \(clock(best))")
            } else {
                parts.append(String(format: "%.2f km", a.distance / 1000))
                if a.distance > 500 { parts.append(clock(a.duration / (a.distance / 1000)) + " /km") }
            }
        case .soccer:
            let long = a.runs.filter(\.isLong).count
            parts.append("\(long) long run\(long == 1 ? "" : "s")")
            parts.append(String(format: "%.1f km", a.distance / 1000))
        case .basketball where format == .halfCourt:
            // half court: no court-length runs to count; the bursts are what stand out
            parts.append(String(format: "%.1f km", a.distance / 1000))
            parts.append("top \(kmh(a.topSpeed))")
        case .basketball:
            let court = a.runs.filter(\.courtLength).count
            parts.append("\(court) court-length run\(court == 1 ? "" : "s")")
            parts.append(String(format: "%.1f km", a.distance / 1000))
        case .pickleball:
            parts.append(String(format: "%.1f km", a.distance / 1000))
            parts.append("top \(kmh(a.topSpeed))")
        }
        // only soccer gets "busiest" here: on courts it wraps the line, and the Effort card shows it anyway
        if a.sport == .soccer, a.periods().count >= 3,
           let best = a.periods().max(by: { $0.metresPerMinute < $1.metresPerMinute }) {
            let from = Int(best.startMinute), to = Int((best.startMinute + best.minutes).rounded())
            // the ′ minute mark is soccer's convention; other sports read "min"
            parts.append("busiest \(from)′–\(to)′")
        }
        return parts.joined(separator: " · ")
    }
}

/// Short summaries of opened games, kept on the phone, so the list can tell games apart.
enum GameSummaries {
    static let key = "heat.summaries"
    static func get(_ id: UUID) -> String? { (UserDefaults.standard.dictionary(forKey: key) as? [String: String])?[id.uuidString] }
    static func set(_ id: UUID, _ text: String) {
        var d = (UserDefaults.standard.dictionary(forKey: key) as? [String: String]) ?? [:]
        d[id.uuidString] = text
        UserDefaults.standard.set(d, forKey: key)
    }
    /// "2.58 km · Sports Field 2"
    static func line(_ a: GameAnalysis) -> String {
        var s = String(format: "%.2f km", a.distance / 1000)
        if case .mapped(_, let name) = a.fieldMatch.source, let name, !name.isEmpty, !name.allSatisfy(\.isNumber) {
            s += " · " + name
        } else if a.fieldsUsed.count >= 2 { s += " · \(a.fieldsUsed.count) fields" }
        return s
    }
}


/// Field position over time: the band you played in each minute (middle half of your time) and its middle line.
/// 0 is one end line, 1 the other; the ends have no names because the watch cannot know which goal was yours.
struct FieldPositionChart: View {
    let positions: [FieldPosition]
    let shift: Double?
    @ScaledMetric(relativeTo: .caption) private var chartHeight = 150.0

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Chart(positions, id: \.minute) { p in
                AreaMark(x: .value("Minute", p.minute), yStart: .value("From", p.low), yEnd: .value("To", p.high))
                    .foregroundStyle(Palette.accent.opacity(0.22))
                LineMark(x: .value("Minute", p.minute), y: .value("Middle", p.middle))
                    .foregroundStyle(Palette.accent)
                RuleMark(y: .value("Halfway", 0.5))
                    .foregroundStyle(Color.gray.opacity(0.5))
                    .lineStyle(StrokeStyle(lineWidth: 1, dash: [3, 3]))
            }
            .chartYScale(domain: 0...1)
            .chartYAxis {
                AxisMarks(values: [0, 0.5, 1]) { v in
                    AxisGridLine()
                    AxisValueLabel { Text(["one end", "halfway", "other end"][Int(((v.as(Double.self) ?? 0) * 2).rounded())]) }
                }
            }
            .chartXAxisLabel("minutes")
            .frame(height: chartHeight)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("Position along the field by minute")
            .accessibilityValue(summary ?? "No clear change between the halves")
            if let summary { Text(summary).font(.footnote).foregroundStyle(.secondary) }
        }
        .accessibilityIdentifier("position")
    }

    var summary: String? {
        guard let shift else { return nil }
        let pct = Int((abs(shift) * 100).rounded())
        if pct < 10 { return "You held the same part of the field through the game." }
        return "In the second half the middle of your play moved \(pct)% of the field toward the "
            + (shift > 0 ? "other end." : "first end.")
    }
}
