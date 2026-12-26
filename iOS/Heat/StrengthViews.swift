import HeatCore
import SwiftUI

// The Strength tab: start a session, log sets (weight, repetitions), rest clock, finish, history.
// All rules are in HeatCore (StrengthLog, StrengthMath); these views only show and collect.

struct StrengthTab: View {
    @EnvironmentObject var store: StrengthStore
    @State private var showSession = false
    @State private var path = NavigationPath()
    @State private var editing: StrengthRoutine?

    var body: some View {
        NavigationStack(path: $path) {
            List {
                Section {
                    if let draft = store.log.draft {
                        MainButton(title: "Continue session", symbol: "play.fill",
                                   detail: "\(plural(draft.items.count, "exercise")) · \(plural(draft.items.reduce(0) { $0 + $1.sets.count }, "set")) · started \(Calendar.current.isDateInToday(draft.start) ? "at " + draft.start.formatted(date: .omitted, time: .shortened) : shortDate(draft.start))") { showSession = true }
                            .accessibilityIdentifier("strength-continue")
                    } else if let o = store.log.other, !o.isStale(now: Date()) {
                        MainButton(title: "Join the session on your watch", symbol: "applewatch") {
                            store.change { $0.start(now: Date()) }
                            showSession = true
                        }
                        .accessibilityIdentifier("strength-join")
                    } else {
                        MainButton(title: "Start session", symbol: "play.fill") {
                            store.change { $0.start(now: Date()) }
                            showSession = true
                        }
                        .accessibilityIdentifier("strength-start")
                    }
                }
                .listSectionSpacing(16)
                if let note = store.healthNote ?? store.saveError {
                    Section { Text(note).font(.footnote).foregroundStyle(.secondary).accessibilityIdentifier("strength-note") }
                }
                PlanSection()
                Section {
                    if store.log.draft == nil, store.log.other.map({ $0.isStale(now: Date()) }) ?? true, let last = store.log.sessions.last {
                        Button {
                            store.change { $0.startLikeLast(now: Date()) }
                            showSession = true
                        } label: {
                            Label { TitleRow(title: "Repeat the last session", detail: plural(last.items.count, "exercise")) } icon: { Image(systemName: "arrow.counterclockwise") }
                        }
                        .accessibilityIdentifier("strength-repeat")
                    }
                    NavigationLink(value: LibraryRef()) { Label("Exercise library", systemImage: "play.rectangle.fill") }
                        .accessibilityIdentifier("library")
                    PlansLink()
                }
                Section("Routines") {
                    ForEach(store.log.routines) { r in
                        Button {
                            store.change { $0.start(r, now: Date()) }
                            showSession = true
                        } label: {
                            HStack(spacing: 12) {
                                ExerciseThumb(id: r.exerciseIDs.first ?? "")
                                TitleRow(title: r.name, detail: r.exerciseIDs.compactMap { ExerciseCatalog.exercise($0)?.name }.joined(separator: ", "))
                            }
                        }
                        .disabled(store.log.draft != nil)
                        .accessibilityIdentifier("strength-routine")
                        .swipeActions {
                            Button("Delete", role: .destructive) { store.change { $0.deleteRoutine(r.id) } }
                            Button("Change") { editing = r }.tint(.gray)
                        }
                        .contextMenu {
                            Button("Change") { editing = r }
                            Button("Delete", role: .destructive) { store.change { $0.deleteRoutine(r.id) } }
                        }
                    }
                    Button { editing = StrengthRoutine(name: "", exerciseIDs: []) } label: { Label("Make a routine", systemImage: "plus") }
                        .accessibilityIdentifier("strength-routine-new")
                }
                ProgressRows()
                Section {
                    if store.log.sessions.isEmpty {
                        Text("No sessions yet.").foregroundStyle(.secondary)
                    }
                    ForEach(store.log.sessions.reversed()) { session in
                        NavigationLink(value: session.id) {
                            TitleRow(title: shortDate(session.start), detail: Self.summary(session))
                        }
                        .accessibilityIdentifier("session-row")
                    }
                } header: { Text("Sessions") } footer: { Text("Each finished session is saved to Apple Health.") }
            }
            .navigationTitle("Strength")
            .navigationDestination(for: UUID.self) { id in SessionDetail(sessionID: id) }
            .navigationDestination(for: ExerciseRef.self) { ExerciseProgress(exerciseID: $0.id) }
            .navigationDestination(for: String.self) { _ in MuscleWeek() }
            .navigationDestination(for: LibraryRef.self) { _ in ExerciseLibrary() }
            .planPages()
            .navigationDestination(for: GuideRef.self) { ref in
                if let e = ExerciseCatalog.exercise(ref.id) { ExerciseGuideView(exercise: e) }
            }
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Menu {
                        Picker("Weights", selection: Binding(get: { store.log.unit }, set: { u in store.change { $0.unit = u } })) {
                            Text("Pounds (lb)").tag(WeightUnit.lb)
                            Text("Kilograms (kg)").tag(WeightUnit.kg)
                        }
                    } label: { Text(store.log.unit.rawValue) }
                    .accessibilityLabel("Weights in \(store.log.unit == .lb ? "pounds" : "kilograms")")
                    .accessibilityIdentifier("strength-unit")
                }
            }
            .sheet(item: $editing) { StrengthRoutineEditor(routine: $0) }
            .fullScreenCover(isPresented: $showSession) { SessionView().environmentObject(store) }
            #if DEBUG
            .onAppear {                                   // simulator pictures: `-strength-open progress|muscles|detail|session`
                let args = ProcessInfo.processInfo.arguments
                guard let i = args.firstIndex(of: "-strength-open"), i + 1 < args.count, path.isEmpty, !showSession else { return }
                switch args[i + 1] {
                case "progress": path.append(ExerciseRef(id: "back-squat"))
                case "muscles": path.append("muscles")
                case "library": path.append(LibraryRef())
                case "guide": path.append(GuideRef(id: i + 2 < args.count ? args[i + 2] : "back-squat"))
                case "detail": if let s = store.log.sessions.last { path.append(s.id) }
                case "session": showSession = true
                case "plans": path.append(PlanRef.all)
                case "athletes": path.append(PlanRef.athletes)
                case "athlete": path.append(PlanRef.athlete(i + 2 < args.count ? args[i + 2] : "ronaldo"))
                case "plan": path.append(PlanRef.plan(i + 2 < args.count ? args[i + 2] : "even-traps"))
                default: break
                }
            }
            #endif
        }
    }

    static func summary(_ s: StrengthSession) -> String {
        let names = s.items.compactMap { ExerciseCatalog.exercise($0.exerciseID)?.name }
        let sets = s.items.reduce(0) { $0 + $1.sets.count }
        return "\(Int(s.minutes)) min · \(plural(sets, "set")) · " + names.joined(separator: ", ")
    }
}

