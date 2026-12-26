import Foundation

extension ExerciseGuide {
    static let athletes08: [String: ExerciseGuide] = [
        "one-leg-curl-to-press": ExerciseGuide(
            steps: ["Hold a dumbbell in each hand at your sides, with the palms toward the body.",
                    "Stand on the left leg. Lift the right foot a little off the floor and keep that knee bent.",
                    "Curl both dumbbells to the shoulders. Keep the elbows near the body.",
                    "Press both dumbbells straight up until the arms are almost straight.",
                    "Lower them to the shoulders, then to the sides. Do all repetitions, then change legs."],
            mistakes: ["The lower back arches at the top. Tighten the abs and the glutes.",
                       "The hip drops on the side of the free leg. Push the standing hip up and keep the hips level.",
                       "The free foot touches the floor. Lift it again and use lighter dumbbells."],
            tips: ["Look at a point on the floor in front of you. This helps the balance.",
                   "Keep a small bend in the standing knee.",
                   "If you lose the balance, start with the free toes lightly on the floor."]),
        "landmine-rotational-press": ExerciseGuide(
            steps: ["Put one end of a barbell in a landmine hinge on the floor.",
                    "Stand with the feet wide. Hold the other end with both hands at the right hip.",
                    "Turn the hips and the trunk to the left. Let the right foot turn on the ball of the foot.",
                    "At the same time, press the bar up and across until it is above the left shoulder.",
                    "Lower the bar to the right hip with control. Do all repetitions, then change sides."],
            mistakes: ["Only the arms move. Turn the hips and the trunk with the press.",
                       "The back heel stays flat. Let the back foot turn on the ball of the foot.",
                       "The lower back arches at the top. Keep the ribs down and the trunk tall."],
            tips: ["Start the movement with the hips. The arms finish it.",
                   "Tighten the glutes and the abs before each repetition."]),
        "cable-lateral-chop": ExerciseGuide(
            steps: ["Set a cable pulley high. Stand side-on to it, with the feet a little wider than the shoulders.",
                    "Hold the handle with both hands, high on the side of the machine.",
                    "Push the hips back a little and keep the chest up.",
                    "Pull the handle down and across the body to the other hip. Turn the trunk as you pull.",
                    "Let the handle go back up slowly. Do all repetitions, then change sides."],
            mistakes: ["Only the arms move. Turn the trunk as you pull.",
                       "The back becomes round at the bottom. Keep the chest up and the back long.",
                       "The handle goes back up fast. Return it slowly, with control."],
            tips: ["Pull mostly with the arm that is far from the machine.",
                   "Look at a point in front of you. Keep the head still."]),
    ]
}
