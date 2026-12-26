import Foundation

extension ExerciseGuide {
    static let athletes06: [String: ExerciseGuide] = [
        "skater-jump": ExerciseGuide(
            steps: ["Stand on the right leg with the knee and the hip a little bent.",
                    "Push off hard to the left side from the right foot.",
                    "Land softly on the left foot. Bend the knee and the hip to absorb the landing.",
                    "Let the right foot swing behind the left ankle. Do not put it on the floor.",
                    "Push off from the left foot and jump back to the right foot."],
            mistakes: ["The knee falls in on the landing. Keep the knee in line with the toes.",
                       "The landing is stiff with a straight knee. Bend the hip and the knee when the foot touches the floor.",
                       "The back becomes round. Keep the chest up and the back long."],
            tips: ["Swing the arms across the body to help the jump.",
                   "Stop for a short time on each landing before you jump again.",
                   "Make the jumps shorter and slower if the knees hurt or you cannot control the landing."]),
        "one-leg-jump": ExerciseGuide(
            steps: ["Stand on the left leg. Lift the right foot a little behind you.",
                    "Bend the left hip and knee and swing the arms back.",
                    "Swing the arms forward and jump up and a little forward from the left foot.",
                    "Land softly on the same foot. Bend the knee and the hip, with the knee over the toes.",
                    "Hold the landing until you are fully still. Then hop back to the start and do the next repetition."],
            mistakes: ["The knee falls in on the landing. Push the knee out over the toes.",
                       "The landing is stiff with a straight knee. Bend the hip and the knee when the foot touches the floor.",
                       "The hips drop on the side of the free leg. Keep the hips level."],
            tips: ["Start with small jumps. Make them longer only when each landing is still.",
                   "Make the jump smaller, or jump on two feet, if you cannot hold the landing or the knee hurts.",
                   "Do all repetitions on the left leg, then do the same number on the right leg."]),
        "burpee": ExerciseGuide(
            steps: ["Stand tall with the feet at hip width.",
                    "Bend the knees and the hips and put the hands flat on the floor in front of the feet.",
                    "Jump the feet back to a plank. The body is in one straight line.",
                    "Jump the feet forward again, near the hands.",
                    "Stand up and jump straight up with the arms above the head. Land softly and start again."],
            mistakes: ["The hips drop in the plank. Tighten the stomach and keep the body in one line.",
                       "The lower back becomes round when the hands go to the floor. Bend the knees more and keep the chest up.",
                       "The landing is hard and loud. Land on the balls of the feet and bend the knees."],
            tips: ["Keep a steady speed that you can continue for the full set.",
                   "To make it easier, step the feet back and forward, and do not jump.",
                   "Breathe out when you jump up."]),
    ]
}
