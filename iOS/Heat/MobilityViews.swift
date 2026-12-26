import Charts
import HeatCore
import SwiftUI
import UIKit

// The Mobility tab: routines with a guided timer, the user's rehab list, stretches by body area, and progress.

struct RoutineRef: Hashable { let id: String }
struct MoveRef: Hashable { let id: String }
enum MobilityPage: Hashable { case moves, progress, rehab }

struct MobilityTab: View {
    @EnvironmentObject var store: MobilityStore
    @State private var editing: MobilityRoutine?
    @State private var resumed: GuidedDraft?

    func routineRow(_ r: MobilityRoutine) -> some View {
        NavigationLink(value: RoutineRef(id: r.id)) {
            HStack(spacing: 12) {
                ExerciseThumb(id: r.steps.first?.moveID ?? "", symbol: "figure.flexibility")
                TitleRow(title: r.name, detail: "\(plural(r.steps.count, "move")) · about \(Int((GuidedTimeline.make(r).totalSeconds / 60).rounded(.up))) min")
            }
        }
        .accessibilityIdentifier("routine-\(r.id)")
    }

    var body: some View {
        NavigationStack {
            List {
                if let d = store.log.draft, resumed == nil {
                    Section {
                        MainButton(title: "Continue \(d.routine.name)", symbol: "play.fill", detail: "Stopped: \(shortDate(d.savedAt))") { resumed = d }
                        .accessibilityIdentifier("mobility-continue")
                        .swipeActions { Button("Discard", role: .destructive) { store.change { $0.draft = nil } } }
                    }
                }
                PlanSection()
                Section {
                    NavigationLink(value: MobilityPage.moves) { Label("Moves and stretches", systemImage: "figure.flexibility") }
                        .accessibilityIdentifier("moves")
                    NavigationLink(value: MobilityPage.rehab) { Label("My rehab", systemImage: "cross.case") }
                        .accessibilityIdentifier("rehab")
                    NavigationLink(value: MobilityPage.progress) { Label("Progress and measurements", systemImage: "chart.line.uptrend.xyaxis") }
                        .accessibilityIdentifier("mobility-progress")
                    PlansLink()
                }
                ForEach(MobilityCatalog.routineGroups, id: \.title) { g in
                    Section(g.title) { ForEach(g.routines) { routineRow($0) } }
                }
                Section("My routines") {
                    ForEach(store.log.routines) { routineRow($0) }
                    Button { editing = MobilityRoutine(name: "", steps: []) } label: { Label("Make a routine", systemImage: "plus") }
                        .accessibilityIdentifier("routine-new")
                }
                if let n = store.note { Section { Text(n).font(.footnote).foregroundStyle(.secondary) } }
                Section("Sessions") {
                    if store.log.sessions.isEmpty { Text("No sessions yet.").foregroundStyle(.secondary) }
                    ForEach(store.log.sessions.reversed()) { s in
                        VStack(alignment: .leading, spacing: 2) {
                            Text(s.routineName ?? "Mobility").font(.headline)
                            Text("\(shortDate(s.start)) · \(clock(s.duration))"
                                 + (s.kneePain.map { " · knee pain \($0)" } ?? "") + (s.workoutID == nil ? " · not in Apple Health" : ""))
                                .font(.subheadline).foregroundStyle(.secondary)
                            if let note = s.note, !note.isEmpty { Text(note).font(.subheadline) }
                        }
                        .accessibilityElement(children: .combine)
                        .accessibilityIdentifier("mobility-row")
                        .swipeActions { Button("Delete", role: .destructive) { Task { await store.delete(s) } } }
                    }
                }
            }
            .navigationTitle("Mobility")
            .navigationDestination(for: RoutineRef.self) { RoutinePage(id: $0.id) }
            .planPages()
            .navigationDestination(for: MoveRef.self) { ref in if let m = MobilityCatalog.move(ref.id) { MovePage(move: m) } }
            .navigationDestination(for: MobilityPage.self) { page in
                switch page {
                case .moves: MoveLibrary()
                case .progress: MobilityProgress()
                case .rehab: RehabPage()
                }
            }
            .sheet(item: $editing) { RoutineEditor(routine: $0) }
            .fullScreenCover(isPresented: Binding(get: { resumed != nil }, set: { if !$0 { resumed = nil } })) {
                if let d = resumed { GuidedSession(routine: d.routine, draft: d) }
            }
        }
    }
}

