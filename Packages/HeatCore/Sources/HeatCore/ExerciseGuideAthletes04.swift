import Foundation

extension ExerciseGuide {
    static let athletes04: [String: ExerciseGuide] = [
        "lateral-lunge": ExerciseGuide(
            steps: ["Stand tall with the feet together. Hold a dumbbell in each hand at the sides.",
                    "Take a wide step to the left. Keep the toes of both feet forward.",
                    "Push the hips back and bend the left knee. Keep the right leg straight.",
                    "Let the dumbbells hang near the left foot. Keep the back straight and the chest up.",
                    "Push hard through the left foot and step back to the start. Then do the right side."],
            mistakes: ["The back becomes round. Keep the chest up and the back long.",
                       "The left knee falls in. Push the knee out over the toes.",
                       "The left heel comes up. Keep the whole foot flat on the floor."],
            tips: ["Push the hips back as in a sit. Do not only bend the knee.",
                   "Make the step smaller or go less deep if the knee or the groin hurts.",
                   "Learn the movement without dumbbells first."]),
        "side-lunge-jump": ExerciseGuide(
            steps: ["Stand tall with the feet at hip width. Hold the arms in front of the chest.",
                    "Take a wide step to the left. Push the hips back and bend the left knee.",
                    "Keep the right leg straight and the back straight.",
                    "Push off hard with the left foot and jump back to the centre.",
                    "Land softly on both feet with bent knees. Then do the next repetition."],
            mistakes: ["The back becomes round. Keep the chest up and the back long.",
                       "The knees fall in on the landing. Keep the knees over the toes.",
                       "The trunk leans far forward. Keep the chest above the hips."],
            tips: ["Land quietly. A quiet landing is a soft landing.",
                   "Do a slow lateral lunge first if the jump hurts the knee or you lose balance.",
                   "Stop the set when the landings become hard or slow."]),
        "bodyweight-squat": ExerciseGuide(
            steps: ["Stand with the feet at shoulder width. Turn the toes out a little.",
                    "Lift the arms forward to shoulder height.",
                    "Push the hips back and down. Keep the chest up.",
                    "Go down until the thighs are about parallel to the floor.",
                    "Push through the whole foot and stand up tall."],
            mistakes: ["The knees fall in. Push the knees out over the toes.",
                       "The heels come up. Keep the whole foot flat on the floor.",
                       "The lower back becomes round. Stop a little higher and keep the back long."],
            tips: ["Keep the arms forward. They help you keep your balance.",
                   "Squat to a box or a chair if a deep squat hurts the knees.",
                   "Go down slowly and stand up with control."]),
    ]
}
