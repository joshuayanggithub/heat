import Charts
import HeatCore
import SwiftUI

/// The game's sport and how Heat knows it, with a menu to change it. A change is remembered for the place.
struct SportRow: View {
    let game: Game
    let change: (Sport) -> Void

    var line: String {
        switch game.basis {
        case .chosen: return "Chosen on the watch"
        case .corrected: return game.reason == "place" ? "Set by you · remembered for this place" : "Set by you"
        case .place: return "From this place · " + (game.reason ?? "")
        case .guessed: return "Guessed · " + (game.reason ?? "") + ". Correct it once and Heat remembers the place."
        case .unknown: return "Heat could not guess the sport (" + (game.reason ?? "no GPS") + "). Choose it."
        }
    }

    var body: some View {
        HStack(alignment: .center, spacing: 12) {
            Image(systemName: game.symbol).font(.title2).foregroundStyle(Palette.accent).frame(width: 32)
            VStack(alignment: .leading, spacing: 2) {
                Text(game.sport?.title ?? "Sport not known").font(.headline)
                Text(line).font(.caption).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
            }
            Spacer(minLength: 8)
            Menu {
                ForEach(Sport.allCases) { s in
                    Button { change(s) } label: {
                        if s == game.sport { Label(s.title, systemImage: "checkmark") } else { Text(s.title) }
                    }
                }
            } label: {
                Text(game.sport == nil ? "Choose" : "Change").font(.subheadline.weight(.semibold))
                    .padding(.horizontal, 12).padding(.vertical, 6)
                    .background(Palette.accent.opacity(0.14), in: Capsule())
            }
            .accessibilityIdentifier("change-sport")
        }
        .padding(12)
        .background(Color(.secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 14))
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("sport-row")
    }
}

/// A game with no usable GPS (indoors): a drawn court (no heat, there are no positions) and the numbers.
struct IndoorGame: View {
    let sport: Sport?
    let duration: Double
    let heart: [HeartSample]
    let note: String

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            if let sport, sport != .run {
                DrawnCourt(sport: sport)
                    .aspectRatio(courtAspect(sport), contentMode: .fit)
                    .frame(maxWidth: .infinity)
                    .accessibilityLabel("Drawn \(sport.title.lowercased()) court, no GPS positions")
                    .accessibilityIdentifier("drawn-court")
            }
            Text(note).font(.footnote).foregroundStyle(.secondary)
            Card(title: "This game") {
                HStack(alignment: .top) {
                    stat(clock(duration), "Time")
                    if let m = mean { stat("\(Int(m.rounded()))", "Avg heart, bpm") }
                    if let x = heart.map(\.bpm).max() { stat("\(Int(x.rounded()))", "Max heart, bpm") }
                }
            }
            if heart.count >= 2 {
                Card(title: "Heart rate") {
                    let t0 = heart.first!.t
                    Chart(Array(heart.enumerated()), id: \.offset) { _, h in
                        LineMark(x: .value("min", (h.t - t0) / 60), y: .value("bpm", h.bpm))
                            .foregroundStyle(Color(.systemRed)).interpolationMethod(.monotone)
                    }
                    .chartXAxisLabel("minutes")
                    .frame(height: 150)
                }
            }
        }
    }

    var mean: Double? { heart.isEmpty ? nil : heart.map(\.bpm).reduce(0, +) / Double(heart.count) }

    func stat(_ v: String, _ label: String) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(v).font(.title2.weight(.semibold).monospacedDigit())
            Text(label).font(.caption).foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    func courtAspect(_ s: Sport) -> CGFloat {
        let (l, w) = DrawnCourt.size(s)
        return CGFloat((l + 2) / (w + 2))
    }
}

/// Court or field lines to scale, long axis across the screen.
struct DrawnCourt: View {
    let sport: Sport

    static func size(_ s: Sport) -> (Double, Double) {
        if let t = s.templateSize { return (t.length, t.width) }
        return (105, 68)
    }

    var body: some View {
        Canvas { ctx, size in
            let (L, W) = Self.size(sport)
            let pad = 1.0
            let k = min(size.width / (L + 2 * pad), size.height / (W + 2 * pad))
            let ox = (size.width - L * k) / 2, oy = (size.height - W * k) / 2
            func p(_ x: Double, _ y: Double) -> CGPoint { CGPoint(x: ox + x * k, y: oy + y * k) }
            func line(_ a: (Double, Double), _ b: (Double, Double)) {
                var path = Path(); path.move(to: p(a.0, a.1)); path.addLine(to: p(b.0, b.1))
                ctx.stroke(path, with: .color(.white.opacity(0.9)), lineWidth: 2)
            }
            func rect(_ x: Double, _ y: Double, _ w: Double, _ h: Double) {
                ctx.stroke(Path(CGRect(origin: p(x, y), size: CGSize(width: w * k, height: h * k))),
                           with: .color(.white.opacity(0.9)), lineWidth: 2)
            }
            func circle(_ cx: Double, _ cy: Double, _ r: Double) {
                ctx.stroke(Path(ellipseIn: CGRect(x: ox + (cx - r) * k, y: oy + (cy - r) * k, width: 2 * r * k, height: 2 * r * k)),
                           with: .color(.white.opacity(0.9)), lineWidth: 2)
            }
            let ground: Color = switch sport {
            case .pickleball: Color(red: 0.16, green: 0.36, blue: 0.55)
            case .basketball: Color(red: 0.55, green: 0.36, blue: 0.22)
            default: Color(red: 0.18, green: 0.42, blue: 0.24)
            }
            ctx.fill(Path(roundedRect: CGRect(origin: .zero, size: size), cornerRadius: 14), with: .color(ground))
            rect(0, 0, L, W)
            switch sport {
            case .pickleball:
                let kitchen = 2.13
                line((L / 2, -0.3), (L / 2, W + 0.3))                                   // net
                line((L / 2 - kitchen, 0), (L / 2 - kitchen, W)); line((L / 2 + kitchen, 0), (L / 2 + kitchen, W))
                line((0, W / 2), (L / 2 - kitchen, W / 2)); line((L / 2 + kitchen, W / 2), (L, W / 2))
            case .basketball:
                line((L / 2, 0), (L / 2, W)); circle(L / 2, W / 2, 1.8)
                for end in [0.0, L] {
                    let dir = end == 0 ? 1.0 : -1.0
                    let key0 = end == 0 ? 0.0 : L - 5.8
                    rect(key0, W / 2 - 2.45, 5.8, 4.9)                                  // key
                    circle(end + dir * 5.8, W / 2, 1.8)                                 // free-throw circle
                    var arc = Path()                                                    // three-point arc
                    arc.addArc(center: p(end + dir * 1.575, W / 2), radius: 6.75 * k,
                               startAngle: .degrees(end == 0 ? -78 : 102), endAngle: .degrees(end == 0 ? 78 : 258), clockwise: false)
                    ctx.stroke(arc, with: .color(.white.opacity(0.9)), lineWidth: 2)
                }
            default:
                line((L / 2, 0), (L / 2, W)); circle(L / 2, W / 2, 9.15)
                rect(0, W / 2 - 20.16, 16.5, 40.32); rect(L - 16.5, W / 2 - 20.16, 16.5, 40.32)
                rect(0, W / 2 - 9.16, 5.5, 18.32); rect(L - 5.5, W / 2 - 9.16, 5.5, 18.32)
            }
        }
    }
}