struct RoutinePage: View {
    @EnvironmentObject var store: MobilityStore
    @Environment(\.dismiss) private var dismiss
    let id: String
    @State private var running = false
    @State private var editing: MobilityRoutine?

    var body: some View {
        if let r = store.log.routine(id) {
            let own = MobilityCatalog.routine(id) == nil
            List {
                if !r.summary.isEmpty { Section { Text(r.summary) } }
                Section {
                    MainButton(title: "Start", symbol: "play.fill") { running = true }
                        .disabled(r.steps.isEmpty).accessibilityIdentifier("routine-start")
                }
                Section("Moves") {
                    ForEach(Array(r.steps.enumerated()), id: \.offset) { _, step in
                        if let m = MobilityCatalog.move(step.moveID) {
                            NavigationLink(value: MoveRef(id: m.id)) { MoveRow(move: m, dose: dose(m, step)) }
                        }
                    }
                }
            }
            .navigationTitle(r.name).navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Menu {
                        Button(own ? "Change" : "Make my own copy") {
                            editing = own ? r : MobilityRoutine(name: r.name + " (mine)", summary: r.summary, steps: r.steps)
                        }
                        if own { Button("Delete", role: .destructive) { store.change { $0.deleteRoutine(id) }; dismiss() } }
                    } label: { Image(systemName: "ellipsis.circle") }.accessibilityLabel("More")
                }
            }
            .sheet(item: $editing) { RoutineEditor(routine: $0) }
            .fullScreenCover(isPresented: $running) { GuidedSession(routine: r) }
        }
    }
}

/// "30 s each side × 2", with the routine's own values.
func dose(_ m: MobilityMove, _ step: RoutineStep) -> String {
    var x = m
    if let s = step.seconds { x.seconds = s; x.reps = nil } else if let r = step.reps { x.reps = r; x.seconds = nil }
    if let n = step.sets { x.sets = n }
    return x.doseText
}

struct MoveRow: View {
    let move: MobilityMove
    var dose: String?
    var body: some View {
        HStack(spacing: 12) {
            ExerciseThumb(id: move.id, symbol: "figure.flexibility")
            VStack(alignment: .leading, spacing: 2) {
                Text(move.name)
                Text(dose ?? move.areas.map(\.title).joined(separator: ", ")).font(.caption).foregroundStyle(.secondary)
                MuscleLine(main: move.stretched, other: move.worked)
            }
        }
    }
}

/// All moves by body area, hips and ankles first.
struct MoveLibrary: View {
    var body: some View {
        MoveList { m in
            NavigationLink(value: MoveRef(id: m.id)) { MoveRow(move: m, dose: m.doseText) }.accessibilityIdentifier("move-\(m.id)")
        }
        .navigationTitle("Moves").navigationBarTitleDisplayMode(.inline)
    }
}

/// The moves by body area with search and filters, for the library and for a routine.
struct MoveList<Row: View>: View {
    @State private var search = ""
    @State private var tag: MoveTag?
    @State private var area: BodyArea?
    @State private var muscle: Muscle?
    @ViewBuilder let row: (MobilityMove) -> Row
    var body: some View {
        List {
            let found = MobilityCatalog.find(search, area: area, tag: tag, muscle: muscle)
            MoveFilters(tag: $tag, area: $area, muscle: $muscle)
            if found.isEmpty { Text("No move fits these filters.").foregroundStyle(.secondary) }
            ForEach(area.map { [$0] } ?? BodyArea.allCases) { a in
                let moves = found.filter { $0.areas.contains(a) }
                if !moves.isEmpty { Section(a.title) { ForEach(moves) { row($0) } } }
            }
        }
        .listSectionSpacing(.compact).contentMargins(.top, 4, for: .scrollContent)
        .searchable(text: $search, placement: .navigationBarDrawer(displayMode: .always), prompt: "Move, muscle or type")
    }
}

