import HeatCore
import SwiftUI

// Plans: the list, one plan, one day, the user's own plans, and a plan that Heat suggests. The rules are in HeatCore (Plans, PlanMath, PlanMaker).

enum PlanRef: Hashable { case all, athletes, athlete(String), plan(String), day(Int), maker, exercise(String), move(String) }

extension View {
    /// The pages of the plans, for each tab that shows a plan.
    func planPages() -> some View {
        navigationDestination(for: PlanRef.self) { ref in
            switch ref {
            case .all: PlanList()
            case .athletes: AthleteSourceList()
            case .athlete(let id): if let a = AthleteRecord.all.first(where: { $0.id == id }) { AthleteSourcePage(athlete: a) }
            case .plan(let id): PlanPage(id: id)
            case .day(let n): PlanDayPage(index: n)
            case .maker: PlanMakerPage()
            case .exercise(let id): if let e = ExerciseCatalog.exercise(id) { ExerciseGuideView(exercise: e) }
            case .move(let id): if let m = MobilityCatalog.move(id) { MovePage(move: m) }
            }
        }
    }
}

/// The next day of the active plan. With no active plan it shows nothing.
struct PlanSection: View {
    @EnvironmentObject var plans: PlanStore
    var body: some View {
        if let p = plans.log.active, let d = plans.log.nextDay {
            let n = p.days.firstIndex(of: d) ?? 0
            Section("Plan") {
                NavigationLink(value: PlanRef.day(n)) {
                    HStack(spacing: 12) {
                        ExerciseThumb(id: d.items.first?.ref ?? "", symbol: "list.bullet.clipboard")
                        TitleRow(title: "Next: \(d.name)", detail: "\(p.name) · day \(n + 1) of \(p.days.count)")
                    }
                }
                .accessibilityIdentifier("plan-next")
            }
        }
    }
}

/// The way to all plans, for a section with other links.
struct PlansLink: View {
    var body: some View {
        NavigationLink(value: PlanRef.all) { Label("Training plans", systemImage: "list.bullet.clipboard") }.accessibilityIdentifier("plans")
    }
}

struct PlanList: View {
    @EnvironmentObject var plans: PlanStore
    @State private var search = ""
    @State private var editing: Plan?

    /// Finds a plan by its name, its author or an exercise in it.
    func fits(_ p: Plan) -> Bool {
        let words = search.lowercased().split(separator: " ")
        let text = ([p.name, p.author ?? "", p.kind.title] + p.days.flatMap(\.items).map(\.name)).joined(separator: " ").lowercased()
        return words.allSatisfy { text.contains($0) }
    }

    /// The note about the sources shows once, below the first group of athletes.
    var firstAthlete: String? { PlanCatalog.athleteGroups.flatMap(\.plans).first(where: fits)?.id }

    var body: some View {
        List {
            Section {
                NavigationLink(value: PlanRef.maker) { Label("Suggest a plan for me", systemImage: "wand.and.stars") }.accessibilityIdentifier("plan-maker")
                Button { editing = Plan(name: "", days: [PlanDay("Day 1", [])]) } label: { Label("Make my own plan", systemImage: "plus") }.accessibilityIdentifier("plan-new")
                NavigationLink(value: PlanRef.athletes) { Label("Athlete sources", systemImage: "text.book.closed") }.accessibilityIdentifier("athlete-sources")
            }
            if let e = plans.saveError { Section { Text(e).font(.footnote).foregroundStyle(Palette.red) } }
            section(PlanKind.own.title, plans.log.own.filter(fits), own: true)
            ForEach([PlanKind.split, .strength, .soccer]) { k in section(k.title, PlanCatalog.all.filter { $0.kind == k && fits($0) }) }
            ForEach(PlanCatalog.athleteGroups, id: \.title) { g in section("Athletes: \(g.title)", g.plans.filter(fits), athletes: true) }
            if !search.isEmpty, !(plans.log.own + PlanCatalog.all).contains(where: fits) { ContentUnavailableView.search(text: search).listRowBackground(Color.clear) }
        }
        .searchable(text: $search, placement: .navigationBarDrawer(displayMode: .always), prompt: "Plan, person or exercise")
        .navigationTitle("Plans").navigationBarTitleDisplayMode(.inline)
        .sheet(item: $editing) { PlanEditor(plan: $0) }
    }

