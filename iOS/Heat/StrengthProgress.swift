import SwiftUI
import Charts
import HeatCore

// Progress: is each exercise getting stronger, the records, and the working sets for each muscle this week.
// All the numbers come from HeatCore (StrengthMath); these views only draw them.

struct ExerciseRef: Hashable { let id: String }

/// The words for a trend: "Stronger: +6% in 4 weeks".
func trendText(_ t: StrengthTrend) -> String {
    let pct = "\(t.change >= 0 ? "+" : "−")\(Int((abs(t.change) * 100).rounded()))%"
    switch t.direction {
    case .up: return "Stronger: \(pct) in 4 weeks"
    case .down: return "Weaker: \(pct) in 4 weeks"
    case .flat: return "The same as 4 weeks before (\(pct))"
    case .tooLittleData: return "Too few sessions for a trend (2 are necessary in each 4 weeks)"
    }
}

func trendIcon(_ t: StrengthTrend) -> (String, Color) {
    switch t.direction {
    case .up: return ("arrow.up.right", Palette.green)
    case .down: return ("arrow.down.right", Palette.red)
    case .flat: return ("arrow.right", .secondary)
    case .tooLittleData: return ("ellipsis", .secondary)
    }
}

/// The rows in the Strength tab: one for each exercise that has sessions, the newest first.
struct ProgressRows: View {
    @EnvironmentObject var store: StrengthStore

    var body: some View {
        let rows = Self.rows(store.log.sessions)
        if !rows.isEmpty {
            Section("Progress") {
                NavigationLink(value: "muscles") {
                    Label("Sets for each muscle this week", systemImage: "chart.bar.fill")
                }
                .accessibilityIdentifier("muscle-week")
                ForEach(rows, id: \.exercise.id) { row in
                    NavigationLink(value: ExerciseRef(id: row.exercise.id)) {
                        HStack {
                            VStack(alignment: .leading, spacing: 2) {
                                Text(row.exercise.name)
                                Text(trendText(row.trend)).font(.footnote).foregroundStyle(.secondary)
                            }
                            Spacer()
                            let icon = trendIcon(row.trend)
                            Image(systemName: icon.0).foregroundStyle(icon.1)
                        }
                    }
                    .accessibilityElement(children: .combine)
                    .accessibilityIdentifier("progress-\(row.exercise.id)")
                }
            }
        }
    }

    static func rows(_ sessions: [StrengthSession]) -> [(exercise: Exercise, trend: StrengthTrend, last: Date)] {
        var ids: [String: Date] = [:]
        for s in sessions { for item in s.items where !item.workSets.isEmpty { ids[item.exerciseID] = max(ids[item.exerciseID] ?? .distantPast, s.start) } }
        return ids.compactMap { id, last in
            guard let e = ExerciseCatalog.exercise(id) else { return nil }
            let h = StrengthMath.history(of: id, in: sessions)
            return (e, StrengthMath.trend(h, measure: e.measure, now: Date()), last)
        }
        .sorted { $0.last > $1.last }
    }
}

/// One exercise through time: the progress number, the volume, the records and each day.
struct ExerciseProgress: View {
    @EnvironmentObject var store: StrengthStore
    let exerciseID: String