struct MovePage: View {
    @EnvironmentObject var store: MobilityStore
    @EnvironmentObject var strength: StrengthStore
    let move: MobilityMove
    var body: some View {
        List {
            if FigurePanel.has(move.id) {
                Section {
                    FigurePanel(id: move.id, name: move.name, primary: move.stretched, secondary: move.worked, oneSide: move.perSide).listRowInsets(EdgeInsets())
                } footer: { Text(move.stretched.isEmpty ? "Orange: the muscles that work." : "Red: the muscles that stretch. Orange: the muscles that work.") }
            }
            Section {
                if PlanMaker.hardOnKnee.contains(move.id) { Label(PlanMaker.kneeWarning, systemImage: "exclamationmark.triangle").foregroundStyle(.primary, .orange).accessibilityIdentifier("knee-warning") }
                LabeledContent("How much", value: move.doseText)
                LabeledContent("When", value: move.timing.title)
                LabeledContent("Area", value: move.areas.map(\.title).joined(separator: ", "))
                if !move.stretched.isEmpty { LabeledContent("Stretches", value: move.stretched.map(\.title).joined(separator: ", ")) }
                if !move.worked.isEmpty { LabeledContent("Works", value: move.worked.map(\.title).joined(separator: ", ")) }
            }
            if move.tags.contains(.goata) { Section("About GOATA") { Text(GoataNote.text).font(.footnote) } }
            if !move.tags.isEmpty {
                Section("Type") { ForEach(move.tags) { Text($0.title) } }.accessibilityIdentifier("move-type")
            }
            if let g = store.log.goal(move) {
                let past = store.log.loads(move.id).suffix(6)
                Section {
                    LabeledContent("Next time", value: g.load.text(strength.log.unit)).accessibilityIdentifier("load-goal")
                    ForEach(past.reversed()) { p in
                        LabeledContent(p.date.formatted(date: .abbreviated, time: .omitted), value: p.load.text(strength.log.unit)).foregroundStyle(.secondary)
                    }
                } header: { Text("Progress") } footer: { Text(g.reason) }
            }
            Section("Steps") {
                ForEach(Array(move.steps.enumerated()), id: \.offset) { n, text in
                    HStack(alignment: .firstTextBaseline, spacing: 10) {
                        Text("\(n + 1)").font(.headline).foregroundStyle(Palette.accent).frame(width: 18)
                        Text(text)
                    }
                }
            }
            Section("Common mistakes") { ForEach(move.mistakes, id: \.self) { Label($0, systemImage: "xmark.circle").foregroundStyle(.primary, .red) } }
            Section("Tips") { ForEach(move.tips, id: \.self) { Label($0, systemImage: "lightbulb").foregroundStyle(.primary, .orange) } }
            AthletesSection(id: move.id)
        }
        .navigationTitle(move.name).navigationBarTitleDisplayMode(.inline)
        .accessibilityIdentifier("move-page")
    }
}

struct RoutineEditor: View {
    @EnvironmentObject var store: MobilityStore
    @Environment(\.dismiss) private var dismiss
    @State var routine: MobilityRoutine
    @State private var picking = false