/// What the session page can open. The page has one sheet for all: a sheet that belongs to a list row closed the complete session.
enum SessionSheet: Identifiable {
    case picker, guide(Exercise), fix(item: UUID, set: SetEntry, exercise: Exercise)
    var id: String {
        switch self {
        case .picker: return "picker"
        case .guide(let e): return "guide-" + e.id
        case .fix(_, let set, _): return set.id.uuidString
        }
    }
}

/// The open session: one section for each exercise, with its sets and the entry row for the next set.
struct SessionView: View {
    @EnvironmentObject var store: StrengthStore
    @Environment(\.dismiss) private var dismiss
    @State private var sheet: SessionSheet?
    @State private var askFinish = false

    var body: some View {
        NavigationStack {
            List {
                ForEach(store.log.draft?.items ?? []) { item in
                    if let exercise = store.exercise(item.exerciseID) {
                        ExerciseSection(item: item, exercise: exercise) { sheet = $0 }
                    }
                }
                Section {
                    Button { sheet = .picker } label: { Label("Add exercise", systemImage: "plus") }
                        .accessibilityIdentifier("add-exercise")
                }
            }
            .navigationTitle("Session")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button("Close") { dismiss() }.accessibilityIdentifier("close-session")
                }
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Finish") { askFinish = true }.bold().accessibilityIdentifier("finish-session")
                }
            }
            .safeAreaInset(edge: .bottom) { RestBar() }
            .sheet(item: $sheet) { s in
                switch s {
                case .picker: ExercisePicker { id in store.change { $0.addExercise(id) } }
                case .guide(let e): GuideSheet(exercise: e)
                case .fix(let item, let set, let e):
                    SetEditor(set: set, exercise: e, unit: store.log.unit) { new in
                        store.change { if let new { $0.updateSet(new, in: item) } else { $0.removeSet(set.id, in: item) } }
                    }
                }
            }
            .confirmationDialog("Finish this session?", isPresented: $askFinish, titleVisibility: .visible) {
                Button("Finish and save") {
                    Task { _ = await store.finish(); dismiss() }
                }
                .accessibilityIdentifier("finish-save")
                Button("Discard session", role: .destructive) {
                    store.change { $0.discardDraft() }
                    store.stopRest()
                    dismiss()
                }
                Button("Continue session", role: .cancel) {}
            } message: {
                Text("Exercises with no sets are not kept.")
            }
            .scrollDismissesKeyboard(.interactively)
        }
        .onChange(of: store.log.draft == nil) { _, over in if over { dismiss() } }      // ended on the watch
    }
}

