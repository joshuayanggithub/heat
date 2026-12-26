import Foundation

/// Exercises that came from the research on athletes (December 2026). Who did them, and how good the source is, is in the plans "From athletes" (PlanCatalog).
extension ExerciseCatalog {
    static let athleteLegs: [Exercise] = [
        e("trap-bar-deadlift", "Trap bar deadlift", .hamstringsHips, .barbell, [.glutes, .quads, .hamstrings], [.lowerBack, .traps, .forearms]),
        e("one-leg-dumbbell-deadlift", "One-leg dumbbell deadlift", .hamstringsHips, .dumbbell, [.hamstrings, .glutes], [.abductors, .lowerBack, .forearms], unilateral: true),
        e("box-squat", "Box squat", .quadsGlutes, .barbell, [.glutes, .quads], [.hamstrings, .adductors, .lowerBack, .abs]),
        e("reverse-lunge", "Reverse lunge", .quadsGlutes, .dumbbell, [.quads, .glutes], [.hamstrings, .adductors], unilateral: true),
        e("forward-lunge", "Forward lunge", .quadsGlutes, .bodyweight, [.quads, .glutes], [.hamstrings, .adductors], .bodyweightReps, unilateral: true),
        e("multi-planar-lunge", "Lunge in 3 directions", .quadsGlutes, .bodyweight, [.quads, .glutes], [.adductors, .abductors, .hamstrings], .bodyweightReps, unilateral: true),
        e("lateral-lunge", "Dumbbell side lunge", .quadsGlutes, .dumbbell, [.quads, .glutes, .adductors], [.abductors], unilateral: true),
        e("bodyweight-squat", "Body-weight squat", .quadsGlutes, .bodyweight, [.quads, .glutes], [.adductors], .bodyweightReps),
        e("donkey-kick", "Glute kick on hands and knees", .hamstringsHips, .bodyweight, [.glutes], [.hamstrings, .abs], .bodyweightReps, unilateral: true),
        e("fire-hydrant", "Fire hydrant (knee out to the side)", .hamstringsHips, .bodyweight, [.abductors, .glutes], [.abs], .bodyweightReps, unilateral: true),
        e("cable-knee-drive", "Cable knee drive", .hamstringsHips, .cable, [.quads], [.abs], unilateral: true),
    ]
    static let athleteUpper: [Exercise] = [
        e("inverted-row", "Inverted row (body row under a bar)", .back, .barbell, [.upperBack, .lats], [.biceps, .rearDelts, .traps, .glutes], .bodyweightReps),
        e("suspended-row-on-ball", "Strap row, feet on a ball", .back, .bodyweight, [.upperBack, .lats], [.biceps, .rearDelts, .glutes, .abs], .bodyweightReps),
        e("push-up-to-row", "Push-up to row on dumbbells", .chest, .dumbbell, [.chest, .upperBack], [.lats, .triceps, .abs, .obliques]),
        e("one-leg-curl-to-press", "Curl to press on one leg", .shoulders, .dumbbell, [.frontDelts, .biceps], [.sideDelts, .triceps, .abductors], unilateral: true),
        e("landmine-rotational-press", "Landmine press with a turn", .shoulders, .barbell, [.frontDelts, .obliques], [.chest, .triceps, .glutes], unilateral: true),
    ]
    static let athleteCore: [Exercise] = [
        e("cable-lateral-chop", "Cable chop, high to low", .core, .cable, [.obliques, .abs], [.lats, .glutes], unilateral: true),
        e("hanging-pelvic-tilt", "Hanging pelvic tilt", .core, .bodyweight, [.abs], [.forearms], .bodyweightReps),
        e("hanging-scissors", "Hanging scissors", .core, .bodyweight, [.abs], [.quads, .adductors, .forearms], .bodyweightReps),
        e("hanging-bicycle", "Hanging bicycle", .core, .bodyweight, [.abs], [.quads, .obliques, .forearms], .bodyweightReps),
        e("crunch", "Crunch", .core, .bodyweight, [.abs], [.obliques], .bodyweightReps),
        e("medicine-ball-sit-up", "Medicine ball sit-up", .core, .medicineBall, [.abs], [.obliques, .frontDelts]),
        e("sit-up-twist-throw", "Sit-up, twist and throw", .core, .medicineBall, [.abs, .obliques], [.chest, .frontDelts]),
        e("prone-back-raise", "Back raise on the floor", .core, .bodyweight, [.lowerBack], [.glutes, .upperBack], .bodyweightReps),
        e("low-leg-raise", "Low leg raise (6 inches)", .core, .bodyweight, [.abs], [.quads], .bodyweightReps),
        e("side-plank-knee-drive", "Side plank with a knee drive", .core, .bodyweight, [.obliques], [.abs, .abductors, .quads], .bodyweightReps, unilateral: true),
    ]
    static let athletePower: [Exercise] = [
        e("power-clean", "Power clean", .power, .barbell, [.glutes, .quads, .traps], [.hamstrings, .lowerBack, .calves, .upperBack]),
        e("hang-clean", "Hang clean", .power, .barbell, [.glutes, .traps, .quads], [.hamstrings, .calves, .upperBack]),
        e("jump-squat", "Jump squat", .power, .bodyweight, [.quads, .glutes], [.calves, .hamstrings], .bodyweightReps),
        e("floor-touch-squat-jump", "Squat jump from the floor", .power, .bodyweight, [.quads, .glutes], [.calves, .adductors], .bodyweightReps),
        e("split-squat-jump", "Split squat jump", .power, .bodyweight, [.quads, .glutes], [.calves, .hamstrings], .bodyweightReps),
        e("side-lunge-jump", "Side lunge with a jump", .power, .bodyweight, [.quads, .glutes, .adductors], [.abductors, .calves], .bodyweightReps, unilateral: true),
        e("skater-jump", "Skater jump (side to side)", .power, .bodyweight, [.glutes, .abductors, .quads], [.calves, .adductors], .bodyweightReps),
        e("one-leg-jump", "One-leg jump and stick", .power, .bodyweight, [.quads, .glutes], [.calves, .abductors], .bodyweightReps, unilateral: true),
        e("burpee", "Burpee", .power, .bodyweight, [.quads, .chest], [.abs, .triceps, .frontDelts, .calves], .bodyweightReps),
        e("medicine-ball-slam", "Medicine ball slam", .power, .medicineBall, [.abs, .lats], [.frontDelts, .glutes]),
        e("medicine-ball-overhead-jump", "Jump with a medicine ball overhead", .power, .medicineBall, [.quads, .glutes], [.calves, .frontDelts]),
        e("jump-rope", "Jump rope", .power, .bodyweight, [.calves], [.quads, .forearms], .timed),
        e("vertical-climber", "Vertical climber machine", .power, .machine, [.quads, .glutes], [.lats, .frontDelts, .abs, .calves], .timed),
        e("sled-drag", "Sled drag", .power, .machine, [.quads, .glutes], [.calves, .hamstrings], .timed),
    ]
}