    var body: some View {
        if let exercise = ExerciseCatalog.exercise(exerciseID) {
            let unit = store.log.unit
            let history = StrengthMath.history(of: exerciseID, in: store.log.sessions)
            let trend = StrengthMath.trend(history, measure: exercise.measure, now: Date())
            List {
                Section {
                    let icon = trendIcon(trend)
                    Label(trendText(trend), systemImage: icon.0).foregroundStyle(icon.1 == .secondary ? Color.primary : icon.1)
                        .accessibilityIdentifier("trend-line")
                } footer: {
                    Text("The mean of the last 4 weeks against the 4 weeks before. A change below 2.5% is shown as the same.")
                }
                Section {
                    NavigationLink(value: GuideRef(id: exerciseID)) {
                        HStack(spacing: 12) { ExerciseThumb(id: exerciseID); Text("How to do it") }
                    }
                }
                if history.count >= 2 {
                    ExerciseCharts(exercise: exercise, unit: unit, history: history,
                                   sets: StrengthMath.setPoints(of: exerciseID, in: store.log.sessions, measure: exercise.measure))
                } else {
                    Section { Text("The graphs start after 2 sessions of this exercise.").foregroundStyle(.secondary) }
                }
                let records = StrengthMath.records(history, measure: exercise.measure)
                if !records.isEmpty {
                    Section("Records") {
                        ForEach(records, id: \.kind) { r in
                            LabeledContent(r.kind.title) {
                                VStack(alignment: .trailing) {
                                    Text(recordText(r, unit)).font(.body.monospacedDigit())
                                    Text(r.date.formatted(date: .abbreviated, time: .omitted)).font(.caption).foregroundStyle(.secondary)
                                }
                            }
                            .accessibilityElement(children: .combine)
                            .accessibilityIdentifier("record-\(r.kind.rawValue)")
                        }
                    }
                }
                Section("Each day") {
                    ForEach(history.reversed(), id: \.sessionID) { d in
                        LabeledContent(d.date.formatted(date: .abbreviated, time: .omitted), value: dayText(d, exercise.measure, unit))
                    }
                }
            }
            .navigationTitle(exercise.name)
            .navigationBarTitleDisplayMode(.inline)
        }
    }

    func recordText(_ r: StrengthRecord, _ unit: WeightUnit) -> String {
        switch r.kind {
        case .heaviestWeight, .estimatedMax, .dayVolume, .leastAssistance: return unit.text(kg: r.value)
        case .mostReps: return "\(Int(r.value))"
        case .longestHold: return "\(Int(r.value)) s"
        }
    }

    func dayText(_ d: ExerciseDay, _ m: SetMeasure, _ unit: WeightUnit) -> String {
        var parts = [plural(d.workSets, "set")]
        if let w = d.topWeightKg, let r = d.topWeightReps, m == .weightReps { parts.append("top \(unit.number(kg: w)) \(unit.rawValue) × \(r)") }
        if m == .assistedReps, let w = d.leastAssistKg { parts.append("least help \(unit.number(kg: w)) \(unit.rawValue)") }
        if m != .assistedReps, let e = d.bestMaxKg { parts.append("max ≈ \(unit.number(kg: e))") }
        if m == .bodyweightReps || m == .assistedReps { parts.append("most \(d.mostReps)") }
        if let h = d.longestHold { parts.append("\(Int(h)) s") }
        return parts.joined(separator: " · ")
    }
}

/// What the graph of an exercise shows.
enum ExerciseMetric: String, CaseIterable, Identifiable {
    case weight = "Weight", reps = "Reps", max = "Max", volume = "Volume", hold = "Time"
    var id: String { rawValue }

    static func options(_ m: SetMeasure, hasWeight: Bool) -> [ExerciseMetric] {
        switch m {
        case .weightReps: return [.weight, .reps, .max, .volume]
        case .bodyweightReps, .assistedReps: return hasWeight ? [.reps, .weight] : [.reps]
        case .timed: return hasWeight ? [.hold, .weight] : [.hold]
        }
    }
}

enum GraphRange: String, CaseIterable, Identifiable {
    case quarter = "3 months", year = "1 year", all = "All"
    var id: String { rawValue }
    var days: Double? { self == .quarter ? 92 : self == .year ? 366 : nil }
}

/// The weight, the sets and repetitions, the estimated maximum and the volume of one exercise over time.
struct ExerciseCharts: View {
    let exercise: Exercise
    let unit: WeightUnit
    let history: [ExerciseDay]
    let sets: [StrengthMath.SetPoint]
    @State private var chosen: ExerciseMetric?
    @State private var range = GraphRange.quarter