    var body: some View {
        NavigationStack {
            List {
                Section { TextField("Name", text: $routine.name).accessibilityIdentifier("routine-name") }
                Section {
                    ForEach(Array(routine.steps.enumerated()), id: \.offset) { i, step in
                        if let m = MobilityCatalog.move(step.moveID) {
                            VStack(alignment: .leading) {
                                Text(m.name)
                                if m.seconds != nil {
                                    Stepper(dose(m, step), value: Binding(get: { step.seconds ?? m.seconds! }, set: { routine.steps[i].seconds = $0 }), in: 5...300, step: 5)
                                } else {
                                    Stepper(dose(m, step), value: Binding(get: { step.reps ?? m.reps ?? 1 }, set: { routine.steps[i].reps = $0 }), in: 1...50)
                                }
                                Stepper("Sets: \(step.sets ?? m.sets)", value: Binding(get: { step.sets ?? m.sets }, set: { routine.steps[i].sets = $0 }), in: 1...6)
                            }
                            .font(.subheadline)
                        }
                    }
                    .onDelete { routine.steps.remove(atOffsets: $0) }
                    .onMove { routine.steps.move(fromOffsets: $0, toOffset: $1) }
                    Button { picking = true } label: { Label("Add a move", systemImage: "plus") }.accessibilityIdentifier("add-move")
                } header: { Text("Moves") } footer: {
                    Text("About \(Int((GuidedTimeline.make(routine).totalSeconds / 60).rounded(.up))) minutes.")
                }
            }
            .navigationTitle("Routine").navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) { Button("Cancel") { dismiss() } }
                ToolbarItem(placement: .topBarTrailing) { EditButton() }          // change the order
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Save") { store.change { $0.save(routine) }; dismiss() }
                        .disabled(routine.name.trimmingCharacters(in: .whitespaces).isEmpty || routine.steps.isEmpty)
                        .accessibilityIdentifier("routine-save")
                }
            }
            .sheet(isPresented: $picking) {
                NavigationStack {
                    MoveList { m in
                        Button { routine.steps.append(RoutineStep(m.id)); picking = false } label: { MoveRow(move: m, dose: m.doseText) }
                            .tint(.primary).accessibilityIdentifier("pick-\(m.id)")
                    }
                    .navigationTitle("Add a move").navigationBarTitleDisplayMode(.inline)
                    .toolbar { ToolbarItem(placement: .topBarTrailing) { Button("Cancel") { picking = false } } }
                }
            }
        }
        .tint(Palette.accent)
    }
}

/// One move at a time with a timer. Holds and pauses go on by themselves, also when the phone is locked; repetitions wait for a tap.
/// The place is saved after each step.
struct GuidedSession: View {
    @EnvironmentObject var store: MobilityStore
    @EnvironmentObject var strength: StrengthStore
    /// The loads of the finished sets, and the one on the screen, by move.
    @State private var loads: [String: MoveLoad]
    @State private var now: [String: MoveLoad] = [:]
    @Environment(\.dismiss) private var dismiss
    let routine: MobilityRoutine
    private let timeline: GuidedTimeline
    private var steps: [TimelineStep] { timeline.steps }
    @Environment(\.scenePhase) private var phase
    @State private var index = 0
    @State private var left: Double
    @State private var paused = false
    @State private var start: Date
    @State private var lastTick = Date()
    /// Indexes of the finished steps. A step that is repeated after Back counts one time.
    @State private var ended: Set<Int> = []
    @State private var finished: Date?
    @State private var askEnd = false
    @State private var recordPain = false
    @State private var pain = 0.0
    @State private var note = ""
    private let tick = Timer.publish(every: 0.2, on: .main, in: .common).autoconnect()

    /// Debug builds: `-mobility-fast` runs the clock 20 times faster (UI test).
    static let speed: Double = {
        #if DEBUG
        return ProcessInfo.processInfo.arguments.contains("-mobility-fast") ? 20 : 1
        #else
        return 1
        #endif
    }()

    init(routine: MobilityRoutine, draft: GuidedDraft? = nil) {
        self.routine = routine
        let t = GuidedTimeline.make(routine), i = draft?.index ?? 0
        timeline = t
        _index = State(initialValue: i)
        _left = State(initialValue: i < t.steps.count ? t.steps[i].seconds : 0)
        _ended = State(initialValue: Set(draft?.done ?? []))
        _loads = State(initialValue: draft?.loads ?? [:])
        let over = i >= t.steps.count ? draft?.savedAt : nil              // only the last page was open
        _finished = State(initialValue: over)
        _start = State(initialValue: (over ?? Date()).addingTimeInterval(-(draft?.elapsed ?? 0)))
    }

    var done: [MobilityDoneItem] {
        timeline.items(done: ended).map { var i = $0; i.load = loads[i.moveID]; return i }
    }
    func load(_ m: MobilityMove) -> MoveLoad { now[m.id] ?? loads[m.id] ?? store.log.goal(m)?.load ?? MoveLoad(reps: m.reps ?? 10) }

