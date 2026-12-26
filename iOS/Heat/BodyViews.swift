import Charts
import HeatCore
import SwiftUI

/// Keeps the body measurements in one file on the phone. Nothing is sent anywhere.
@MainActor
final class BodyStore: ObservableObject {
    @Published private(set) var log: BodyLog
    @Published var note: String?
    private let url: URL

    init() {
        let dir = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        var name = "body.json"
        #if DEBUG
        let args = ProcessInfo.processInfo.arguments
        if args.contains("-body-test") {
            name = "body-test.json"
            if args.contains("-body-reset") { try? FileManager.default.removeItem(at: dir.appendingPathComponent(name)) }
        }
        #endif
        url = dir.appendingPathComponent(name)
        log = BodyLog.read(url)
    }

    func change(_ body: (inout BodyLog) -> Void) {
        body(&log)
        do { try log.write(url); note = nil } catch { note = "Could not save the measurements: \(error.localizedDescription)" }
    }
}

/// Converts between the stored numbers (kg, %, cm) and the units on the screen.
struct BodyUnits {
    let weight: WeightUnit, length: LengthUnit
    func name(_ m: BodyMetric) -> String { m.kind == .weight ? weight.rawValue : m.kind == .percent ? "%" : length.rawValue }
    func show(_ m: BodyMetric, _ v: Double) -> Double { m.kind == .weight ? weight.fromKg(v) : m.kind == .percent ? v : length.fromCm(v) }
    func store(_ m: BodyMetric, _ v: Double) -> Double { m.kind == .weight ? weight.toKg(v) : m.kind == .percent ? v : length.toCm(v) }
    func number(_ m: BodyMetric, _ v: Double) -> String {
        let x = (show(m, v) * 10).rounded() / 10
        return x == x.rounded() ? String(Int(x)) : String(format: "%.1f", x)
    }
    func text(_ m: BodyMetric, _ v: Double) -> String { number(m, v) + (m.kind == .percent ? "%" : " " + name(m)) }
    /// nil when the text is not a number or the value cannot be correct.
    func parse(_ m: BodyMetric, _ text: String) -> Double? {
        Double(text.trimmingCharacters(in: .whitespaces).replacingOccurrences(of: ",", with: "."))
            .map { store(m, $0) }.flatMap { m.range.contains($0) ? $0 : nil }
    }
}

struct BodyTab: View {
    enum Sheet: Identifiable {
        case entry(BodyEntry), goal, profile
        var id: String { switch self { case .entry(let e): return e.id.uuidString; case .goal: return "goal"; case .profile: return "profile" } }
    }
    @EnvironmentObject var store: BodyStore
    @EnvironmentObject var strength: StrengthStore
    @State private var sheet: Sheet?
    var units: BodyUnits { BodyUnits(weight: strength.log.unit, length: store.log.lengthUnit) }

