import HeatCore
import SwiftUI

private let accent = Color(red: 1.0, green: 0.42, blue: 0.16)

/// The picture of a move or an exercise (the same as on the iPhone).
struct WatchThumb: View {
    let id: String
    var size: CGFloat = 34
    var body: some View {
        if let image = UIImage(named: "\(id).jpg") {
            Image(uiImage: image).resizable().scaledToFill().frame(width: size, height: size)
                .clipShape(RoundedRectangle(cornerRadius: 7)).accessibilityHidden(true)
        }
    }
}

struct RoutineListView: View {
    @ObservedObject private var recorder = MobilityRecorder.shared
    var body: some View {
        List {
            if !recorder.log.training.routines.isEmpty {
                Section("Your routines") { ForEach(recorder.log.training.routines) { row($0) } }
            }
            Section("Routines") { ForEach(MobilityCatalog.routines) { row($0) } }
        }
        .navigationTitle("Mobility")
    }
    func row(_ r: MobilityRoutine) -> some View {
        NavigationLink { RoutineStartView(routine: r) { Task { await recorder.start(r) } } } label: {
            VStack(alignment: .leading, spacing: 1) {
                Text(r.name).font(.headline).lineLimit(2)
                Text(minutes(r)).font(.caption2).foregroundStyle(.secondary)
            }
        }
        .accessibilityIdentifier("routine-\(r.id)")
    }
}

private func minutes(_ r: MobilityRoutine) -> String {
    let n = r.steps.count
    return "\(n) move\(n == 1 ? "" : "s") · about \(max(1, Int((GuidedTimeline.make(r).totalSeconds / 60).rounded()))) min"
}

struct RoutineStartView: View {
    let routine: MobilityRoutine
    let start: () -> Void
    var body: some View {
        List {
            Button(action: start) { Label("Start", systemImage: "play.fill").font(.headline).foregroundStyle(.black).frame(maxWidth: .infinity, minHeight: 40) }
                .listRowBackground(Capsule().fill(accent)).accessibilityIdentifier("routine-start")
            Section(minutes(routine)) {
                ForEach(Array(routine.steps.enumerated()), id: \.offset) { _, s in
                    if let m = MobilityCatalog.move(s.moveID) {
                        HStack(spacing: 8) { WatchThumb(id: m.id); Text(m.name).font(.footnote) }
                    }
                }
            }
        }
        .navigationTitle(routine.name)
    }
}

/// The day of the training plan.
struct PlanWatchView: View {
    @ObservedObject private var recorder = MobilityRecorder.shared
    @ObservedObject private var strength = StrengthRecorder.shared
    var body: some View {
        if let p = recorder.log.training.plan {
            List {
                if let n = p.day.note { Text(n).font(.footnote) }
                if !p.day.strength.isEmpty {
                    Section {
                        Button { Task { await recorder.startPlanStrength() } } label: { Label("Start strength", systemImage: "dumbbell.fill").font(.headline) }
                            .accessibilityIdentifier("plan-strength")
                        ForEach(p.day.strength) { i in line(i, i.text(p.targets[i.ref], strength.log.unit)) }
                    }
                }
                if !p.day.mobility.isEmpty {
                    Section {
                        Button { Task { await recorder.startPlanMobility() } } label: { Label("Start mobility", systemImage: "figure.flexibility").font(.headline) }
                            .accessibilityIdentifier("plan-mobility")
                        ForEach(p.day.mobility) { i in line(i, i.dose) }
                    }
                }
            }
            .navigationTitle(p.day.name)
        } else { Text("Choose a plan in Heat on the iPhone.").font(.footnote) }
    }
    func line(_ i: PlanItem, _ text: String) -> some View {
        HStack(spacing: 8) {
            WatchThumb(id: i.ref)
            VStack(alignment: .leading, spacing: 1) {
                Text(i.name).font(.footnote).lineLimit(2)
                Text(text).font(.caption2).foregroundStyle(.secondary)
            }
        }
        .accessibilityElement(children: .combine)
    }
}

/// The open guided session: the move, the side, the clock, and one large button.
struct GuidedWatchView: View {
    @ObservedObject var recorder: MobilityRecorder
    @State private var askEnd = false
    /// The load on the screen, by move.
    @State private var loads: [String: MoveLoad] = [:]

    var body: some View {
        NavigationStack {
            ScrollView {
                if let r = recorder.run, r.finished == nil, let s = r.step, let m = r.move { page(r, s, m) } else { ProgressView("Saving…") }
            }
            .confirmationDialog("End this session?", isPresented: $askEnd, titleVisibility: .visible) {
                Button("End and save") { Task { await recorder.finish() } }
                Button("Discard", role: .destructive) { recorder.discard() }
                Button("Continue", role: .cancel) {}
            }
        }
    }