struct ExerciseSection: View {
    @EnvironmentObject var store: StrengthStore
    let item: LoggedExercise
    let exercise: Exercise
    let open: (SessionSheet) -> Void

    @State private var weight = ""
    @State private var reps = ""
    @State private var seconds = ""
    @State private var warmup = false
    @State private var filled = false
    @State private var askRemove = false
    @Environment(\.dynamicTypeSize) private var textSize
    @EnvironmentObject var plans: PlanStore

    var unit: WeightUnit { store.log.unit }
    /// The line of the training plan, if this session is a day of the plan.
    var planned: PlanItem? { plans.log.item(exercise.id, session: store.log.draft?.id) }
    var target: PlanTarget? { planned.flatMap { PlanMath.target($0, rule: plans.log.active?.rule ?? PlanRule(), sessions: store.log.sessions, unit: unit) } }
    var rest: Double { store.log.restSeconds[exercise.id] ?? planned?.rest ?? store.log.rest(for: exercise) }

    var body: some View {
        Section {
            Button { open(.guide(exercise)) } label: {
                HStack(spacing: 12) {
                    ExerciseThumb(id: exercise.id, size: 44)
                    VStack(alignment: .leading, spacing: 2) {
                        Text("How to do it").foregroundStyle(Color.primary)
                        MuscleLine(main: exercise.primary, other: exercise.secondary)
                    }
                    Spacer()
                    Image(systemName: "play.circle.fill").font(.title3)
                }
            }
            .accessibilityIdentifier("guide-\(exercise.id)")
            if let p = planned { PlanLine(item: p, target: target, unit: unit) }
            if let last = store.log.lastTime(exercise.id, before: store.log.draft?.start ?? Date()) {
                Text("Last time: " + last.sets.map { unit.setText($0, measure: exercise.measure) }.joined(separator: ", "))
                    .font(.footnote).foregroundStyle(.secondary)
                    .accessibilityIdentifier("last-time")
            }
            ForEach(Array(item.sets.enumerated()), id: \.element.id) { n, set in
                HStack {
                    Text("\(n + 1)").font(.subheadline.monospacedDigit()).foregroundStyle(.secondary).frame(width: 22, alignment: .leading)
                    Text(unit.setText(set, measure: exercise.measure)).font(.body.monospacedDigit())
                    if set.warmup {
                        Text("warm-up").font(.caption).foregroundStyle(.secondary)
                            .padding(.horizontal, 6).padding(.vertical, 1).background(.quaternary, in: Capsule())
                    }
                    Spacer()
                }
                .contentShape(Rectangle())
                .onTapGesture { open(.fix(item: item.id, set: set, exercise: exercise)) }
                .accessibilityElement(children: .combine)
                .accessibilityAddTraits(.isButton).accessibilityHint("Correct this set or add the effort")
                .accessibilityIdentifier("set-row")
                .swipeActions {
                    Button("Delete", role: .destructive) { store.change { $0.removeSet(set.id, in: item.id) } }
                }
            }
            entry
        } header: {
            HStack {
                Text(exercise.name)
                Spacer()
                Menu {
                    Picker("Rest", selection: Binding(get: { rest }, set: { s in store.change { $0.restSeconds[exercise.id] = s } })) {
                        ForEach([30.0, 45, 60, 75, 90, 120, 150, 180, 210, 240, 300], id: \.self) { Text(restText($0)).tag($0) }
                    }
                } label: { Label(restText(rest), systemImage: "timer") }
                .accessibilityLabel("Rest after a set: \(restText(rest))")
                .accessibilityIdentifier("rest-time-\(exercise.id)")
                Button {
                    if item.sets.isEmpty { store.change { $0.removeExercise(item.id) } } else { askRemove = true }
                } label: { Image(systemName: "xmark.circle").frame(minWidth: 44, minHeight: 44).contentShape(Rectangle()) }
                .confirmationDialog("Remove \(exercise.name)?", isPresented: $askRemove, titleVisibility: .visible) {
                    Button("Remove with \(plural(item.sets.count, "set"))", role: .destructive) { store.change { $0.removeExercise(item.id) } }
                }
                .accessibilityLabel("Remove \(exercise.name)")
            }
        }
        .onAppear { if !filled { fill(); filled = true } }
    }

