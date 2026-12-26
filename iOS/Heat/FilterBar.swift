import HeatCore
import SwiftUI

/// One filter of a list: a menu that shows the chosen value.
struct FilterMenu<T: Hashable & Identifiable>: View {
    let name: String, all: [T], title: (T) -> String, id: String
    @Binding var value: T?
    var body: some View {
        Menu {
            Picker(name, selection: $value) {
                Text("All").tag(T?.none)
                ForEach(all) { Text(title($0)).tag(T?.some($0)) }
            }
        } label: {
            HStack(spacing: 4) { Text(value.map(title) ?? name).lineLimit(1); Image(systemName: "chevron.down").font(.caption2.weight(.semibold)) }
                .font(.subheadline).padding(.horizontal, 12).padding(.vertical, 7)
                .foregroundStyle(value == nil ? Color.primary : .white)
                .background(value == nil ? Color.secondary.opacity(0.15) : Palette.accentFill, in: Capsule())
                .frame(minHeight: 44).contentShape(Rectangle())          // the chip looks small; the finger gets 44 points
        }
        .accessibilityIdentifier(id)
    }
}

/// The filters of an exercise list, above the rows.
struct ExerciseFilters: View {
    @Binding var muscle: Muscle?
    @Binding var equipment: Equipment?
    var body: some View {
        FilterRow {
            FilterMenu(name: "Muscle", all: Muscle.allCases, title: \.title, id: "filter-muscle", value: $muscle)
            FilterMenu(name: "Equipment", all: Equipment.allCases, title: \.title, id: "filter-equipment", value: $equipment)
            if muscle != nil || equipment != nil { ClearFilters { muscle = nil; equipment = nil } }
        }
    }
}
struct MoveFilters: View {
    @Binding var tag: MoveTag?
    @Binding var area: BodyArea?
    @Binding var muscle: Muscle?
    var body: some View {
        FilterRow {
            FilterMenu(name: "Type", all: MoveTag.allCases, title: \.title, id: "filter-type", value: $tag)
            FilterMenu(name: "Area", all: BodyArea.allCases, title: \.title, id: "filter-area", value: $area)
            FilterMenu(name: "Muscle", all: Muscle.allCases, title: \.title, id: "filter-muscle", value: $muscle)
            if tag != nil || area != nil || muscle != nil { ClearFilters { tag = nil; area = nil; muscle = nil } }
        }
    }
}
private struct ClearFilters: View {
    let clear: () -> Void
    var body: some View {
        Button("Clear", action: clear).font(.subheadline).buttonStyle(.borderless).padding(.horizontal, 6).frame(minHeight: 44)
            .accessibilityLabel("Clear the filters").accessibilityIdentifier("filter-clear")
    }
}
private struct FilterRow<C: View>: View {
    @ViewBuilder let content: C
    var body: some View {
        ScrollView(.horizontal) { HStack(spacing: 8) { content } }.scrollIndicators(.hidden)
            .listRowInsets(EdgeInsets()).listRowBackground(Color.clear)
    }
}

/// The body parts of a movement, as small labels.
struct MuscleLine: View {
    let main: [Muscle], other: [Muscle]
    var body: some View {
        (Text(main.map(\.title).joined(separator: ", ")).foregroundStyle(Palette.red)
            + Text(main.isEmpty || other.isEmpty ? "" : " · ").foregroundStyle(.secondary)
            + Text(other.map(\.title).joined(separator: ", ")).foregroundStyle(Palette.orange)).font(.caption).lineLimit(2)
    }
}

extension MoveLoad {
    func text(_ unit: WeightUnit) -> String {
        let l = band?.title ?? (weightKg.map { $0 > 0 ? "\(unit.number(kg: $0)) \(unit.rawValue)" : "Body weight" } ?? "Body weight")
        return "\(l) × \(reps)"
    }
}

/// The band or the weight of this set, and the repetitions.
struct LoadRow: View {
    let kind: LoadKind, unit: WeightUnit, step: Double
    @Binding var load: MoveLoad
    var reason: String?
    var body: some View {
        VStack(spacing: 6) {
            HStack {
                if kind == .band {
                    Picker("Band", selection: Binding(get: { load.band ?? .none }, set: { load.band = $0 })) { ForEach(BandLevel.allCases) { Text($0.title).tag($0) } }
                        .accessibilityIdentifier("load-band")
                } else {
                    Stepper(value: Binding(get: { (unit.fromKg(load.weightKg ?? 0) * 2).rounded() / 2 }, set: { load.weightKg = unit.toKg($0) }), in: 0...300, step: step) {
                        Text((load.weightKg ?? 0) > 0 ? "\(unit.number(kg: load.weightKg!)) \(unit.rawValue)" : "Body weight")
                    }
                    .accessibilityIdentifier("load-weight")
                }
                Stepper("Reps", value: $load.reps, in: 1...50).labelsHidden().accessibilityIdentifier("load-reps")
            }
            if let reason { Text(reason).font(.caption).foregroundStyle(.secondary).multilineTextAlignment(.center) }
        }
    }
}
