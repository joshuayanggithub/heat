import Foundation

/// The strength exercises that Heat knows: name, section, equipment, muscles, and what a set records.
/// The text (steps, mistakes, tips) and the animations are added per exercise in the library stage.
public enum ExerciseCatalog {
    public static let all: [Exercise] = chest + back + traps + shoulders + arms + quadsGlutes + hamstringsHips + calvesShins + core + power
        + athleteLegs + athleteUpper + athleteCore + athletePower
    public static let byID: [String: Exercise] = Dictionary(uniqueKeysWithValues: all.map { ($0.id, $0) })
    public static func exercise(_ id: String) -> Exercise? { byID[id] }
    public static func exercises(in group: ExerciseGroup) -> [Exercise] { all.filter { $0.group == group } }
    public static func exercises(with equipment: Equipment) -> [Exercise] { all.filter { $0.equipment == equipment } }
    public static func exercises(for muscle: Muscle) -> [Exercise] { all.filter { $0.primary.contains(muscle) } }

    static func e(_ id: String, _ name: String, _ group: ExerciseGroup, _ equipment: Equipment,
                          _ primary: [Muscle], _ secondary: [Muscle] = [],
                          _ measure: SetMeasure = .weightReps, unilateral: Bool = false) -> Exercise {
        Exercise(id: id, name: name, group: group, equipment: equipment, primary: primary, secondary: secondary,
                 measure: measure, unilateral: unilateral)
    }

    static let chest: [Exercise] = [
        e("barbell-bench-press", "Barbell bench press", .chest, .barbell, [.chest], [.frontDelts, .triceps]),
        e("dumbbell-bench-press", "Dumbbell bench press", .chest, .dumbbell, [.chest], [.frontDelts, .triceps]),
        e("incline-dumbbell-press", "Incline dumbbell press", .chest, .dumbbell, [.chest, .frontDelts], [.triceps]),
        e("chest-press-machine", "Chest press machine", .chest, .machine, [.chest], [.frontDelts, .triceps]),
        e("pec-deck", "Pec deck (machine fly)", .chest, .machine, [.chest], [.frontDelts]),
        e("cable-fly", "Cable fly", .chest, .cable, [.chest], [.frontDelts]),
        e("push-up", "Push-up", .chest, .bodyweight, [.chest], [.frontDelts, .triceps, .abs], .bodyweightReps),
        e("dip", "Dip", .chest, .bodyweight, [.chest, .triceps], [.frontDelts], .bodyweightReps),
        e("assisted-dip", "Assisted dip machine", .chest, .machine, [.chest, .triceps], [.frontDelts], .assistedReps),
    ]

    static let back: [Exercise] = [
        e("pull-up", "Pull-up", .back, .bodyweight, [.lats], [.biceps, .upperBack, .traps, .forearms], .bodyweightReps),
        e("chin-up", "Chin-up", .back, .bodyweight, [.lats, .biceps], [.upperBack, .forearms], .bodyweightReps),
        e("assisted-pull-up", "Assisted pull-up machine", .back, .machine, [.lats], [.biceps, .upperBack, .traps, .forearms], .assistedReps),
        e("lat-pulldown", "Lat pulldown", .back, .machine, [.lats], [.biceps, .upperBack]),
        e("seated-cable-row", "Seated cable row", .back, .cable, [.upperBack, .lats], [.biceps, .rearDelts, .traps]),
        e("barbell-row", "Barbell bent-over row", .back, .barbell, [.upperBack, .lats], [.biceps, .rearDelts, .traps, .lowerBack]),
        e("one-arm-dumbbell-row", "One-arm dumbbell row", .back, .dumbbell, [.lats, .upperBack], [.biceps, .rearDelts, .traps], unilateral: true),
        e("chest-supported-row-machine", "Chest-supported row machine", .back, .machine, [.upperBack, .lats], [.biceps, .rearDelts, .traps]),
        e("t-bar-row", "T-bar row", .back, .barbell, [.upperBack, .lats], [.biceps, .rearDelts, .traps, .lowerBack]),
        e("straight-arm-pulldown", "Straight-arm pulldown", .back, .cable, [.lats], [.triceps, .abs]),
        e("back-extension", "Back extension", .back, .bodyweight, [.lowerBack], [.glutes, .hamstrings], .bodyweightReps),
    ]