    /// Weight and repetitions for the next set, then "Log set".
    @ViewBuilder var entry: some View {
        VStack(alignment: .leading, spacing: 14) {
            let big = textSize.isAccessibilitySize          // with very large text the button goes below the fields
            (big ? AnyLayout(VStackLayout(alignment: .leading, spacing: 12)) : AnyLayout(HStackLayout(spacing: 8))) {
                HStack(spacing: 8) {
                    if exercise.measure == .timed {
                        field("s", text: $seconds, id: "seconds", width: big ? 110 : 64, decimal: false)
                    }
                    field(weightLabel, text: $weight, id: "weight", width: big ? 140 : 92, decimal: true)
                    if exercise.measure != .timed {
                        Text("×").foregroundStyle(.secondary)
                        field("reps", text: $reps, id: "reps", width: big ? 110 : 64, decimal: false)
                    }
                }
                if !big { Spacer(minLength: 0) }
                Button("Log set") { logSet() }
                    .buttonStyle(.borderedProminent).tint(Palette.accentFill)
                    .disabled(entryValue() == nil)
                    .accessibilityIdentifier("log-\(exercise.id)")
            }
            Toggle("Warm-up set", isOn: $warmup).font(.subheadline).foregroundStyle(.secondary)
        }
        .padding(.vertical, 4)
    }

    var weightLabel: String {
        switch exercise.measure {
        case .weightReps: return unit.rawValue
        case .bodyweightReps, .timed: return "+" + unit.rawValue
        case .assistedReps: return "help"
        }
    }

    func field(_ label: String, text: Binding<String>, id: String, width: CGFloat, decimal: Bool) -> some View {
        TextField(label, text: text)
            .keyboardType(decimal ? .decimalPad : .numberPad)
            .textFieldStyle(.roundedBorder)
            .multilineTextAlignment(.trailing)
            .frame(width: width)
            .accessibilityIdentifier("\(id)-\(exercise.id)")
    }

    /// The set that the fields describe, or nil if they do not make a set.
    func entryValue() -> SetEntry? { exercise.measure.set(weight: weight, reps: reps, seconds: seconds, warmup: warmup, unit: unit) }

    func logSet() {
        guard var set = entryValue() else { return }
        set.at = Date()
        store.logSet(set, to: item.id, exercise: exercise, rest: rest)
        fill()
    }

    /// Shows the likely next set: the set before, or the same set of last time.
    func fill() {
        if let p = planned, let now = store.log.draft?.items.first(where: { $0.id == item.id })?.sets.filter({ !$0.warmup }), now.isEmpty || now.count < p.waves?.count ?? 0 || (p.waves != nil && p.note != nil) {
            let t = target, kg = t.map { now.count < $0.each.count ? $0.each[now.count] : $0.each.isEmpty ? $0.kg ?? 0 : $0.each[0] }
            if let kg, kg > 0 { weight = unit.number(kg: kg) }
            if let r = p.waves.map({ now.count < $0.count ? $0[now.count].reps : 5 }) ?? t?.reps ?? p.low { reps = String(r) }
            if let s = p.seconds { seconds = String(s) }
            if (kg ?? 0) > 0 || exercise.measure != .weightReps { return }
        }
        guard let s = store.log.suggestion(for: item.id) else { return }
        weight = (s.weightKg ?? 0) > 0 ? unit.number(kg: s.weightKg!) : ""
        reps = s.reps > 0 ? String(s.reps) : ""
        seconds = (s.seconds ?? 0) > 0 ? String(Int(s.seconds!)) : ""
        warmup = s.warmup
    }
}

/// The rest clock between sets. It shows only while it runs.
struct RestBar: View {
    @EnvironmentObject var store: StrengthStore

