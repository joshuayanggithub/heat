import Foundation

/// How to do one exercise: the text of the "How to do it" page. The movement of the figure is in `<exercise id>.motion`.
public struct ExerciseGuide: Equatable, Sendable {
    public var steps: [String]
    public var mistakes: [String]
    /// What to feel and think of, so that the correct muscles do the work.
    public var tips: [String]

    public static let all: [String: ExerciseGuide] = [
        "back-squat": ExerciseGuide(
            steps: ["Put the bar on the upper back, not on the neck. Hold it a little wider than the shoulders and pull the shoulder blades together.",
                    "Stand with the feet about shoulder width apart and the toes turned out a little.",
                    "Breathe in and make the trunk tight. Bend the hips and the knees at the same time.",
                    "Go down until the hip joint is at the height of the knee, or as low as you can with a flat back.",
                    "Push the floor away and stand up. The bar moves straight up and down over the middle of the foot."],
            mistakes: ["The knees fall in. Keep each knee in line with its toes.",
                       "The heels come up. Keep the full foot on the floor.",
                       "The lower back becomes round at the bottom. Stop a little higher.",
                       "The hips go up faster than the chest on the way up."],
            tips: ["Push the knees out over the toes to feel the glutes.",
                   "Feel the weight on the full foot: heel, big toe and little toe.",
                   "Go down slowly (2 seconds). The front of the thighs must feel tight at the bottom."]),
        "dumbbell-bench-press": ExerciseGuide(
            steps: ["Lie on the bench with the head, upper back and hips on it, and the feet flat on the floor.",
                    "Hold the dumbbells above the shoulders with straight arms. Pull the shoulder blades together and down.",
                    "Lower the dumbbells to the sides of the chest. The upper arms point down and out, about 60 degrees from the trunk.",
                    "Stop when the elbows are a little below the shoulders.",
                    "Push up and a little in until the arms are almost straight."],
            mistakes: ["The elbows point straight out to the sides. This puts more load on the shoulders.",
                       "The wrists bend back. Keep each dumbbell directly above its elbow.",
                       "The shoulders roll forward at the top.",
                       "The hips come off the bench."],
            tips: ["Think of moving the upper arms together, not of pushing the hands up.",
                   "Feel the chest get longer on the way down.",
                   "Keep the shoulder blades on the bench for the full set."]),
        "lat-pulldown": ExerciseGuide(
            steps: ["Set the pad so that it holds the thighs down. Put the feet flat on the floor.",
                    "Hold the bar a little wider than the shoulders with the palms forward.",
                    "Start with long arms. First pull the shoulders down, then bend the elbows.",
                    "Pull the bar to the top of the chest. Lean back only a little.",
                    "Let the bar go up slowly until the arms are long again."],
            mistakes: ["The trunk swings back to move the weight. Use less weight.",
                       "The bar goes behind the neck.",
                       "The shoulders go up to the ears at the bottom.",
                       "The movement stops before the arms are long at the top."],
            tips: ["Pull with the elbows, toward the back pockets. The hands are only hooks.",
                   "Stop for 1 second at the bottom and feel the sides of the back.",
                   "If you feel mostly the biceps, hold the bar less tightly and use less weight."]),
    ]
}

public extension Exercise {
    var guide: ExerciseGuide? { ExerciseGuide.all[id] ?? ExerciseGuide.text[id] }
}