    // Upper, middle and lower trapezius. In an EMG study (Ekstrom 2003, pubmed 12774999) the one-arm shrug worked the upper part most, the raise
    // in line with the lower fibres (Y) the lower part, and the Y and the raise to the side with the thumb up (T) the middle part.
    static let traps: [Exercise] = [
        e("one-arm-dumbbell-shrug", "One-arm dumbbell shrug", .back, .dumbbell, [.traps], [.upperBack, .forearms], unilateral: true),
        e("dumbbell-shrug", "Dumbbell shrug", .back, .dumbbell, [.traps], [.upperBack, .forearms]),
        e("incline-dumbbell-shrug", "Incline dumbbell shrug (chest on the bench)", .back, .dumbbell, [.traps, .upperBack], [.rearDelts, .forearms]),
        e("one-arm-prone-y-raise", "One-arm Y raise on a bench", .back, .dumbbell, [.traps], [.sideDelts, .rotatorCuff], unilateral: true),
        e("one-arm-prone-t-raise", "One-arm T raise on a bench", .back, .dumbbell, [.traps, .rearDelts], [.upperBack, .rotatorCuff], unilateral: true),
        e("one-arm-high-cable-row", "One-arm high cable row", .back, .cable, [.traps, .upperBack], [.rearDelts, .lats, .biceps], unilateral: true),
        e("one-arm-cable-y-raise", "One-arm cable Y raise", .back, .cable, [.traps, .sideDelts], [.rotatorCuff], unilateral: true),
        e("suitcase-carry", "Suitcase carry (one side)", .back, .dumbbell, [.traps, .obliques], [.forearms, .abs], .timed, unilateral: true),
        e("scapular-pull-up", "Scapular pull-up", .back, .bodyweight, [.traps, .lats], [.upperBack, .forearms], .bodyweightReps),
    ]
    /// One-sided exercises for which the figure colours only the side that works.
    public static let oneSideFigure: Set<String> = ["one-arm-dumbbell-shrug", "one-arm-prone-y-raise", "one-arm-prone-t-raise", "one-arm-high-cable-row", "one-arm-cable-y-raise"]

    static let shoulders: [Exercise] = [
        e("overhead-press", "Barbell overhead press", .shoulders, .barbell, [.frontDelts], [.sideDelts, .triceps, .traps]),
        e("dumbbell-shoulder-press", "Dumbbell shoulder press", .shoulders, .dumbbell, [.frontDelts], [.sideDelts, .triceps]),
        e("shoulder-press-machine", "Shoulder press machine", .shoulders, .machine, [.frontDelts], [.sideDelts, .triceps]),
        e("dumbbell-lateral-raise", "Dumbbell lateral raise", .shoulders, .dumbbell, [.sideDelts], [.traps]),
        e("cable-lateral-raise", "Cable lateral raise", .shoulders, .cable, [.sideDelts], [.traps], unilateral: true),
        e("lateral-raise-machine", "Lateral raise machine", .shoulders, .machine, [.sideDelts]),
        e("reverse-pec-deck", "Reverse pec deck", .shoulders, .machine, [.rearDelts], [.upperBack, .traps]),
        e("face-pull", "Face pull", .shoulders, .cable, [.rearDelts, .upperBack], [.traps, .rotatorCuff]),
    ]

    static let arms: [Exercise] = [
        e("barbell-curl", "Barbell curl", .arms, .barbell, [.biceps], [.forearms]),
        e("dumbbell-curl", "Dumbbell curl", .arms, .dumbbell, [.biceps], [.forearms]),
        e("hammer-curl", "Hammer curl", .arms, .dumbbell, [.biceps, .forearms]),
        e("preacher-curl-machine", "Preacher curl machine", .arms, .machine, [.biceps], [.forearms]),
        e("cable-pushdown", "Cable pushdown", .arms, .cable, [.triceps]),
        e("overhead-triceps-extension", "Overhead triceps extension", .arms, .cable, [.triceps]),
        e("skull-crusher", "Skull crusher", .arms, .barbell, [.triceps]),
    ]