    var body: some View {
        TimelineView(.periodic(from: .now, by: 1)) { ctx in
            if store.rest.isRunning(now: ctx.date) {
                HStack(spacing: 14) {
                    Image(systemName: "timer").foregroundStyle(Palette.accent)
                    Text("Rest " + store.rest.text(now: ctx.date)).font(.title3.monospacedDigit().weight(.semibold))
                        .accessibilityIdentifier("rest-clock")
                    Spacer()
                    Button("+30 s") { store.addRest(30) }
                    Button("Skip") { store.stopRest() }.accessibilityIdentifier("rest-skip")
                }
                .padding(.horizontal, 18).padding(.vertical, 12)
                .background(.bar)
            }
        }
    }
}

/// All exercises by group, with search.
struct ExercisePicker: View {
    @Environment(\.dismiss) private var dismiss
    @State private var search = ""
    @State private var muscle: Muscle?
    @State private var equipment: Equipment?
    @State private var guide: Exercise?
    let pick: (String) -> Void

    var body: some View {
        NavigationStack {
            List {
                let found = ExerciseCatalog.find(search, muscle: muscle, equipment: equipment)
                ExerciseFilters(muscle: $muscle, equipment: $equipment)
                if found.isEmpty { Text("No exercise fits these filters.").foregroundStyle(.secondary) }
                ForEach(ExerciseGroup.allCases) { group in
                    let items = found.filter { $0.group == group }
                    if !items.isEmpty {
                        Section(group.title) {
                            ForEach(items) { e in
                                HStack(spacing: 12) {
                                    Button {
                                        pick(e.id)
                                        dismiss()
                                    } label: {
                                        HStack(spacing: 12) {
                                            ExerciseThumb(id: e.id)
                                            VStack(alignment: .leading, spacing: 2) {
                                                Text(e.name).foregroundStyle(.primary)
                                                Text(e.equipment.title).font(.caption).foregroundStyle(.secondary)
                                                MuscleLine(main: e.primary, other: e.secondary)
                                            }
                                            Spacer(minLength: 0)
                                        }
                                        .contentShape(Rectangle())
                                    }
                                    .buttonStyle(.plain)
                                    .accessibilityIdentifier("pick-\(e.id)")
                                    Button { guide = e } label: { Image(systemName: "info.circle") }
                                        .buttonStyle(.borderless)
                                        .accessibilityLabel("How to do \(e.name)")
                                        .accessibilityIdentifier("info-\(e.id)")
                                }
                            }
                        }
                    }
                }
            }
            .searchable(text: $search, placement: .navigationBarDrawer(displayMode: .always), prompt: "Exercise")
            .navigationTitle("Add exercise")
            .sheet(item: $guide) { GuideSheet(exercise: $0) }
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .topBarLeading) { Button("Cancel") { dismiss() } } }
        }
    }
}

/// One finished session: its sets and the records made in it.
struct SessionDetail: View {
    @EnvironmentObject var store: StrengthStore
    @Environment(\.dismiss) private var dismiss
    let sessionID: UUID
    @State private var askDelete = false
    @State private var fixing: FixRef?
    @State private var routine: StrengthRoutine?
    struct FixRef: Identifiable { let set: SetEntry, exercise: Exercise; var id: UUID { self.set.id } }

