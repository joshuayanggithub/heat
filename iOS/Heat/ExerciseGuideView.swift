import SwiftUI
import HeatCore

// "How to do it": the looping animation of an exercise, its muscles, steps, mistakes and tips; and the exercise library.

/// A small picture of the exercise for lists. Exercises with no animation show a plain symbol.
struct ExerciseThumb: View {
    let id: String
    var size: CGFloat = 52
    var symbol = "dumbbell"
    var body: some View {
        Group {
            if let image = UIImage(named: "\(id).jpg") {
                Image(uiImage: image).resizable().scaledToFill()
            } else {
                Image(systemName: symbol).foregroundStyle(.secondary)
                    .frame(maxWidth: .infinity, maxHeight: .infinity).background(.quaternary)
            }
        }
        .frame(width: size, height: size)
        .clipShape(RoundedRectangle(cornerRadius: 10))
        .accessibilityHidden(true)
    }
}

struct ExerciseGuideView: View {
    let exercise: Exercise

    var body: some View {
        List {
            Section {
                if FigurePanel.has(exercise.id) {
                    FigurePanel(id: exercise.id, name: exercise.name, primary: exercise.primary, secondary: exercise.secondary, oneSide: ExerciseCatalog.oneSideFigure.contains(exercise.id))
                        .listRowInsets(EdgeInsets())
                } else { Text("The animation for this exercise is not made yet.").foregroundStyle(.secondary) }
            }
            if PlanMaker.hardOnKnee.contains(exercise.id) { Section { Label(PlanMaker.kneeWarning, systemImage: "exclamationmark.triangle").foregroundStyle(.primary, .orange) } }
            Section("Muscles") {
                muscles(exercise.primary, "Main", Color(red: 0.95, green: 0.25, blue: 0.2))
                if !exercise.secondary.isEmpty { muscles(exercise.secondary, "Helper", .orange) }
                LabeledContent("Equipment", value: exercise.equipment.title)
            }
            let setup = MachineSetup.lines(exercise.id)
            if !setup.isEmpty {
                Section("Set up the machine") { ForEach(setup, id: \.self) { Label($0, systemImage: "slider.horizontal.3").foregroundStyle(.primary, Palette.accent) } }
            }
            if let guide = exercise.guide {
                Section("Steps") {
                    ForEach(Array(guide.steps.enumerated()), id: \.offset) { n, text in
                        HStack(alignment: .firstTextBaseline, spacing: 10) {
                            Text("\(n + 1)").font(.headline).foregroundStyle(Palette.accent).frame(width: 18)
                            Text(text)
                        }
                    }
                }
                Section("Common mistakes") {
                    ForEach(Array(guide.mistakes.enumerated()), id: \.offset) { n, text in
                        let wrong = "\(exercise.id)~\(n)"
                        if FigurePanel.has(wrong) {
                            DisclosureGroup {
                                MistakePair(exercise: exercise, wrong: wrong).listRowInsets(EdgeInsets())
                            } label: { Label(text, systemImage: "xmark.circle").foregroundStyle(.primary, .red) }
                            .accessibilityIdentifier("mistake-\(n)")
                        } else { Label(text, systemImage: "xmark.circle").foregroundStyle(.primary, .red) }
                    }
                }
                Section("Feel the correct muscles") {
                    ForEach(guide.tips, id: \.self) { Label($0, systemImage: "lightbulb").foregroundStyle(.primary, .orange) }
                }
            }
            AthletesSection(id: exercise.id)
        }
        .navigationTitle(exercise.name)
        .navigationBarTitleDisplayMode(.inline)
    }

    func muscles(_ list: [Muscle], _ title: String, _ color: Color) -> some View {
        HStack(alignment: .firstTextBaseline) {
            Circle().fill(color).frame(width: 10, height: 10)
            Text(title).foregroundStyle(.secondary).frame(width: 58, alignment: .leading)
            Text(list.map(\.title).joined(separator: ", "))
        }
    }
}

/// The mistake next to the correct movement, from the same side.
struct MistakePair: View {
    let exercise: Exercise, wrong: String
    @State private var turn: Double?
    var body: some View {
        HStack(spacing: 2) { side(wrong, "Wrong", .red); side(exercise.id, "Correct", .green) }
            .frame(height: 250)
            .onAppear { if turn == nil { turn = FigureMotion.view(of: wrong) } }
    }
    func side(_ id: String, _ title: String, _ color: Color) -> some View {
        OwnFigure { FigureView(motionID: id, primary: exercise.primary, secondary: exercise.secondary, oneSide: ExerciseCatalog.oneSideFigure.contains(exercise.id), figureBody: $0, turn: $turn) }
            .background(Color(red: 0.10, green: 0.11, blue: 0.135))
            .overlay(alignment: .top) {
                Text(title).font(.caption.weight(.semibold)).padding(.horizontal, 8).padding(.vertical, 3).background(color.opacity(0.85), in: Capsule())
                    .foregroundStyle(.white).padding(.top, 6)
            }
    }
}

/// The guide in its own sheet, for screens that must stay open below it (a session, the exercise list).
struct GuideSheet: View {
    @Environment(\.dismiss) private var dismiss
    let exercise: Exercise
    var body: some View {
        NavigationStack {
            ExerciseGuideView(exercise: exercise)
                .toolbar { ToolbarItem(placement: .topBarTrailing) { Button("Done") { dismiss() }.accessibilityIdentifier("guide-done") } }
        }
        .tint(Palette.accent)
    }
}

struct LibraryRef: Hashable {}
struct GuideRef: Hashable { let id: String }

/// All exercises by muscle group.
struct ExerciseLibrary: View {
    @State private var search = ""
    @State private var muscle: Muscle?
    @State private var equipment: Equipment?
    var body: some View {
        List {
            let found = ExerciseCatalog.find(search, muscle: muscle, equipment: equipment)
            ExerciseFilters(muscle: $muscle, equipment: $equipment)
            if found.isEmpty { Text("No exercise fits these filters.").foregroundStyle(.secondary) }
            ForEach(ExerciseGroup.allCases) { group in
                let items = found.filter { $0.group == group }
                if !items.isEmpty {
                    Section(group.title) {
                        ForEach(items) { e in
                            NavigationLink(value: GuideRef(id: e.id)) {
                                HStack(spacing: 12) {
                                    ExerciseThumb(id: e.id)
                                    VStack(alignment: .leading, spacing: 2) {
                                        Text(e.name)
                                        Text(e.equipment.title).font(.caption).foregroundStyle(.secondary)
                                        MuscleLine(main: e.primary, other: e.secondary)
                                    }
                                }
                            }
                            .accessibilityIdentifier("library-\(e.id)")
                        }
                    }
                }
            }
            if search.isEmpty {
                Section { NavigationLink("Who wrote the texts, and pages to compare") { CreditsView() }.accessibilityIdentifier("library-sources") }
            }
        }
        .listSectionSpacing(.compact).contentMargins(.top, 4, for: .scrollContent)
        .searchable(text: $search, placement: .navigationBarDrawer(displayMode: .always), prompt: "Exercise")
        .navigationTitle("Exercises")
        .navigationBarTitleDisplayMode(.inline)
    }
}