    static let quadsGlutes: [Exercise] = [
        e("back-squat", "Barbell back squat", .quadsGlutes, .barbell, [.quads, .glutes], [.hamstrings, .adductors, .lowerBack, .abs]),
        e("front-squat", "Barbell front squat", .quadsGlutes, .barbell, [.quads], [.glutes, .abs, .upperBack]),
        e("goblet-squat", "Goblet squat", .quadsGlutes, .dumbbell, [.quads, .glutes], [.abs]),
        e("leg-press", "Leg press", .quadsGlutes, .machine, [.quads, .glutes], [.hamstrings, .adductors]),
        e("hack-squat", "Hack squat machine", .quadsGlutes, .machine, [.quads], [.glutes]),
        e("smith-machine-squat", "Smith machine squat", .quadsGlutes, .smithMachine, [.quads, .glutes], [.hamstrings, .adductors]),
        e("bulgarian-split-squat", "Bulgarian split squat", .quadsGlutes, .dumbbell, [.quads, .glutes], [.hamstrings, .adductors], unilateral: true),
        e("walking-lunge", "Walking lunge", .quadsGlutes, .dumbbell, [.quads, .glutes], [.hamstrings, .adductors], unilateral: true),
        e("step-up", "Step-up", .quadsGlutes, .dumbbell, [.quads, .glutes], [.hamstrings], unilateral: true),
        e("leg-extension", "Leg extension", .quadsGlutes, .machine, [.quads]),
    ]

    static let hamstringsHips: [Exercise] = [
        e("deadlift", "Deadlift", .hamstringsHips, .barbell, [.hamstrings, .glutes, .lowerBack], [.quads, .upperBack, .traps, .forearms]),
        e("romanian-deadlift", "Romanian deadlift", .hamstringsHips, .barbell, [.hamstrings, .glutes], [.lowerBack, .forearms]),
        e("hip-thrust", "Barbell hip thrust", .hamstringsHips, .barbell, [.glutes], [.hamstrings]),
        e("hip-thrust-machine", "Hip thrust machine", .hamstringsHips, .machine, [.glutes], [.hamstrings]),
        e("glute-bridge", "Glute bridge", .hamstringsHips, .bodyweight, [.glutes], [.hamstrings], .bodyweightReps),
        e("seated-leg-curl", "Seated leg curl", .hamstringsHips, .machine, [.hamstrings]),
        e("lying-leg-curl", "Lying leg curl", .hamstringsHips, .machine, [.hamstrings]),
        e("nordic-hamstring-curl", "Nordic hamstring curl", .hamstringsHips, .bodyweight, [.hamstrings], [.glutes], .bodyweightReps),
        e("cable-pull-through", "Cable pull-through", .hamstringsHips, .cable, [.glutes, .hamstrings], [.lowerBack]),
        e("hip-abduction-machine", "Hip abduction machine", .hamstringsHips, .machine, [.abductors], [.glutes]),
        e("hip-adduction-machine", "Hip adduction machine", .hamstringsHips, .machine, [.adductors]),
        e("copenhagen-plank", "Copenhagen plank", .hamstringsHips, .bodyweight, [.adductors], [.obliques], .timed, unilateral: true),
    ]

    static let calvesShins: [Exercise] = [
        e("standing-calf-raise", "Standing calf raise", .calvesShins, .machine, [.calves]),
        e("seated-calf-raise", "Seated calf raise", .calvesShins, .machine, [.calves]),
        e("tibialis-raise", "Tibialis raise", .calvesShins, .bodyweight, [.shins], [], .bodyweightReps),
    ]

    static let core: [Exercise] = [
        e("plank", "Plank", .core, .bodyweight, [.abs], [.obliques], .timed),
        e("side-plank", "Side plank", .core, .bodyweight, [.obliques], [.abs, .abductors], .timed, unilateral: true),
        e("dead-bug", "Dead bug", .core, .bodyweight, [.abs], [.obliques], .bodyweightReps),
        e("bird-dog", "Bird dog", .core, .bodyweight, [.lowerBack, .abs], [.glutes], .bodyweightReps),
        e("pallof-press", "Pallof press", .core, .cable, [.obliques, .abs], [], unilateral: true),
        e("hanging-leg-raise", "Hanging leg raise", .core, .bodyweight, [.abs], [.forearms], .bodyweightReps),
        e("cable-crunch", "Cable crunch", .core, .cable, [.abs]),
        e("ab-crunch-machine", "Ab crunch machine", .core, .machine, [.abs]),
        e("ab-wheel", "Ab wheel roll-out", .core, .bodyweight, [.abs], [.lats], .bodyweightReps),
        e("farmers-carry", "Farmer's carry", .core, .dumbbell, [.forearms, .traps], [.upperBack, .abs, .obliques], .timed),
    ]

    static let power: [Exercise] = [
        e("box-jump", "Box jump", .power, .bodyweight, [.quads, .glutes], [.calves], .bodyweightReps),
        e("kettlebell-swing", "Kettlebell swing", .power, .kettlebell, [.glutes, .hamstrings], [.lowerBack, .forearms]),
        e("medicine-ball-throw", "Medicine ball throw", .power, .medicineBall, [.abs, .obliques], [.chest, .frontDelts]),
    ]
}