    var body: some View {
        if let session = store.log.sessions.first(where: { $0.id == sessionID }) {
            let unit = store.log.unit
            List {
                Section {
                    LabeledContent("Time", value: "\(Int(session.minutes)) min")
                    LabeledContent("Sets", value: "\(session.workSetCount) + \(session.items.reduce(0) { $0 + $1.sets.count } - session.workSetCount) warm-up")
                    LabeledContent("Apple Health", value: session.workoutID == nil ? "Not saved" : "Saved as a workout")
                        .accessibilityIdentifier("health-line")
                    if session.workoutID == nil {
                        Button("Save to Apple Health") { Task { await store.saveAgain(session.id) } }
                            .accessibilityIdentifier("health-save")
                        if let note = store.healthNote {
                            Text(note).font(.footnote).foregroundStyle(.secondary).accessibilityIdentifier("health-note")
                        }
                    }
                }
                ForEach(session.items) { item in
                    if let exercise = store.exercise(item.exerciseID) {
                        Section(exercise.name) {
                            ForEach(Array(item.sets.enumerated()), id: \.element.id) { n, set in
                                HStack {
                                    Text("\(n + 1)").foregroundStyle(.secondary).frame(width: 22, alignment: .leading)
                                    Text(unit.setText(set, measure: exercise.measure)).font(.body.monospacedDigit())
                                    if set.warmup { Text("warm-up").font(.caption).foregroundStyle(.secondary) }
                                }
                                .frame(maxWidth: .infinity, alignment: .leading).contentShape(Rectangle())
                                .onTapGesture { fixing = FixRef(set: set, exercise: exercise) }
                                .accessibilityElement(children: .combine)
                                .accessibilityAddTraits(.isButton).accessibilityHint("Correct this set or add the effort")
                                .accessibilityIdentifier("detail-set")
                            }
                            ForEach(records(item, exercise, in: session), id: \.self) { text in
                                Label(text, systemImage: "trophy.fill").font(.subheadline).foregroundStyle(Palette.accent)
                                    .accessibilityIdentifier("record-line")
                            }
                        }
                    }
                }
                Section {
                    Button("Save as a routine") {
                        routine = StrengthRoutine(name: session.title == "Strength" ? "" : session.title, exerciseIDs: session.items.map(\.exerciseID))
                    }
                    .accessibilityIdentifier("save-as-routine")
                    Button("Delete session", role: .destructive) { askDelete = true }
                }
            }
            .sheet(item: $fixing) { f in
                SetEditor(set: f.set, exercise: f.exercise, unit: unit) { new in store.change { $0.updateSet(f.set.id, in: sessionID, to: new) } }
            }
            .sheet(item: $routine) { StrengthRoutineEditor(routine: $0) }
            .navigationTitle(session.start.formatted(date: .abbreviated, time: .omitted))
            .navigationBarTitleDisplayMode(.inline)
            .confirmationDialog("Delete this session?", isPresented: $askDelete, titleVisibility: .visible) {
                Button("Delete", role: .destructive) {
                    Task { await store.delete(session); dismiss() }
                }
            } message: {
                Text("Its workout in Apple Health is also deleted, if Heat made it.")
            }
        } else {
            Text("This session is deleted.").foregroundStyle(.secondary)
        }
    }

    /// "New record: 225 lb × 5" lines for this exercise in this session, against all earlier sessions.
    func records(_ item: LoggedExercise, _ exercise: Exercise, in session: StrengthSession) -> [String] {
        guard let day = StrengthMath.day(item, in: session) else { return [] }
        let earlier = StrengthMath.history(of: exercise.id, in: store.log.sessions.filter { $0.start < session.start })
        return StrengthMath.newRecords(day, earlier: earlier, measure: exercise.measure).map { r in
            "New record · \(r.kind.title)"
        }
    }
}

/// "1 set", "2 sets".
func plural(_ n: Int, _ word: String, _ many: String? = nil) -> String { "\(n) \(n == 1 ? word : many ?? word + "s")" }

/// "1:30"
func restText(_ s: Double) -> String { "\(Int(s) / 60):" + String(format: "%02d", Int(s) % 60) }

extension SetMeasure {
    /// The set that the typed text describes, or nil if it is not a set.
    func set(weight: String, reps: String, seconds: String, warmup: Bool, unit: WeightUnit) -> SetEntry? {
        let kg = weight.isEmpty ? nil : unit.kg(fromText: weight)
        if !weight.isEmpty && kg == nil { return nil }
        switch self {
        case .weightReps:
            guard let kg, kg > 0, let r = Int(reps), (1...200).contains(r) else { return nil }
            return SetEntry(reps: r, weightKg: kg, warmup: warmup)
        case .bodyweightReps, .assistedReps:                    // no help is also an assisted set
            guard let r = Int(reps), (1...500).contains(r) else { return nil }
            return SetEntry(reps: r, weightKg: (kg ?? 0) > 0 ? kg : nil, warmup: warmup)
        case .timed:
            guard let s = Double(seconds), s > 0, s <= 3600 else { return nil }
            return SetEntry(weightKg: (kg ?? 0) > 0 ? kg : nil, seconds: s, warmup: warmup)
        }
    }
}

/// Corrects one set, or adds how hard it was.
struct SetEditor: View {
    @Environment(\.dismiss) private var dismiss
    let old: SetEntry, exercise: Exercise, unit: WeightUnit
    /// nil = delete the set
    let done: (SetEntry?) -> Void
    @State private var weight: String
    @State private var reps: String
    @State private var seconds: String
    @State private var warmup: Bool
    @State private var effort: Double?