    @ViewBuilder func section(_ title: String, _ list: [Plan], own: Bool = false, athletes: Bool = false) -> some View {
        if !list.isEmpty {
            Section {
                ForEach(list) { p in
                    NavigationLink(value: PlanRef.plan(p.id)) {
                        HStack(spacing: 12) {
                            ExerciseThumb(id: p.days.first?.items.first?.ref ?? "", symbol: "list.bullet.clipboard")
                            VStack(alignment: .leading, spacing: 2) {
                                HStack { Text(p.name).font(.headline); if plans.log.active?.id == p.id { Image(systemName: "checkmark.circle.fill").foregroundStyle(Palette.green).accessibilityLabel("Active") } }
                                Text(p.author ?? plural(p.days.count, "day")).font(.subheadline).foregroundStyle(.secondary).lineLimit(2)
                            }
                        }
                    }
                    .accessibilityIdentifier("plan-\(p.id)")
                    .swipeActions { if own { Button("Delete", role: .destructive) { plans.change { $0.delete(p.id) } } } }
                }
            } header: { Text(title) } footer: {
                if athletes, list.first?.id == firstAthlete { Text("From published interviews and guides. No athlete made or approved these plans. Each line says if it is from the source or chosen by Heat.") }
            }
        }
    }
}

/// One line of a plan.
struct PlanItemRow: View {
    let item: PlanItem
    var body: some View {
        HStack(spacing: 12) {
            ExerciseThumb(id: item.ref, symbol: item.exercise == nil ? "figure.flexibility" : "dumbbell.fill")
            VStack(alignment: .leading, spacing: 2) {
                Text(item.name)
                Text(item.dose).font(.subheadline.monospacedDigit()).foregroundStyle(.secondary)
                if let e = item.exercise { MuscleLine(main: e.primary, other: e.secondary) } else if let m = item.move { MuscleLine(main: m.stretched, other: m.worked) }
                if let n = item.note { Text(n).font(.caption).foregroundStyle(.secondary) }
                if let b = item.basis { HStack(spacing: 4) { Image(systemName: b == .source ? "checkmark.seal" : b == .near ? "arrow.triangle.branch" : "pencil").accessibilityHidden(true); Text(b.title) }.font(.caption).foregroundStyle(b == .heat ? Color.secondary : Palette.accent) }
            }
        }
    }
    var ref: PlanRef { item.exercise != nil ? .exercise(item.ref) : .move(item.ref) }
}

/// In the open session: what the plan asks for.
struct PlanLine: View {
    let item: PlanItem, target: PlanTarget?, unit: WeightUnit
    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            Text("Plan: " + item.text(target, unit))
                .font(.subheadline.weight(.semibold)).accessibilityIdentifier("plan-line-\(item.ref)")
            if let t = target { Text(t.reason).font(.caption).foregroundStyle(.secondary) }
            if let n = item.note { Text(n).font(.caption).foregroundStyle(.secondary) }
        }
    }
}

struct PlanPage: View {
    @EnvironmentObject var plans: PlanStore
    @Environment(\.dismiss) private var dismiss
    /// On by default: deep squats, lunges and jumps are replaced by easier moves.
    @AppStorage("planEasyOnKnee") private var knee = true
    @State private var editing: Plan?
    @State private var askDelete = false
    let id: String