    var step: TimelineStep? { index < steps.count ? steps[index] : nil }
    var move: MobilityMove? { step.flatMap { MobilityCatalog.move($0.moveID) } }
    /// Repetitions go at the user's speed.
    var waits: Bool { step.map(GuidedTimeline.waits) ?? false }

    var body: some View {
        NavigationStack {
            Group { if finished != nil { finishPage } else if let step, let move { stepPage(step, move) } }
                .toolbar {
                    if finished == nil {
                        ToolbarItem(placement: .topBarLeading) { Button("End") { askEnd = true }.accessibilityIdentifier("guided-end") }
                    }
                }
                .confirmationDialog("End this session?", isPresented: $askEnd, titleVisibility: .visible) {
                    Button("End and save") { finish() }
                    Button("Discard", role: .destructive) { close() }
                    Button("Continue", role: .cancel) {}
                }
        }
        .tint(Palette.accent)
        .onReceive(tick) { now in advance(now) }
        .onAppear { UIApplication.shared.isIdleTimerDisabled = true; lastTick = Date() }
        .task { if !steps.allSatisfy(GuidedTimeline.waits) { await Signal.ask() } }
        .onChange(of: phase) { _, now in
            if now == .background { planSignals() } else if now == .active { Signal.cancel("hold") }
        }
        .onDisappear { UIApplication.shared.isIdleTimerDisabled = false; Signal.cancel("hold") }
    }

    func stepPage(_ s: TimelineStep, _ m: MobilityMove) -> some View {
        VStack(spacing: 18) {
            ProgressView(value: Double(index), total: Double(max(1, steps.count)))
            Text(heading(s)).font(.headline).foregroundStyle(.secondary)
            Text(m.name).font(.title.weight(.bold)).multilineTextAlignment(.center).accessibilityIdentifier("guided-move")
            Text([s.side.map { $0 == .left ? "Left side" : "Right side" }, s.sets > 1 ? "Set \(s.set) of \(s.sets)" : nil].compactMap { $0 }.joined(separator: " · "))
                .font(.title3).foregroundStyle(Palette.accent).frame(minHeight: 28)
            if FigurePanel.has(m.id) {
                FigurePanel(id: m.id, name: m.name, primary: m.stretched, secondary: m.worked, mirrored: s.side == .right, oneSide: m.perSide, compact: true)
                    .id(m.id + (s.side?.rawValue ?? "")).clipShape(RoundedRectangle(cornerRadius: 14))
            }
            if let r = s.reps, s.kind == .work {
                Text("\(m.loadKind == nil ? r : load(m).reps)").font(.system(size: FigurePanel.has(m.id) ? 52 : 88, weight: .bold, design: .rounded))
                Text("repetitions").foregroundStyle(.secondary)
                if let kind = m.loadKind {
                    LoadRow(kind: kind, unit: strength.log.unit, step: m.loadStep(strength.log.unit), load: Binding(get: { load(m) }, set: { now[m.id] = $0 }), reason: store.log.goal(m)?.reason)
                }
            } else {
                Text("\(Int(left.rounded(.up)))").font(.system(size: FigurePanel.has(m.id) ? 52 : 88, weight: .bold, design: .rounded).monospacedDigit())
                    .contentTransition(.numericText()).accessibilityIdentifier("guided-clock")
                Text("seconds").foregroundStyle(.secondary)
            }
            ScrollView {
                VStack(alignment: .leading, spacing: 8) {
                    ForEach(m.steps, id: \.self) { Text($0).frame(maxWidth: .infinity, alignment: .leading) }
                }
            }
            HStack(spacing: 28) {
                Button { go(max(0, index - 1)) } label: { Image(systemName: "backward.fill") }.accessibilityLabel("Back").disabled(index == 0)
                if waits {
                    Button("Done") { complete() }.buttonStyle(.borderedProminent).tint(Palette.accentFill).controlSize(.large).accessibilityIdentifier("guided-done")
                } else {
                    Button { paused.toggle(); lastTick = Date() } label: { Image(systemName: paused ? "play.fill" : "pause.fill") }
                        .accessibilityLabel(paused ? "Go on" : "Pause").accessibilityIdentifier("guided-pause")
                }
                Button { go(index + 1) } label: { Image(systemName: "forward.fill") }.accessibilityLabel("Skip").accessibilityIdentifier("guided-skip")
            }
            .font(.title)
        }
        .padding()
        .navigationTitle(routine.name).navigationBarTitleDisplayMode(.inline)
    }