    init(set: SetEntry, exercise: Exercise, unit: WeightUnit, done: @escaping (SetEntry?) -> Void) {
        old = set; self.exercise = exercise; self.unit = unit; self.done = done
        _weight = State(initialValue: (set.weightKg ?? 0) > 0 ? unit.number(kg: set.weightKg!) : "")
        _reps = State(initialValue: set.reps > 0 ? String(set.reps) : "")
        _seconds = State(initialValue: (set.seconds ?? 0) > 0 ? String(Int(set.seconds!)) : "")
        _warmup = State(initialValue: set.warmup); _effort = State(initialValue: set.effort)
    }

    var value: SetEntry? {
        guard var s = exercise.measure.set(weight: weight, reps: reps, seconds: seconds, warmup: warmup, unit: unit) else { return nil }
        s.id = old.id; s.at = old.at; s.effort = effort
        // The text is rounded: an unchanged weight keeps its exact value.
        if let w = old.weightKg, w > 0, unit.number(kg: w) == weight { s.weightKg = w }
        return s
    }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    LabeledContent(exercise.measure == .assistedReps ? "Help (\(unit.rawValue))" : "Weight (\(unit.rawValue))") {
                        TextField("0", text: $weight).keyboardType(.decimalPad).multilineTextAlignment(.trailing).accessibilityIdentifier("fix-weight")
                    }
                    if exercise.measure == .timed {
                        LabeledContent("Seconds") { TextField("0", text: $seconds).keyboardType(.numberPad).multilineTextAlignment(.trailing).accessibilityIdentifier("fix-seconds") }
                    } else {
                        LabeledContent("Repetitions") { TextField("0", text: $reps).keyboardType(.numberPad).multilineTextAlignment(.trailing).accessibilityIdentifier("fix-reps") }
                    }
                    Toggle("Warm-up set", isOn: $warmup)
                }
                Section {
                    Picker("Effort", selection: $effort) {
                        Text("Not set").tag(Double?.none)
                        ForEach([5, 6, 7, 7.5, 8, 8.5, 9, 9.5, 10], id: \.self) { Text($0 == $0.rounded() ? String(Int($0)) : String($0)).tag(Double?.some($0)) }
                    }
                    .accessibilityIdentifier("fix-effort")
                } footer: { Text("How hard the set was. 10: no more repetitions were possible. 9: one more was possible. 8: two more.") }
                Section { Button("Delete set", role: .destructive) { done(nil); dismiss() } }
            }
            .navigationTitle(exercise.name).navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) { Button("Cancel") { dismiss() } }
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Save") { if let v = value { done(v); dismiss() } }.disabled(value == nil).accessibilityIdentifier("fix-save")
                }
            }
        }
        .presentationDetents([.medium, .large])
    }
}

/// The name and the exercises of a routine.
struct StrengthRoutineEditor: View {
    @EnvironmentObject var store: StrengthStore
    @Environment(\.dismiss) private var dismiss
    @State var routine: StrengthRoutine
    @State private var picking = false

    var body: some View {
        NavigationStack {
            List {
                Section { TextField("Name", text: $routine.name).accessibilityIdentifier("strength-routine-name") }
                Section("Exercises") {
                    ForEach(routine.exerciseIDs, id: \.self) { id in
                        HStack(spacing: 12) { ExerciseThumb(id: id); Text(ExerciseCatalog.exercise(id)?.name ?? id) }
                    }
                    .onDelete { routine.exerciseIDs.remove(atOffsets: $0) }
                    .onMove { routine.exerciseIDs.move(fromOffsets: $0, toOffset: $1) }
                    Button { picking = true } label: { Label("Add exercise", systemImage: "plus") }.accessibilityIdentifier("strength-routine-add")
                }
            }
            .navigationTitle("Routine").navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) { Button("Cancel") { dismiss() } }
                ToolbarItem(placement: .topBarTrailing) { EditButton() }          // change the order
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Save") { store.change { $0.save(routine) }; dismiss() }
                        .disabled(routine.name.trimmingCharacters(in: .whitespaces).isEmpty || routine.exerciseIDs.isEmpty)
                        .accessibilityIdentifier("strength-routine-save")
                }
            }
            .sheet(isPresented: $picking) {
                ExercisePicker { id in if !routine.exerciseIDs.contains(id) { routine.exerciseIDs.append(id) } }
            }
        }
        .tint(Palette.accent)
    }
}