    var body: some View {
        let log = store.log, now = log.state()
        NavigationStack {
            List {
                Section { BodyFigurePanel(log: log).listRowInsets(EdgeInsets()) }
                Section("Now") {
                    LabeledContent("Height", value: log.heightCm.map { log.lengthUnit.text(cm: $0) } ?? "Not set").accessibilityIdentifier("body-height")
                    if let w = now[.weight] {
                        link(.weight, w)
                        if let f = now[.bodyFat] {
                            link(.bodyFat, f)
                            let lean = BodyMath.leanMass(weightKg: w, bodyFat: f)
                            LabeledContent("Lean mass", value: units.weight.text(kg: lean)).accessibilityIdentifier("body-lean")
                        }
                    } else if let f = now[.bodyFat] { link(.bodyFat, f) }
                    if now[.bodyFat] == nil, let est = estimate(now) {
                        LabeledContent("Body fat, estimate from the tape", value: String(format: "about %.0f%%", est))
                    }
                    Button { sheet = .entry(BodyEntry(date: Date())) } label: { Label("Add measurements", systemImage: "plus") }
                        .accessibilityIdentifier("body-add")
                }
                if let n = store.note { Section { Text(n).foregroundStyle(Palette.red) } }
                if log.leanSeries.count > 1 {
                    Section("Weight and lean mass (\(units.weight.rawValue))") {
                        Chart {
                            ForEach(log.series(.weight), id: \.date) { line("Weight", $0) }
                            ForEach(log.leanSeries, id: \.date) { line("Lean mass", $0) }
                        }
                        .chartForegroundStyleScale(["Weight": Color.orange, "Lean mass": Color.teal])
                        .chartYScale(domain: .automatic(includesZero: false)).frame(height: 180).padding(.vertical, 6)
                        .accessibilityIdentifier("body-chart")
                    }
                }
                let parts = BodyMetric.tape.filter { now[$0] != nil }
                if !parts.isEmpty { Section("Body parts") { ForEach(parts) { link($0, now[$0]!) } } }
                Section("Goal physique") {
                    if let goal = log.goal {
                        ForEach(BodyMetric.allCases.filter { goal[$0] != nil }) { goalRow($0, goal[$0]!) }
                    }
                    Button(log.goal == nil ? "Set a goal" : "Change the goal") { sheet = .goal }.accessibilityIdentifier("body-goal")
                }
                if !log.entries.isEmpty {
                    Section("Days") {
                        ForEach(log.entries.reversed()) { e in
                            Button { sheet = .entry(e) } label: {
                                LabeledContent(e.date.formatted(date: .abbreviated, time: .omitted), value: plural(e.values.count, "number"))
                            }
                            .tint(.primary)
                            .swipeActions { Button("Delete", role: .destructive) { store.change { $0.delete(e.id) } } }
                        }
                    }
                }
            }
            .navigationTitle("Body")
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button { sheet = .profile } label: { Image(systemName: "ruler") }.accessibilityLabel("Height and units").accessibilityIdentifier("body-profile")
                }
            }
            .navigationDestination(for: BodyMetric.self) { BodyMetricPage(metric: $0) }
            .sheet(item: $sheet) { s in
                switch s {
                case .entry(let e): BodyEditor(entry: e, isGoal: false, units: units)
                case .goal: BodyEditor(entry: log.goal ?? BodyEntry(date: Date()), isGoal: true, units: units)
                case .profile: BodyProfile()
                }
            }
        }
    }

    func line(_ name: String, _ p: BodyPoint) -> some ChartContent {
        LineMark(x: .value("Day", p.date), y: .value("Mass", units.weight.fromKg(p.value))).foregroundStyle(by: .value("Line", name)).symbol(.circle)
    }
    func link(_ m: BodyMetric, _ v: Double) -> some View {
        NavigationLink(value: m) { LabeledContent(m.title, value: units.text(m, v)) }.accessibilityIdentifier("body-\(m.rawValue)")
    }
    func estimate(_ s: BodyEntry) -> Double? {
        guard let h = store.log.heightCm, let n = s[.neck], let w = s[.waist] else { return nil }
        return BodyMath.tapeBodyFat(sex: store.log.sex, heightCm: h, neck: n, waist: w, hips: s[.hips])
    }
    @ViewBuilder func goalRow(_ m: BodyMetric, _ goal: Double) -> some View {
        let s = store.log.series(m)
        VStack(alignment: .leading, spacing: 4) {
            LabeledContent(m.title, value: (s.last.map { units.number(m, $0.value) + " → " } ?? "") + units.text(m, goal))
            if let first = s.first, let last = s.last, let p = BodyMath.progress(first: first.value, now: last.value, goal: goal) { ProgressView(value: p) }
        }
        .accessibilityElement(children: .combine).accessibilityIdentifier("goal-\(m.rawValue)")
    }
}

struct BodyMetricPage: View {
    @EnvironmentObject var store: BodyStore
    @EnvironmentObject var strength: StrengthStore
    let metric: BodyMetric
    var body: some View {
        let units = BodyUnits(weight: strength.log.unit, length: store.log.lengthUnit), points = store.log.series(metric)
        List {
            Section("\(metric.title) (\(units.name(metric)))") {
                Chart {
                    ForEach(points, id: \.date) {
                        LineMark(x: .value("Day", $0.date), y: .value(metric.title, units.show(metric, $0.value))).symbol(.circle).foregroundStyle(.teal)
                    }
                    if let g = store.log.goal?[metric] {
                        RuleMark(y: .value("Goal", units.show(metric, g))).lineStyle(StrokeStyle(dash: [5, 4])).foregroundStyle(.orange)
                            .annotation(position: .top, alignment: .trailing) { Text("Goal").font(.caption).foregroundStyle(Palette.orange) }
                    }
                }
                .chartYScale(domain: .automatic(includesZero: false)).frame(height: 220).padding(.vertical, 6)
                if let a = points.first, let b = points.last, points.count > 1 {
                    let d = units.show(metric, b.value) - units.show(metric, a.value)
                    LabeledContent("Change since \(a.date.formatted(date: .abbreviated, time: .omitted))", value: String(format: "%+.1f %@", d, units.name(metric)))
                        .accessibilityIdentifier("body-change")
                }
            }
            if let how = metric.how { Section("How to measure") { Text(how) } }
            Section("Days") {
                ForEach(points.reversed(), id: \.date) { LabeledContent($0.date.formatted(date: .abbreviated, time: .omitted), value: units.text(metric, $0.value)) }
            }
        }
        .navigationTitle(metric.title).navigationBarTitleDisplayMode(.inline)
    }
}