    var body: some View {
        let own = plans.log.own.first { $0.id == id }
        if let base = own ?? PlanCatalog.plan(id) {
            let active = plans.log.active?.id == id
            let hard = base.days.flatMap(\.items).contains { PlanMaker.hardOnKnee.contains($0.ref) }
            let plan = active ? plans.log.active! : knee ? base.easyOnTheKnee() : base
            List {
                Section {
                    if let a = plan.author { Text(a).font(.subheadline).foregroundStyle(.secondary) }
                    if !plan.summary.isEmpty { Text(plan.summary) }
                    if !plan.week.isEmpty { LabeledContent("Week", value: plan.week) }
                    if active {
                        Label("This is your active plan", systemImage: "checkmark.circle.fill").foregroundStyle(Palette.green)
                        Button("Stop this plan", role: .destructive) { plans.change { $0.stop() } }.accessibilityIdentifier("plan-stop")
                    }
                }
                if !active {
                    Section {
                        MainButton(title: "Use this plan", symbol: "checkmark") { plans.change { $0.use(base, easy: knee) } }
                            .disabled(plan.days.allSatisfy(\.items.isEmpty)).accessibilityIdentifier("plan-use")
                    }
                }
                if hard {
                    Section {
                        if !active { Toggle("Easier on the knee", isOn: $knee).accessibilityIdentifier("plan-knee") }
                        Text(PlanCatalog.kneeText).font(.footnote).foregroundStyle(.secondary)
                    } footer: {
                        if !active { Text("Heat replaces deep squats, lunges, leg extensions and jumps. This is a general rule, not advice for your injury.") }
                    }
                }
                ForEach(Array(plan.days.enumerated()), id: \.element.id) { n, d in
                    Section {
                        if active {
                            NavigationLink(value: PlanRef.day(n)) { Text(plans.log.next == n ? "Next day: open" : "Open this day").foregroundStyle(Palette.accent) }.accessibilityIdentifier("plan-day-\(n)")
                        }
                        if let t = d.note { Text(t).font(.subheadline) }
                        ForEach(d.items) { i in
                            let row = PlanItemRow(item: i)
                            NavigationLink(value: row.ref) { row }
                        }
                    } header: { Text(d.name) }
                }
                if !plan.progress.isEmpty { Section("How it gets harder") { Text(plan.progress) } }
                let sets = PlanMaker.setsPerMuscle(plan)
                if !sets.isEmpty {
                    Section {
                        DisclosureGroup("Sets for each muscle") {
                            ForEach(sets, id: \.muscle) { s in LabeledContent(s.muscle.title, value: s.sets.formatted(.number.precision(.fractionLength(0...1)))) }
                        }
                        .accessibilityIdentifier("plan-sets")
                    } footer: { Text("In one round of the plan. A helper muscle counts as half a set.") }
                }
                let athlete = AthleteRecord.plan(plan.id)
                if !plan.sources.isEmpty || athlete != nil {
                    Section("Sources") {
                        ForEach(plan.sources, id: \.self) { s in
                            if let u = URL(string: s) {
                                Link(destination: u) {
                                    if let a = athlete?.sources.first(where: { $0.url == s }) {
                                        VStack(alignment: .leading, spacing: 4) { Text(a.who); KindLabel(kind: a.kind).foregroundStyle(Color.primary); Text(a.site).font(.footnote) }
                                    } else { Text(s).font(.footnote).lineLimit(2) }
                                }
                            }
                        }
                        if let a = athlete { NavigationLink("All sources: \(a.name)", value: PlanRef.athlete(a.id)).accessibilityIdentifier("plan-athlete") }
                    }
                }
            }
            .navigationTitle(plan.name).navigationBarTitleDisplayMode(.inline)
            .accessibilityIdentifier("plan-page")
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Menu {
                        Button(own != nil ? "Change" : "Make my own copy") {
                            if let own { editing = own } else {
                                var c = plan; c.id = UUID().uuidString; c.name += " (mine)"; c.kind = .own; editing = c
                            }
                        }
                        if own != nil { Button("Delete", role: .destructive) { askDelete = true } }
                    } label: { Image(systemName: "ellipsis.circle") }.accessibilityLabel("More").accessibilityIdentifier("plan-more")
                }
            }
            .sheet(item: $editing) { PlanEditor(plan: $0) }
            .confirmationDialog("Delete this plan?", isPresented: $askDelete, titleVisibility: .visible) {
                Button("Delete", role: .destructive) { plans.change { $0.delete(id) }; dismiss() }
            } message: { Text("Your saved sessions stay.") }
        } else { ContentUnavailableView("This plan is deleted", systemImage: "list.bullet.clipboard") }
    }
}

/// One day of the active plan: start the strength session and the guided mobility part.
struct PlanDayPage: View {
    @EnvironmentObject var plans: PlanStore
    @EnvironmentObject var strength: StrengthStore
    @State private var lifting = false
    @State private var moving: MobilityRoutine?
    let index: Int