    var body: some View {
        let options = ExerciseMetric.options(exercise.measure, hasWeight: sets.contains { ($0.weightKg ?? 0) > 0 })
        let metric = chosen ?? options[0]
        let from = range.days.map { Date().addingTimeInterval(-$0 * 86_400) } ?? .distantPast
        let sets = sets.filter { $0.date >= from }, days = history.filter { $0.date >= from }
        Section {
            if options.count > 1 {
                Picker("Graph", selection: Binding(get: { metric }, set: { chosen = $0 })) {
                    ForEach(options) { Text($0.rawValue).tag($0) }
                }
                .pickerStyle(.segmented)
                .accessibilityIdentifier("graph-metric")
            }
            VStack(alignment: .leading, spacing: 8) {
                Text(title(metric)).font(.subheadline.weight(.semibold))
                if days.isEmpty {
                    Text("No sessions in this time.").foregroundStyle(.secondary).frame(height: 200)
                } else {
                    chart(metric, sets, days).frame(height: 210)
                        .accessibilityIdentifier("progress-chart")
                }
                Text(note(metric)).font(.footnote).foregroundStyle(.secondary)
            }
            .padding(.vertical, 6)
            Picker("Time", selection: $range) { ForEach(GraphRange.allCases) { Text($0.rawValue).tag($0) } }
                .pickerStyle(.segmented)
                .accessibilityIdentifier("graph-range")
        }
    }

    @ViewBuilder func chart(_ metric: ExerciseMetric, _ sets: [StrengthMath.SetPoint], _ days: [ExerciseDay]) -> some View {
        switch metric {
        case .weight:
            Chart {
                ForEach(sets.filter { ($0.weightKg ?? 0) > 0 }) { s in
                    PointMark(x: .value("Day", s.date), y: .value("Weight", unit.fromKg(s.weightKg!)))
                        .foregroundStyle(Palette.accent.opacity(s.isTop ? 1 : 0.35))
                        .symbolSize(s.isTop ? 60 : 30)
                }
                ForEach(sets.filter(\.isTop)) { s in
                    LineMark(x: .value("Day", s.date), y: .value("Weight", unit.fromKg(s.weightKg!)))
                        .foregroundStyle(Palette.accent)
                }
            }
            .chartYScale(domain: .automatic(includesZero: false))
        case .reps:
            Chart(sets) { s in                         // one block for each set, on top of each other
                BarMark(x: .value("Day", s.date, unit: .day), yStart: .value("From", Double(base(s, sets))),
                        yEnd: .value("To", Double(base(s, sets) + s.reps) - 0.25), width: range == .quarter ? .fixed(9) : .automatic)
                    .foregroundStyle(Palette.accent.opacity(s.number % 2 == 1 ? 0.95 : 0.6))
            }
        case .max: line(days.compactMap { d in d.bestMaxKg.map { (d.date, unit.fromKg($0)) } })
        case .hold: line(days.compactMap { d in d.longestHold.map { (d.date, $0) } })
        case .volume:
            Chart(days, id: \.sessionID) { d in
                BarMark(x: .value("Day", d.date, unit: .day), y: .value("Volume", unit.fromKg(d.volumeKg)),
                        width: range == .quarter ? .fixed(9) : .automatic)
                    .foregroundStyle(Palette.accent.opacity(0.8))
            }
        }
    }

    func line(_ points: [(Date, Double)]) -> some View {
        Chart(points, id: \.0) { p in
            LineMark(x: .value("Day", p.0), y: .value("Value", p.1)).foregroundStyle(Palette.accent)
            PointMark(x: .value("Day", p.0), y: .value("Value", p.1)).foregroundStyle(Palette.accent)
        }
        .chartYScale(domain: .automatic(includesZero: false))
    }

    /// The repetitions of the sets before this one in the same session.
    func base(_ s: StrengthMath.SetPoint, _ all: [StrengthMath.SetPoint]) -> Int {
        all.filter { $0.sessionID == s.sessionID && $0.number < s.number }.reduce(0) { $0 + $1.reps }
    }

    func title(_ m: ExerciseMetric) -> String {
        switch m {
        case .weight where exercise.measure == .assistedReps: return "Help from the machine (\(unit.rawValue)); less is better"
        case .weight: return "Weight used (\(unit.rawValue))"
        case .reps: return "Sets and repetitions"
        case .max: return "Estimated maximum for 1 repetition (\(unit.rawValue))"
        case .volume: return "Volume: weight × repetitions (\(unit.rawValue))"
        case .hold: return "Longest hold (seconds)"
        }
    }

