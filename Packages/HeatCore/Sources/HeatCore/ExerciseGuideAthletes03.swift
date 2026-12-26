import Foundation

extension ExerciseGuide {
    static let athletes03: [String: ExerciseGuide] = [
        "reverse-lunge": ExerciseGuide(
            steps: ["Stand tall with the feet together. Hold a dumbbell in each hand at the sides.",
                    "Take a long step back with one leg. Put the ball of the back foot on the floor.",
                    "Bend both knees until the back knee is just above the floor.",
                    "Keep the trunk upright and the front shin almost vertical.",
                    "Push through the front heel and bring the back foot forward to the start."],
            mistakes: ["The step back is too short, so the front knee moves far forward. Take a longer step back.",
                       "The front knee falls in. Keep it in line with the toes.",
                       "The trunk leans far forward. Keep the chest up."],
            tips: ["Do all repetitions on one leg, then change legs.",
                   "Feel the front thigh and the glute of the front leg work.",
                   "If the knee hurts or the balance is poor, go down less or do the lunge without dumbbells."]),
        "forward-lunge": ExerciseGuide(
            steps: ["Stand tall with the feet hip-width apart. Put the hands on the hips.",
                    "Take a long step forward with one leg.",
                    "Bend both knees until the back knee is just above the floor.",
                    "Push hard through the front foot and step back to the start.",
                    "Change legs after each repetition, or after each set."],
            mistakes: ["The step is too short, so the front heel comes up. Take a longer step.",
                       "The front knee falls in. Keep it in line with the toes.",
                       "The trunk leans far forward. Keep the chest up."],
            tips: ["Put the front heel down first, then the full foot.",
                   "Keep the weight between the front heel and the middle of the foot.",
                   "If the knee hurts, make the step shorter and go down less."]),
        "multi-planar-lunge": ExerciseGuide(
            steps: ["Stand tall with the feet hip-width apart. Put the hands on the hips.",
                    "Lunge forward with one leg. Then push back to standing.",
                    "Lunge with the same leg at an angle of 45 degrees. Then push back to standing.",
                    "Lunge with the same leg straight to the side and keep the other leg straight. Then push back to standing.",
                    "Do all three directions on one leg, then change legs."],
            mistakes: ["The front knee falls in. Keep it in line with the toes of the stepping foot.",
                       "The trunk leans far forward. Keep the chest up.",
                       "The heel of the straight leg comes up in the side lunge. Keep that foot flat on the floor."],
            tips: ["Turn the stepping foot in the direction of the step.",
                   "Feel the inner thigh of the straight leg stretch in the side lunge.",
                   "If the knee hurts or the balance is poor, make the steps shorter and go down less."]),
    ]
}