    func heading(_ s: TimelineStep) -> String {
        switch s.kind {
        case .work: return s.reps == nil ? "Hold or move" : "Repeat"
        case .switchSides: return "Change sides"
        case .restBetweenSets: return "Short rest"
        case .nextMove: return "Next move"
        }
    }

    var finishPage: some View {
        Form {
            Section { Text(done.isEmpty ? "No moves were done, so there is nothing to save." : "\(plural(done.count, "move")) in \(clock((finished ?? Date()).timeIntervalSince(start)))").font(.headline) }
            Section {
                Toggle("Record knee pain", isOn: $recordPain).accessibilityIdentifier("pain-on")
                if recordPain {
                    LabeledContent("Pain", value: "\(Int(pain)) of 10")
                    Slider(value: $pain, in: 0...10, step: 1).accessibilityIdentifier("pain-slider")
                }
                TextField("Note (optional)", text: $note, axis: .vertical).accessibilityIdentifier("mobility-note")
            } header: { Text("Knee note") } footer: { Text("0 is no pain and 10 is the worst pain. You can show the trend to your clinician.") }
            Section {
                if !done.isEmpty {
                    Button("Save") {
                        let s = MobilitySession(start: start, end: finished ?? Date(), routineID: routine.id, routineName: routine.name, items: done,
                                                kneePain: recordPain ? Int(pain) : nil, note: note.isEmpty ? nil : note)
                        Task { await store.add(s) }
                        close()
                    }
                    .font(.headline).accessibilityIdentifier("mobility-save")
                }
                Button(done.isEmpty ? "Close" : "Discard", role: done.isEmpty ? nil : .destructive) { close() }
            }
        }
        .navigationTitle("Finished").navigationBarTitleDisplayMode(.inline)
    }

    /// A long time since the last tick means that the phone was locked: the clock then goes through all steps of that time.
    func advance(_ now: Date) {
        let before = lastTick, dt = now.timeIntervalSince(lastTick); lastTick = now
        guard finished == nil, !paused, !askEnd, !waits, step != nil, dt > 0 else { return }
        let toEnd = timeline.signals(index: index, left: left, limit: .max).last?.seconds ?? 0
        let r = timeline.advance(index: index, left: left, by: dt * Self.speed)
        left = r.left
        guard !r.ended.isEmpty else { return }
        ended.formUnion(r.ended); index = r.index
        if phase == .active { Signal.now() }
        if index >= steps.count { finish(at: before.addingTimeInterval(toEnd / Self.speed)) } else { save() }
    }

    /// The user did the repetitions.
    func complete() {
        if let m = move, m.loadKind != nil {
            var l = load(m)
            now[m.id] = l
            if let old = loads[m.id] { l.reps = min(l.reps, old.reps) }          // the weakest set counts
            loads[m.id] = l
        }
        ended.insert(index)
        Signal.now()
        go(index + 1)
    }

    func go(_ to: Int) {
        index = to
        guard to < steps.count else { finish(); return }
        left = steps[to].seconds
        save()
    }

    /// The place, for the case that iOS stops the app.
    func save(at now: Date = Date()) {
        guard !ended.isEmpty else { return }
        let d = GuidedDraft(routine: routine, elapsed: now.timeIntervalSince(start), savedAt: now, index: finished == nil ? index : steps.count, done: ended.sorted(), loads: loads.isEmpty ? nil : loads)
        store.change { $0.draft = d }
    }

    func planSignals() {
        guard finished == nil, !paused, !askEnd, !waits, step != nil else { return }
        Signal.plan("hold", timeline.signals(index: index, left: left).map { s in
            guard let n = s.next else { return (s.seconds, "Finished", routine.name) }
            let name = MobilityCatalog.move(n.moveID)?.name ?? ""
            let side = n.side.map { $0 == .left ? ", left side" : ", right side" } ?? ""
            return (s.seconds, heading(n), name + side)
        })
    }