    var body: some View {
        if let p = plans.log.active, p.days.indices.contains(index) {
            let d = p.days[index], mine = plans.log.open?.day == index && plans.log.open?.strengthID != nil && plans.log.open?.strengthID == strength.log.draft?.id
            List {
                Section {
                    if let t = d.note { Text(t).font(.subheadline) }
                    if !d.strength.isEmpty {
                        Button { startStrength(p, d) } label: { Label(mine ? "Continue strength" : "Start strength", systemImage: "dumbbell.fill").font(.headline) }
                            .disabled(strength.log.draft != nil && !mine).accessibilityIdentifier("plan-start-strength")
                        if strength.log.draft != nil, !mine { Text("A different strength session is open. Finish it first.").font(.footnote).foregroundStyle(.secondary) }
                    }
                    if !d.mobility.isEmpty {
                        Button { plans.change { $0.begin(day: index, strengthID: nil, now: Date()) }; moving = d.routine(p, index) } label: { Label("Start mobility", systemImage: "figure.flexibility").font(.headline) }
                            .accessibilityIdentifier("plan-start-mobility")
                    }
                } footer: { Text(d.strength.isEmpty ? "The next day comes when the mobility session is saved." : "The next day comes when the strength session is saved.") }
                ForEach([d.strength, d.mobility].filter { !$0.isEmpty }, id: \.first!.id) { items in
                    Section(items.first!.exercise != nil ? "Strength" : "Mobility") {
                        ForEach(items) { i in
                            let row = PlanItemRow(item: i), t = PlanMath.target(i, rule: p.rule, sessions: strength.log.sessions, unit: strength.log.unit)
                            NavigationLink(value: row.ref) {
                                VStack(alignment: .leading, spacing: 4) {
                                    row
                                    if let kg = t?.kg { Text("Next: \(strength.log.unit.number(kg: kg)) \(strength.log.unit.rawValue)").font(.subheadline.weight(.semibold)) }
                                    if let t { Text(t.reason).font(.caption).foregroundStyle(.secondary) }
                                }
                            }
                        }
                    }
                }
                Section {
                    if index == plans.log.next { Button("Mark this day as done") { plans.change { $0.markDone(now: Date()) } }.accessibilityIdentifier("plan-done") }
                    NavigationLink(value: PlanRef.plan(p.id)) { Text("See the complete plan") }
                }
            }
            .navigationTitle(d.name).navigationBarTitleDisplayMode(.inline)
            .accessibilityIdentifier("plan-day")
            .fullScreenCover(isPresented: $lifting) { SessionView() }
            .fullScreenCover(item: $moving) { GuidedSession(routine: $0) }
        } else { ContentUnavailableView("No active plan", systemImage: "list.bullet.clipboard", description: Text("Go back and choose one in Training plans.")) }
    }

    func startStrength(_ p: Plan, _ d: PlanDay) {
        if strength.log.draft == nil {
            strength.change { $0.start(now: Date(), title: "\(p.name): \(d.name)"); for i in d.strength { $0.addExercise(i.ref) } }
            let id = strength.log.draft?.id
            plans.change { $0.begin(day: index, strengthID: id, now: Date()) }
        }
        lifting = true
    }
}

/// The user's own plan: days with exercises and mobility moves, the dose of each, and suggestions.
struct PlanEditor: View {
    @EnvironmentObject var plans: PlanStore
    @Environment(\.dismiss) private var dismiss
    @AppStorage("planEasyOnKnee") private var knee = true
    @State var plan: Plan
    /// The plan as it was when the page opened: a swipe down must not lose changes.
    @State private var first: Plan?
    private struct Add: Identifiable { let day: Int, moves: Bool; var id: String { "\(day)-\(moves)" } }
    @State private var adding: Add?