    func page(_ r: GuidedRun, _ s: TimelineStep, _ m: MobilityMove) -> some View {
        VStack(spacing: 6) {
            HStack {
                Text(heading(s)).font(.caption.weight(.semibold)).foregroundStyle(accent)
                Spacer()
                Label(recorder.heartRate > 0 ? "\(Int(recorder.heartRate))" : "––", systemImage: "heart.fill").font(.caption).foregroundStyle(.red)
            }
            HStack(spacing: 8) {
                WatchThumb(id: m.id, size: 44)
                VStack(alignment: .leading, spacing: 1) {
                    Text(m.name).font(.headline).lineLimit(2).minimumScaleFactor(0.7).accessibilityIdentifier("guided-move")
                    Text(place(s)).font(.caption2).foregroundStyle(.secondary)
                }
                Spacer(minLength: 0)
            }
            HStack(alignment: .firstTextBaseline, spacing: 4) {
                Text(s.kind == .work && s.reps != nil ? "\(m.loadKind == nil ? s.reps! : load(m).reps)" : "\(Int(r.left.rounded(.up)))")
                    .font(.system(size: 44, weight: .semibold, design: .rounded).monospacedDigit()).accessibilityIdentifier("guided-clock")
                Text(s.kind == .work && s.reps != nil ? "reps" : "s").font(.footnote).foregroundStyle(.secondary)
            }
            HStack(spacing: 6) {
                control("backward.fill", "Back") { recorder.go(-1) }.disabled(r.index == 0)
                if r.waits {
                    Button { recorder.complete(m.loadKind == nil ? nil : load(m)) } label: { Text("Done").font(.headline).frame(maxWidth: .infinity) }
                        .buttonStyle(.borderedProminent).tint(accent).foregroundStyle(.black).accessibilityIdentifier("guided-done")
                } else {
                    control(r.paused ? "play.fill" : "pause.fill", r.paused ? "Go on" : "Pause") { recorder.setPaused(!r.paused) }
                }
                control("forward.fill", "Skip") { recorder.go(1) }.accessibilityIdentifier("guided-skip")
            }
            if s.kind == .work, let kind = m.loadKind { loadRows(kind, m) }
            ProgressView(value: Double(r.index), total: Double(max(1, r.timeline.steps.count))).tint(accent)
            ForEach(m.steps, id: \.self) { Text($0).font(.footnote).frame(maxWidth: .infinity, alignment: .leading) }
            if let n = recorder.note { Text(n).font(.caption2).foregroundStyle(.secondary) }
            Button("End", role: .destructive) { askEnd = true }.accessibilityIdentifier("guided-end").padding(.top, 6)
        }
        .padding(.horizontal, 2)
    }

    func load(_ m: MobilityMove) -> MoveLoad { loads[m.id] ?? recorder.run?.loads[m.id] ?? recorder.log.goal(m) }

    @ViewBuilder func loadRows(_ kind: LoadKind, _ m: MobilityMove) -> some View {
        let unit = StrengthRecorder.shared.log.unit
        let value = Binding(get: { load(m) }, set: { loads[m.id] = $0 })
        if kind == .band {
            Picker("Band", selection: Binding(get: { value.wrappedValue.band ?? .none }, set: { value.wrappedValue.band = $0 })) {
                ForEach(BandLevel.allCases) { Text($0.title).tag($0) }
            }
            .pickerStyle(.navigationLink)
        } else {
            Stepper(value: Binding(get: { (unit.fromKg(value.wrappedValue.weightKg ?? 0) * 2).rounded() / 2 }, set: { value.wrappedValue.weightKg = unit.toKg($0) }), in: 0...300, step: m.loadStep(unit)) {
                Text((value.wrappedValue.weightKg ?? 0) > 0 ? "\(unit.number(kg: value.wrappedValue.weightKg!)) \(unit.rawValue)" : "Body weight").font(.footnote)
            }
        }
        Stepper(value: value.reps, in: 1...50) { Text("\(value.wrappedValue.reps) reps").font(.footnote) }
    }

    func control(_ symbol: String, _ name: String, _ action: @escaping () -> Void) -> some View {
        Button(action: action) { Image(systemName: symbol).frame(maxWidth: .infinity) }.accessibilityLabel(name)
    }
    func heading(_ s: TimelineStep) -> String {
        switch s.kind {
        case .work: return s.reps == nil ? "Hold or move" : "Repeat"
        case .switchSides: return "Change sides"
        case .restBetweenSets: return "Short rest"
        case .nextMove: return "Next move"
        }
    }
    func place(_ s: TimelineStep) -> String {
        [s.side.map { $0 == .left ? "Left side" : "Right side" }, s.sets > 1 ? "Set \(s.set) of \(s.sets)" : nil].compactMap { $0 }.joined(separator: " · ")
    }
}

/// The last page. The session is already saved; a knee note is optional.
struct MobilityDoneView: View {
    @ObservedObject var recorder: MobilityRecorder
    @State private var pain = 0
    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 8) {
                Label("Saved", systemImage: "checkmark.circle.fill").font(.headline).foregroundStyle(.green)
                if let s = recorder.done {
                    Text("\(s.items.count) move\(s.items.count == 1 ? "" : "s") in \(max(1, Int((s.duration / 60).rounded()))) min").accessibilityIdentifier("mobility-done")
                }
                Stepper(value: $pain, in: 0...10) { Text("Knee pain: \(pain)").font(.footnote) }
                Button("Save knee pain") { recorder.setPain(pain); recorder.done = nil }.accessibilityIdentifier("pain-save")
                Text(recorder.note ?? "0 is no pain and 10 is the worst pain.").font(.caption2).foregroundStyle(.secondary)
                Button("Close") { recorder.done = nil }.accessibilityIdentifier("mobility-close")
            }
        }
    }
}
