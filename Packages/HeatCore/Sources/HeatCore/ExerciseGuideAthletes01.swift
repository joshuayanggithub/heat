import Foundation

extension ExerciseGuide {
    static let athletes01: [String: ExerciseGuide] = [
        "trap-bar-deadlift": ExerciseGuide(
            steps: ["Stand in the middle of the trap bar. Put the feet hip width apart.",
                    "Push the hips back and bend the knees. Hold the side handles in the middle.",
                    "Keep the chest up and the back flat. Look at the floor a short distance in front of you.",
                    "Push the floor away with the feet. Push the hips forward until you stand tall.",
                    "Lower the bar the same way. Push the hips back first, then bend the knees."],
            mistakes: ["The lower back becomes round. Keep the chest up and the back flat.",
                       "The knees fall in. Push the knees out over the toes.",
                       "The heels come up. Push the floor away with the whole foot."],
            tips: ["Hold each handle in the middle. Then the bar does not tilt.",
                   "Squeeze the glutes at the top. Do not lean back.",
                   "If the back becomes round at the bottom, use the high handles."]),
        "one-leg-dumbbell-deadlift": ExerciseGuide(
            steps: ["Stand on the left leg. Hold a dumbbell in the right hand.",
                    "Bend the left knee a little. Keep this bend during the movement.",
                    "Push the hips back and tilt the trunk forward. Move the right leg straight back.",
                    "Lower the dumbbell until the trunk and the right leg are almost level. Keep the hips square.",
                    "Push the left hip forward to stand tall. Do all repetitions, then change sides."],
            mistakes: ["The hips turn open. Point both hip bones at the floor.",
                       "The free leg bends and drops. Keep it straight and in line with the trunk.",
                       "The back becomes round. Keep the chest long and the back flat."],
            tips: ["Look at the floor a short distance in front of the foot.",
                   "If you lose balance, touch a wall with the free hand."]),
        "box-squat": ExerciseGuide(
            steps: ["Put a box behind you. Put the bar on the upper back and hold it tightly.",
                    "Stand a short distance in front of the box. Put the feet a little wider than the shoulders.",
                    "Push the hips back and down. Keep the shins almost vertical.",
                    "Sit lightly on the box. Keep the brace and the back flat.",
                    "Push the feet into the floor and stand up."],
            mistakes: ["The trunk rocks back on the box. Keep the trunk still while you sit.",
                       "The knees fall in. Push the knees out over the toes.",
                       "The lower back becomes round on the box. Keep the brace and the chest up."],
            tips: ["Do not drop onto the box. Touch it as lightly as possible.",
                   "If you cannot keep the back flat, use a higher box. Use a lower box when the movement becomes easy."]),
    ]
}