    var body: some View {
        NavigationStack {
            List {
                Section { TextField("Name of the plan", text: $plan.name).accessibilityIdentifier("plan-name") }
                ForEach($plan.days) { $d in
                    let n = plan.days.firstIndex { $0.id == d.id } ?? 0
                    Section {
                        TextField("Name of the day", text: $d.name).font(.headline)
                        ForEach($d.items) { $i in
                            PlanItemEditor(item: $i, others: Set(d.items.map(\.ref)), knee: knee)
                        }
                        .onDelete { d.items.remove(atOffsets: $0) }
                        .onMove { d.items.move(fromOffsets: $0, toOffset: $1) }
                        Button { adding = Add(day: n, moves: false) } label: { Label("Add a strength exercise", systemImage: "dumbbell.fill") }.accessibilityIdentifier("plan-add-exercise-\(n)")
                        Button { adding = Add(day: n, moves: true) } label: { Label("Add a mobility move", systemImage: "figure.flexibility") }.accessibilityIdentifier("plan-add-move-\(n)")
                        if plan.days.count > 1 { Button("Delete this day", role: .destructive) { plan.days.removeAll { $0.id == d.id } } }
                    } header: { Text("Day \(n + 1)") }
                }
                Section { Button { plan.days.append(PlanDay("Day \(plan.days.count + 1)", [])) } label: { Label("Add a day", systemImage: "plus") }.accessibilityIdentifier("plan-add-day") }
                let gaps = PlanMaker.gaps(plan, easyOnKnee: knee)
                if !gaps.isEmpty {
                    Section {
                        ForEach(gaps, id: \.muscle) { g in
                            Button { add(g.exercise, to: plan.days.indices.min { plan.days[$0].items.count < plan.days[$1].items.count } ?? 0) } label: {
                                Label("\(g.muscle.title): add \(ExerciseCatalog.exercise(g.exercise)?.name ?? "")", systemImage: "lightbulb")
                            }
                            .accessibilityIdentifier("plan-gap-\(g.muscle.rawValue)")
                        }
                    } header: { Text("Suggestions") } footer: { Text("These muscles have less than 4 sets in this plan.") }
                }
            }
            .navigationTitle("Plan").navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) { Button("Cancel") { dismiss() } }
                ToolbarItem(placement: .topBarTrailing) { EditButton() }
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Save") {
                        plan.kind = .own; plan.days.removeAll(where: \.items.isEmpty)
                        plans.change { $0.save(plan) }; dismiss()
                    }
                    .disabled(plan.name.trimmingCharacters(in: .whitespaces).isEmpty || plan.days.allSatisfy(\.items.isEmpty)).accessibilityIdentifier("plan-save")
                }
            }
            .sheet(item: $adding) { a in
                if a.moves {
                    NavigationStack {
                        MoveList { m in
                            Button { add(m.id, to: a.day); adding = nil } label: { MoveRow(move: m, dose: m.doseText) }.tint(.primary).accessibilityIdentifier("pick-\(m.id)")
                        }
                        .navigationTitle("Add a move").navigationBarTitleDisplayMode(.inline)
                        .toolbar { ToolbarItem(placement: .topBarTrailing) { Button("Cancel") { adding = nil } } }
                    }
                } else { ExercisePicker { add($0, to: a.day) } }
            }
        }
        .onAppear { if first == nil { first = plan } }
        .interactiveDismissDisabled(first != nil && first != plan)
        .tint(Palette.accent)
    }

    func add(_ ref: String, to day: Int) {
        guard plan.days.indices.contains(day), !plan.days[day].items.contains(where: { $0.ref == ref }) else { return }
        let e = ExerciseCatalog.exercise(ref)
        plan.days[day].items.append(e == nil ? PlanItem(ref, MobilityCatalog.move(ref)?.sets ?? 2) : e!.measure == .timed ? PlanItem(ref, 3, seconds: 30) : PlanItem(ref, 3, 8, 12))
    }
}

