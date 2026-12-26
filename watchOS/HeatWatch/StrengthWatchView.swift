import HeatCore
import SwiftUI

private let accent = Color(red: 1.0, green: 0.42, blue: 0.16)

/// The open strength session: clock, heart rate, rest, and the exercises.
struct StrengthWatchView: View {
    @ObservedObject var recorder: StrengthRecorder
    @State private var path: [UUID] = []
    @State private var picking = false
    @State private var confirmEnd = false

    var body: some View {
        NavigationStack(path: $path) {
            List {
                if let d = recorder.log.draft {
                    TimelineView(.periodic(from: .now, by: 1)) { ctx in
                        HStack {
                            Text(clock(ctx.date.timeIntervalSince(d.start))).font(.title3.weight(.semibold).monospacedDigit()).foregroundStyle(accent)
                                .accessibilityIdentifier("strength-clock")
                            Spacer()
                            Label(recorder.heartRate > 0 ? "\(Int(recorder.heartRate))" : "––", systemImage: "heart.fill").font(.footnote).foregroundStyle(.red)
                        }
                    }
                    .listRowBackground(Color.clear)
                    RestRow(recorder: recorder)
                    ForEach(d.items) { item in
                        NavigationLink(value: item.id) {
                            VStack(alignment: .leading, spacing: 1) {
                                Text(ExerciseCatalog.exercise(item.exerciseID)?.name ?? item.exerciseID).font(.headline).lineLimit(2)
                                Text(item.sets.isEmpty ? "No sets yet" : "\(item.sets.count) set\(item.sets.count == 1 ? "" : "s")").font(.caption2).foregroundStyle(.secondary)
                            }
                        }
                        .accessibilityIdentifier("item-\(item.exerciseID)")
                    }
                    .onDelete { rows in recorder.change { log in rows.map { d.items[$0].id }.forEach { log.removeExercise($0) } } }
                    Button { picking = true } label: { Label("Add exercise", systemImage: "plus") }.accessibilityIdentifier("strength-add")
                    if d.items.isEmpty, let last = recorder.log.sessions.last {
                        Button {
                            recorder.change { log in last.items.forEach { log.addExercise($0.exerciseID) } }
                        } label: { Label("Same as last time", systemImage: "arrow.counterclockwise") }
                    }
                    if d.items.isEmpty {
                        ForEach(recorder.log.routines) { r in
                            Button {
                                recorder.change { log in r.exerciseIDs.forEach { log.addExercise($0) } }
                            } label: { Label(r.name, systemImage: "list.bullet") }
                            .accessibilityIdentifier("watch-routine")
                        }
                    }
                    if let n = recorder.note { Text(n).font(.caption2).foregroundStyle(.secondary) }
                    Button(role: .destructive) { confirmEnd = true } label: {
                        if recorder.saving { ProgressView() } else { Label("End", systemImage: "xmark") }
                    }
                    .disabled(recorder.saving).accessibilityIdentifier("strength-end")
                }
            }
            .navigationTitle("Strength")
            .navigationDestination(for: UUID.self) { SetEntryView(recorder: recorder, itemID: $0) }
            .sheet(isPresented: $picking) {
                WatchExercisePicker(recent: recorder.log.recentExerciseIDs) { id in
                    var item: UUID?
                    recorder.change { item = $0.addExercise(id) }
                    picking = false
                    if let item { path = [item] }
                }
            }
            .confirmationDialog("End this session?", isPresented: $confirmEnd, titleVisibility: .visible) {
                Button("End and save") { Task { await recorder.finish() } }
                Button("Discard", role: .destructive) { recorder.discard() }
                Button("Continue", role: .cancel) {}
            }
        }
    }

    func clock(_ t: TimeInterval) -> String {
        let s = max(0, Int(t))
        return s >= 3600 ? String(format: "%d:%02d:%02d", s / 3600, s / 60 % 60, s % 60) : String(format: "%d:%02d", s / 60, s % 60)
    }
}

/// The rest clock. A tap ends the rest.
struct RestRow: View {
    @ObservedObject var recorder: StrengthRecorder
    var body: some View {
        if recorder.rest.endsAt != nil {
            Button { recorder.stopRest() } label: {
                TimelineView(.periodic(from: .now, by: 1)) { ctx in
                    HStack { Label("Rest", systemImage: "timer"); Spacer(); Text(recorder.rest.text(now: ctx.date)).font(.title3.monospacedDigit()) }
                }
            }
            .tint(.teal).accessibilityLabel("Rest. Tap to stop").accessibilityIdentifier("strength-rest")
        }
    }
}

/// One exercise: the crown changes the chosen number; one tap logs the set.
struct SetEntryView: View {
    enum Field: Hashable { case weight, count }
    @ObservedObject var recorder: StrengthRecorder
    let itemID: UUID
    @State private var weight = 0.0          // in the user's unit
    @State private var count = 8.0           // repetitions, or seconds for timed exercises
    @State private var warmup = false
    @State private var ready = false
    @FocusState private var field: Field?

    var item: LoggedExercise? { recorder.log.draft?.items.first { $0.id == itemID } }