    func note(_ m: ExerciseMetric) -> String {
        switch m {
        case .weight where exercise.measure == .assistedReps: return "The line is the set with the least help of each session."
        case .weight: return "The line is the heaviest set of each session. The light dots are the other working sets."
        case .reps: return "Each block is one working set. Its height is the number of repetitions."
        case .max: return "Calculated from the best set of each session with 12 repetitions or fewer."
        case .volume: return "All working sets of a session together."
        case .hold: return "The longest set of each session."
        }
    }
}

/// Working sets for each muscle in this week. 10 to 20 sets a week for a muscle is the usual range for growth.
struct MuscleWeek: View {
    @EnvironmentObject var store: StrengthStore
    @Environment(\.dynamicTypeSize) private var textSize

    func bar(_ sets: Double, _ most: Double) -> some View {
        GeometryReader { g in
            ZStack(alignment: .leading) {
                Capsule().fill(Color.secondary.opacity(0.15))
                Capsule().fill(sets >= 10 ? Palette.green : Palette.accent).frame(width: g.size.width * sets / most)
            }
        }
        .frame(height: 8).accessibilityHidden(true)
    }

    var body: some View {
        let week = Calendar.current.dateInterval(of: .weekOfYear, for: Date()) ?? DateInterval(start: Date().addingTimeInterval(-7 * 86_400), duration: 7 * 86_400)
        let sets = StrengthMath.hardSets(in: store.log.sessions, during: week) { ExerciseCatalog.exercise($0) }
        let rows = Muscle.allCases.map { ($0, sets[$0] ?? 0) }.sorted { $0.1 > $1.1 }
        List {
            let worked = rows.filter { $0.1 > 0 }, rest = rows.filter { $0.1 == 0 }
            if worked.isEmpty {
                ContentUnavailableView("No sets this week", systemImage: "dumbbell", description: Text("Log a strength session. Then each muscle shows its working sets here."))
                    .listRowBackground(Color.clear).accessibilityIdentifier("muscle-chart")
            } else {
                Section {
                    let most = max(10, worked[0].1)
                    Group {
                        if textSize.isAccessibilitySize {
                            VStack(spacing: 16) {
                                ForEach(worked, id: \.0) { row in
                                    VStack(alignment: .leading, spacing: 6) {
                                        HStack(alignment: .firstTextBaseline) { Text(row.0.title); Spacer(minLength: 8); Text(setText(row.1)).monospacedDigit().foregroundStyle(.secondary) }.font(.subheadline)
                                        bar(row.1, most)
                                    }
                                    .accessibilityElement(children: .combine)
                                }
                            }
                        } else {
                            Grid(alignment: .leading, horizontalSpacing: 12, verticalSpacing: 12) {
                                ForEach(worked, id: \.0) { row in
                                    GridRow {
                                        Text(row.0.title).font(.subheadline).accessibilityLabel("\(row.0.title): \(setText(row.1)) sets")
                                        bar(row.1, most)
                                        Text(setText(row.1)).font(.subheadline.monospacedDigit()).foregroundStyle(.secondary)
                                            .gridColumnAlignment(.trailing).accessibilityHidden(true)
                                    }
                                }
                            }
                        }
                    }
                    .padding(.vertical, 6)
                    .accessibilityElement(children: .contain)
                    .accessibilityIdentifier("muscle-chart")
                } header: { Text("Working sets") } footer: {
                    Text("Green: 10 sets or more, the usual quantity for growth. A set counts 1 for the main muscles and 0.5 for the helper muscles. Warm-up sets do not count.")
                }
                if !rest.isEmpty { Section("No sets yet") { Text(rest.map(\.0.title).joined(separator: ", ")).font(.subheadline).foregroundStyle(.secondary) } }
            }
        }
        .navigationTitle("Muscles this week")
        .navigationBarTitleDisplayMode(.inline)
    }

    func setText(_ v: Double) -> String { v == v.rounded() ? "\(Int(v))" : String(format: "%.1f", v) }
}
