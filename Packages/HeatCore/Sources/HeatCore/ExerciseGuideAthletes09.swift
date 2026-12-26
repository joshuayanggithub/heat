import Foundation

extension ExerciseGuide {
    static let athletes09: [String: ExerciseGuide] = [
        "medicine-ball-slam": ExerciseGuide(
            steps: ["Stand with the feet shoulder-width apart. Hold the medicine ball at the chest with both hands.",
                    "Lift the ball overhead with nearly straight arms. Come up on the toes a little.",
                    "Pull the ball down hard and throw it to the floor just in front of the feet.",
                    "Bend the hips and the knees as you throw. Keep the back straight.",
                    "Catch the ball on the bounce, or squat and pick it up. Then start the next repetition."],
            mistakes: ["The lower back becomes round. Bend at the hips and keep the chest up.",
                       "Only the arms throw. Pull the ball down with the trunk and the hips too.",
                       "The ball lands far in front. Throw it to the floor just in front of the feet."],
            tips: ["Use a soft slam ball that does not bounce high.",
                   "Breathe out hard as you throw the ball down.",
                   "Throw more slowly and with less force if the back or the shoulders hurt."]),
        "medicine-ball-overhead-jump": ExerciseGuide(
            steps: ["Stand with the feet hip-width apart. Hold the medicine ball overhead with both hands.",
                    "Bend the knees and the hips quickly. Bring the ball down to the waist.",
                    "Jump straight up. Push the ball up overhead as high as you can.",
                    "Land softly on the balls of the feet. Bend the knees and the hips to absorb the landing.",
                    "Stop for a moment after each landing. Then do the next jump."],
            mistakes: ["The knees fall in. Keep the knees over the toes.",
                       "The landing is stiff, with straight legs. Bend the knees and the hips when you land.",
                       "The ball stays low in the jump. Reach the ball fully overhead at the top."],
            tips: ["Use a light ball. The height of the jump is more important than the weight.",
                   "Make the dip smaller and jump lower if the knees hurt.",
                   "Reach for a target on a wall to give the jump a clear aim."]),
        "jump-rope": ExerciseGuide(
            steps: ["Hold one handle in each hand. Put the rope behind the heels.",
                    "Keep the elbows near the sides. Turn the rope with the wrists.",
                    "Jump over the rope when it comes to the feet.",
                    "Make small, quick jumps on the balls of the feet. Keep the knees soft.",
                    "Land quietly and keep the same rhythm."],
            mistakes: ["The jumps are too high. Jump only high enough for the rope to go under the feet.",
                       "The arms make big circles. Keep the elbows near the sides and turn the wrists.",
                       "The heels hit the floor. Land on the balls of the feet."],
            tips: ["Jump on a soft floor or a mat, not on concrete.",
                   "Make the sets shorter and rest more often if the calves or the shins hurt."]),
    ]
}