/// Enters one day, or the goal. Empty fields are not stored.
struct BodyEditor: View {
    @EnvironmentObject var store: BodyStore
    @Environment(\.dismiss) private var dismiss
    @State var entry: BodyEntry
    let isGoal: Bool
    let units: BodyUnits
    @State private var texts: [BodyMetric: String]

    init(entry: BodyEntry, isGoal: Bool, units: BodyUnits) {
        _entry = State(initialValue: entry); self.isGoal = isGoal; self.units = units
        _texts = State(initialValue: Dictionary(uniqueKeysWithValues: BodyMetric.allCases.compactMap { m in entry[m].map { (m, units.number(m, $0)) } }))
    }
    var filled: [BodyMetric] { BodyMetric.allCases.filter { !(texts[$0] ?? "").trimmingCharacters(in: .whitespaces).isEmpty } }
    var wrong: [BodyMetric] { filled.filter { units.parse($0, texts[$0]!) == nil } }

    var body: some View {
        let last = store.log.state()
        NavigationStack {
            Form {
                if !isGoal { DatePicker("Day", selection: $entry.date, in: ...Date(), displayedComponents: .date) }
                Section { field(.weight, last); field(.bodyFat, last) }
                Section { ForEach(BodyMetric.tape) { field($0, last) } } header: { Text("Tape measurements") } footer: {
                    Text(isGoal ? "Fill in only the numbers that you want to reach." : "Fill in only what you measured. The gray number is the last value.")
                }
            }
            .scrollDismissesKeyboard(.interactively)
            .navigationTitle(isGoal ? "Goal physique" : "Measurements").navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) { Button("Cancel") { dismiss() } }
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Save") { save() }.disabled(!wrong.isEmpty || (filled.isEmpty && !isGoal)).accessibilityIdentifier("body-save")
                }
            }
        }
        .tint(Palette.accent)
    }

    func field(_ m: BodyMetric, _ last: BodyEntry) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            HStack {
                Text(m.title)
                TextField(last[m].map { units.number(m, $0) } ?? "–", text: Binding(get: { texts[m] ?? "" }, set: { texts[m] = $0 }))
                    .keyboardType(.decimalPad).multilineTextAlignment(.trailing).accessibilityIdentifier("enter-\(m.rawValue)")
                Text(units.name(m)).foregroundStyle(.secondary)
            }
            if wrong.contains(m) { Text("This number cannot be correct.").font(.caption).foregroundStyle(Palette.red) }
            else if !isGoal, let how = m.how { Text(how).font(.caption).foregroundStyle(.secondary) }
        }
    }

    func save() {
        // A field that was not changed keeps its exact stored value (no rounding by the units).
        var e = entry; e.values = [:]
        for m in filled {
            if let old = entry[m], units.number(m, old) == texts[m] { e[m] = old } else { e[m] = units.parse(m, texts[m]!) }
        }
        store.change { if isGoal { $0.goal = e.values.isEmpty ? nil : e } else { $0.save(e) } }
        dismiss()
    }
}

struct BodyProfile: View {
    @EnvironmentObject var store: BodyStore
    @Environment(\.dismiss) private var dismiss
    @State private var height = ""
    var cm: Double? {
        Double(height.replacingOccurrences(of: ",", with: ".")).map(store.log.lengthUnit.toCm).flatMap { (100...230).contains($0) ? $0 : nil }
    }
    var body: some View {
        NavigationStack {
            Form {
                Picker("Length unit", selection: Binding(get: { store.log.lengthUnit }, set: { u in
                    let h = cm
                    store.change { $0.lengthUnit = u }
                    if let h { height = u.number(cm: h) }
                })) { ForEach(LengthUnit.allCases) { Text($0.rawValue).tag($0) } }
                Section {
                    LabeledContent("Height (\(store.log.lengthUnit.rawValue))") {
                        TextField("–", text: $height).keyboardType(.decimalPad).multilineTextAlignment(.trailing).accessibilityIdentifier("height-value")
                    }
                } footer: { if !height.isEmpty && cm == nil { Text("This height cannot be correct.").foregroundStyle(Palette.red) } }
                Section {
                    Picker("Formula and figure", selection: Binding(get: { store.log.sex }, set: { s in store.change { $0.sex = s } })) {
                        Text("Male").tag(BodySex.male); Text("Female").tag(BodySex.female)
                    }
                } footer: { Text("The tape estimate of body fat uses the US Navy formula. It can be wrong by 3 to 4 points or more.") }
            }
            .navigationTitle("Height and units").navigationBarTitleDisplayMode(.inline)
            .onAppear { if let h = store.log.heightCm { height = store.log.lengthUnit.number(cm: h) } }
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Done") { if let cm { store.change { $0.heightCm = cm } }; dismiss() }
                        .disabled(!height.isEmpty && cm == nil).accessibilityIdentifier("profile-done")
                }
            }
        }
        .tint(Palette.accent)
    }
}