struct PlanItemEditor: View {
    @Binding var item: PlanItem
    let others: Set<String>, knee: Bool
    var body: some View {
        DisclosureGroup {
            Stepper("Sets: \(item.sets)", value: $item.sets, in: 1...10)
            if item.waves != nil { Text("The sets follow the percentages of the plan.").font(.footnote).foregroundStyle(.secondary) }
            else if let s = item.seconds ?? (item.exercise == nil ? item.move?.seconds : nil) {
                Stepper("Seconds: \(s)", value: Binding(get: { s }, set: { item.seconds = $0 }), in: 5...300, step: 5)
            } else if item.exercise == nil {
                let r = item.low ?? item.move?.reps ?? 10
                Stepper("Repetitions: \(r)", value: Binding(get: { r }, set: { item.low = $0; item.high = $0 }), in: 1...50)
            } else {
                let l = item.low ?? 8, h = item.high ?? 12
                Stepper("Lowest repetitions: \(l)", value: Binding(get: { l }, set: { item.low = $0; item.high = max($0, h) }), in: 1...50)
                Stepper("Highest repetitions: \(h)", value: Binding(get: { h }, set: { item.high = $0; item.low = min($0, l) }), in: 1...50)
            }
            let more = PlanMaker.alternatives(item.ref, easyOnKnee: knee).filter { !others.contains($0) }.prefix(6)
            if !more.isEmpty {
                Menu("Take a similar one") {
                    ForEach(Array(more), id: \.self) { r in
                        Button(ExerciseCatalog.exercise(r)?.name ?? MobilityCatalog.move(r)?.name ?? r) { swap(r) }
                    }
                }
                .accessibilityIdentifier("plan-swap-\(item.ref)")
            }
        } label: { PlanItemRow(item: item) }
        .accessibilityIdentifier("plan-item-\(item.ref)")
    }

    func swap(_ ref: String) {
        let e = ExerciseCatalog.exercise(ref)
        item.ref = ref; item.note = nil
        if item.basis != nil { item.basis = .heat }
        if e == nil { item.sets = MobilityCatalog.move(ref)?.sets ?? item.sets; item.low = nil; item.high = nil; item.seconds = nil }
        else if e!.measure == .timed { item.seconds = item.seconds ?? 30; item.low = nil; item.high = nil; item.waves = nil }
        else if item.low == nil, item.waves == nil { item.seconds = nil; item.low = 8; item.high = 12 }
    }
}

/// A plan from the exercise list, for the user's goal, days and equipment.
struct PlanMakerPage: View {
    @EnvironmentObject var plans: PlanStore
    @AppStorage("planEasyOnKnee") private var knee = true
    @State private var goal = PlanMaker.Goal.muscle
    @State private var days = 3
    @State private var gear = Set(Equipment.allCases)
    @State private var mobility = true
    @State private var saved: String?

    var body: some View {
        let plan = PlanMaker.make(goal: goal, days: days, equipment: gear, easyOnKnee: knee, mobility: mobility)
        List {
            Section {
                Picker("Goal", selection: $goal) { ForEach(PlanMaker.Goal.allCases) { Text($0.title).tag($0) } }.pickerStyle(.segmented)
                Stepper("Days each week: \(days)", value: $days, in: 2...6).accessibilityIdentifier("maker-days")
                Toggle("Hip and ankle work on each day", isOn: $mobility)
                Toggle("Easier on the knee", isOn: $knee)
                DisclosureGroup("Equipment: \(gear.count == Equipment.allCases.count ? "all" : "\(gear.count) kinds")") {
                    ForEach(Equipment.allCases.filter { $0 != .bodyweight }) { e in
                        Toggle(e.title, isOn: Binding(get: { gear.contains(e) }, set: { if $0 { gear.insert(e) } else { gear.remove(e) } }))
                    }
                }
            } footer: { Text("Heat chooses from its exercise list by muscle and equipment. This is a simple rule, not a coach.") }
            Section {
                if let saved { NavigationLink(value: PlanRef.plan(saved)) { Label("Saved. Open the plan", systemImage: "checkmark.circle.fill") }.accessibilityIdentifier("maker-open") }
                else { Button { plans.change { $0.save(plan) }; saved = plan.id } label: { Label("Save to my plans", systemImage: "square.and.arrow.down").font(.headline) }.accessibilityIdentifier("maker-save") }
            }
            ForEach(Array(plan.days.enumerated()), id: \.offset) { _, d in
                Section(d.name) { ForEach(d.items) { i in let row = PlanItemRow(item: i); NavigationLink(value: row.ref) { row } } }
            }
        }
        .navigationTitle("Suggest a plan").navigationBarTitleDisplayMode(.inline)
        .onChange(of: [goal.rawValue, "\(days)", "\(mobility)", "\(knee)", gear.map(\.rawValue).sorted().joined()]) { saved = nil }
    }
}