    func close() { store.change { $0.draft = nil }; dismiss() }

    func finish(at time: Date = Date()) { finished = time; save(at: time) }
}

/// The exercises that the user's physiotherapist or doctor gave. The app does not choose them.
struct RehabPage: View {
    @EnvironmentObject var store: MobilityStore
    @State private var editing: RehabItem?
    var body: some View {
        List {
            Section {
                ForEach(store.log.rehab.filter(\.active)) { item in
                    let n = store.log.rehabTimesThisWeek(item.id, now: Date())
                    HStack {
                        VStack(alignment: .leading, spacing: 2) {
                            Text(item.name).font(.headline)
                            Text("\(plural(item.sets, "set")) · " + (item.holdSeconds.map { "hold \($0) s" } ?? "\(item.reps ?? 10) repetitions") + " · \(n) of \(item.timesPerWeek) this week")
                                .font(.subheadline).foregroundStyle(.secondary)
                            if !item.note.isEmpty { Text(item.note).font(.footnote) }
                        }
                        Spacer()
                        Button { store.change { $0.markRehabDone(item.id, at: Date()) } } label: {
                            Image(systemName: n >= item.timesPerWeek ? "checkmark.circle.fill" : "checkmark.circle").font(.title2)
                        }
                        .buttonStyle(.borderless).accessibilityLabel("Done now: \(item.name)").accessibilityIdentifier("rehab-done")
                    }
                    .swipeActions {
                        Button("Stop") { store.change { log in if let i = log.rehab.firstIndex(where: { $0.id == item.id }) { log.rehab[i].active = false } } }
                        Button("Change") { editing = item }.tint(.blue)
                    }
                }
                Button { editing = RehabItem(name: "", sets: 3, reps: 10) } label: { Label("Add an exercise", systemImage: "plus") }
                    .accessibilityIdentifier("rehab-add")
            } footer: {
                Text("Write here only the exercises that your physiotherapist or doctor gave you. Heat does not choose exercises for an injury and does not diagnose.")
            }
        }
        .navigationTitle("My rehab").navigationBarTitleDisplayMode(.inline)
        .sheet(item: $editing) { RehabEditor(item: $0) }
    }
}

struct RehabEditor: View {
    @EnvironmentObject var store: MobilityStore
    @Environment(\.dismiss) private var dismiss
    @State var item: RehabItem
    var body: some View {
        NavigationStack {
            Form {
                TextField("Name", text: $item.name).accessibilityIdentifier("rehab-name")
                Stepper("Sets: \(item.sets)", value: $item.sets, in: 1...10)
                Toggle("Hold for time", isOn: Binding(get: { item.holdSeconds != nil }, set: { item.holdSeconds = $0 ? 30 : nil; item.reps = $0 ? nil : 10 }))
                if let h = item.holdSeconds { Stepper("Hold: \(h) s", value: Binding(get: { h }, set: { item.holdSeconds = $0 }), in: 5...300, step: 5) }
                else { Stepper("Repetitions: \(item.reps ?? 10)", value: Binding(get: { item.reps ?? 10 }, set: { item.reps = $0 }), in: 1...100) }
                Stepper("Times a week: \(item.timesPerWeek)", value: $item.timesPerWeek, in: 1...21)
                TextField("Note from your clinician", text: $item.note, axis: .vertical)
            }
            .navigationTitle("Rehab exercise").navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) { Button("Cancel") { dismiss() } }
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Save") {
                        store.change { log in
                            if let i = log.rehab.firstIndex(where: { $0.id == item.id }) { log.rehab[i] = item } else { log.rehab.append(item) }
                        }
                        dismiss()
                    }
                    .disabled(item.name.trimmingCharacters(in: .whitespaces).isEmpty).accessibilityIdentifier("rehab-save")
                }
            }
        }
        .tint(Palette.accent)
    }
}