    var body: some View {
        if let item, let ex = ExerciseCatalog.exercise(item.exerciseID) {
            let unit = recorder.log.unit, timed = ex.measure == .timed
            ScrollView {
                VStack(spacing: 6) {
                    HStack(spacing: 6) {
                        tile(unit.fmt(weight), ex.measure == .assistedReps ? "\(unit.rawValue) help" : unit.rawValue, .weight)
                            .focusable().focused($field, equals: .weight)
                            .digitalCrownRotation($weight, from: 0, through: unit == .lb ? 1000 : 450, by: unit == .lb ? 2.5 : 1.25, sensitivity: .low)
                            .accessibilityIdentifier("tile-weight")
                        tile("\(Int(count))", timed ? "seconds" : "reps", .count)
                            .focusable().focused($field, equals: .count)
                            .digitalCrownRotation($count, from: 1, through: timed ? 600 : 100, by: timed ? 5 : 1, sensitivity: .low)
                            .accessibilityIdentifier("tile-count")
                    }
                    HStack(spacing: 6) {
                        step("minus", -1, unit, timed); step("plus", 1, unit, timed)
                    }
                    Button {
                        recorder.logSet(SetEntry(reps: timed ? 0 : Int(count), weightKg: weight > 0 ? unit.toKg(weight) : nil,
                                                 seconds: timed ? count : nil, warmup: warmup, at: Date()), to: itemID, exercise: ex)
                        fill()
                    } label: { Text("Log set \(item.sets.count + 1)").font(.headline).frame(maxWidth: .infinity) }
                        .buttonStyle(.borderedProminent).tint(accent).foregroundStyle(.black).accessibilityIdentifier("log-set")
                    RestRow(recorder: recorder)
                    if let p = planned {
                        Text("Plan: " + p.item.text(p.target, unit)).font(.caption.weight(.semibold)).frame(maxWidth: .infinity, alignment: .leading)
                            .accessibilityIdentifier("plan-line")
                    }
                    Toggle("Warm-up", isOn: $warmup).font(.footnote)
                    if let last = recorder.log.lastTime(ex.id, before: recorder.log.draft?.start ?? Date()) {
                        Text("Last time: " + last.workSets.prefix(5).map { unit.setText($0, measure: ex.measure) }.joined(separator: ", "))
                            .font(.caption2).foregroundStyle(.secondary).frame(maxWidth: .infinity, alignment: .leading)
                    }
                    ForEach(Array(item.sets.enumerated()), id: \.element.id) { n, s in
                        HStack {
                            Text("\(n + 1). " + unit.setText(s, measure: ex.measure) + (s.warmup ? " (warm-up)" : "")).font(.footnote)
                                .accessibilityIdentifier("set-\(n + 1)")
                            Spacer()
                            if n == item.sets.count - 1 {
                                Button { recorder.change { $0.removeSet(s.id, in: itemID) } } label: { Image(systemName: "arrow.uturn.backward") }
                                    .buttonStyle(.plain).foregroundStyle(.secondary).accessibilityLabel("Remove set \(n + 1)")
                            }
                        }
                    }
                }
                .padding(.horizontal, 2)
            }
            .navigationTitle(ex.name)
            .onAppear { if !ready { ready = true; fill(); field = ex.measure == .weightReps ? .weight : .count } }
        }
    }

    var planned: (item: PlanItem, target: PlanTarget?)? {
        item.flatMap { MobilityRecorder.shared.log.planned($0.exerciseID, session: recorder.log.draft?.id) }
    }

    /// The numbers of the plan, of the set before, or of the last time.
    func fill() {
        let plan = planned.flatMap { $0.item.nextSet($0.target, logged: item?.sets ?? []) }
        guard let s = plan ?? recorder.log.suggestion(for: itemID) else { return }
        weight = s.weightKg.map { (recorder.log.unit.fromKg($0) * 4).rounded() / 4 } ?? 0
        count = s.seconds ?? Double(max(1, s.reps))
        warmup = s.warmup
    }

    func tile(_ value: String, _ name: String, _ f: Field) -> some View {
        VStack(spacing: 0) {
            Text(value).font(.system(.title2, design: .rounded).weight(.semibold).monospacedDigit()).lineLimit(1).minimumScaleFactor(0.6)
            Text(name).font(.caption2).foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity, minHeight: 46)
        .background(RoundedRectangle(cornerRadius: 10).fill(.gray.opacity(0.22)))
        .overlay(RoundedRectangle(cornerRadius: 10).stroke(field == f ? accent : .clear, lineWidth: 2))
        .contentShape(Rectangle()).onTapGesture { field = f }
        .accessibilityElement(children: .combine)
    }

    /// − and + change the chosen number, for use without the crown.
    func step(_ symbol: String, _ sign: Double, _ unit: WeightUnit, _ timed: Bool) -> some View {
        Button {
            if field == .weight { weight = max(0, weight + sign * unit.step) } else { count = max(1, count + sign * (timed ? 5 : 1)) }
        } label: { Image(systemName: symbol).frame(maxWidth: .infinity) }
            .controlSize(.small).accessibilityLabel(sign > 0 ? "More" : "Less").accessibilityIdentifier(symbol)
    }
}

private extension WeightUnit {
    func fmt(_ v: Double) -> String { v == v.rounded() ? String(Int(v)) : String(format: "%.1f", v) }
}

struct WatchExercisePicker: View {
    let recent: [String]
    let pick: (String) -> Void
    var body: some View {
        NavigationStack {
            List {
                let last = recent.prefix(8).compactMap { ExerciseCatalog.exercise($0) }
                if !last.isEmpty { Section("Recent") { ForEach(last) { row($0) } } }
                Section("All exercises") {
                    ForEach(ExerciseGroup.allCases) { g in
                        NavigationLink(g.title) { List(ExerciseCatalog.exercises(in: g)) { row($0) }.navigationTitle(g.title) }
                            .accessibilityIdentifier("group-\(g.rawValue)")
                    }
                }
            }
            .navigationTitle("Exercise")
        }
    }
    func row(_ e: Exercise) -> some View { Button(e.name) { pick(e.id) }.accessibilityIdentifier("pick-\(e.id)") }
}