struct MobilityProgress: View {
    @EnvironmentObject var store: MobilityStore
    @State private var adding: MeasureKind?
    var body: some View {
        let now = Date(), month = now.addingTimeInterval(-28 * 86_400)
        List {
            Section("Days each week") {
                Chart(store.log.daysPerWeek(weeks: 8, now: now), id: \.weekStart) {
                    BarMark(x: .value("Week", $0.weekStart, unit: .weekOfYear), y: .value("Days", $0.days)).foregroundStyle(.teal)
                }
                .chartYScale(domain: 0...7).frame(height: 140).padding(.vertical, 6)
            }
            let areas = store.log.minutesPerArea(from: month, to: now.addingTimeInterval(1)).sorted { $0.value > $1.value }
            Section("Minutes for each body area, last 4 weeks") {
                if areas.isEmpty { Text("No sessions in the last 4 weeks.").foregroundStyle(.secondary) }
                ForEach(areas, id: \.key) { LabeledContent($0.key.title, value: "\(Int($0.value.rounded(.up))) min") }
            }
            let pain = store.log.painTrend()
            if !pain.isEmpty {
                Section("Knee pain after sessions (0 to 10)") {
                    Chart(pain, id: \.date) {
                        LineMark(x: .value("Day", $0.date), y: .value("Pain", $0.pain)).foregroundStyle(.red)
                        PointMark(x: .value("Day", $0.date), y: .value("Pain", $0.pain)).foregroundStyle(.red)
                    }
                    .chartYScale(domain: 0...10).frame(height: 140).padding(.vertical, 6)
                }
            }
            ForEach(MeasureKind.allCases) { kind in
                let all = (kind.perSide ? [MeasureSide.left, .right] : [.both]).flatMap { store.log.series(kind, side: $0) }
                Section(kind.title + " (\(kind.unit))") {
                    if !all.isEmpty {
                        Chart(all) {
                            LineMark(x: .value("Day", $0.date), y: .value(kind.unit, $0.value)).foregroundStyle(by: .value("Side", $0.side.rawValue.capitalized))
                            PointMark(x: .value("Day", $0.date), y: .value(kind.unit, $0.value)).foregroundStyle(by: .value("Side", $0.side.rawValue.capitalized))
                        }
                        .chartForegroundStyleScale(["Left": Color.teal, "Right": Color.orange, "Both": Color.teal])
                        .frame(height: 140).padding(.vertical, 6)
                    }
                    Button { adding = kind } label: { Label("Add a measurement", systemImage: "plus") }.accessibilityIdentifier("measure-\(kind.rawValue)")
                }
            }
        }
        .navigationTitle("Progress").navigationBarTitleDisplayMode(.inline)
        .sheet(item: $adding) { MeasureEntry(kind: $0) }
    }
}

struct MeasureEntry: View {
    @EnvironmentObject var store: MobilityStore
    @Environment(\.dismiss) private var dismiss
    let kind: MeasureKind
    @State private var values: [MeasureSide: String] = [:]
    var sides: [MeasureSide] { kind.perSide ? [.left, .right] : [.both] }
    func number(_ s: MeasureSide) -> Double? {
        Double((values[s] ?? "").replacingOccurrences(of: ",", with: ".")).flatMap { $0 >= 0 && $0 <= 300 ? $0 : nil }
    }
    var body: some View {
        NavigationStack {
            Form {
                ForEach(sides, id: \.self) { s in
                    LabeledContent(s == .both ? "Value" : s.rawValue.capitalized) {
                        TextField(kind.unit, text: Binding(get: { values[s] ?? "" }, set: { values[s] = $0 }))
                            .keyboardType(.decimalPad).multilineTextAlignment(.trailing).accessibilityIdentifier("measure-value-\(s.rawValue)")
                    }
                }
            }
            .navigationTitle(kind.title).navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) { Button("Cancel") { dismiss() } }
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Save") {
                        let now = Date()
                        for s in sides { if let v = number(s) { store.change { $0.add(MobilityMeasure(kind: kind, side: s, date: now, value: v)) } } }
                        dismiss()
                    }
                    .disabled(!sides.contains { number($0) != nil }).accessibilityIdentifier("measure-save")
                }
            }
        }
        .tint(Palette.accent)
    }
}
