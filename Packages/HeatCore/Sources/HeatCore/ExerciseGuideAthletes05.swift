import Foundation

extension ExerciseGuide {
    static let athletes05: [String: ExerciseGuide] = [
        "jump-squat": ExerciseGuide(
            steps: ["Stand with the feet about shoulder width apart. Let the arms hang at the sides.",
                    "Bend the hips and the knees quickly until the thighs are almost level with the floor. Swing the arms back.",
                    "Push the floor away hard and jump straight up as high as possible.",
                    "Swing the arms forward and up as you jump.",
                    "Land softly on the front of the feet, then on the full foot. Bend the knees into the next squat."],
            mistakes: ["The knees fall in on the landing. Keep them in line with the toes.",
                       "The trunk leans far forward at the bottom. Keep the chest up and the back straight.",
                       "The landing is stiff with straight legs. Bend the hips and the knees when the feet touch the floor."],
            tips: ["Do few repetitions and make each jump fast and high.",
                   "Land quietly. A quiet landing is a soft landing.",
                   "If the knees hurt or the landing is not soft, make the squat less deep and the jump lower."]),
        "floor-touch-squat-jump": ExerciseGuide(
            steps: ["Stand with the feet a little wider than the shoulders. Turn the toes out a little.",
                    "Squat down deep. Keep the chest up and the back straight.",
                    "Put the hands on the floor between the feet.",
                    "Push the floor away hard and jump straight up. Swing the arms up above the head.",
                    "Land softly with bent knees. Go down again to the floor."],
            mistakes: ["The lower back becomes round when the hands go to the floor. Bend the knees more and keep the chest up.",
                       "The knees fall in. Push them out in line with the toes.",
                       "The heels come up in the deep squat. Keep the full foot on the floor."],
            tips: ["The hands only touch the floor. The legs do the work.",
                   "Rest between sets. Each jump must be fast.",
                   "If you cannot touch the floor with a straight back, touch the shins or a low box."]),
        "split-squat-jump": ExerciseGuide(
            steps: ["Stand in a long step. The left foot is in front and the right heel is up.",
                    "Bend both knees until the back knee is near the floor. Keep the trunk upright.",
                    "Jump straight up hard. Swing the arms up.",
                    "Change the legs in the air. Land softly with the right foot in front.",
                    "Go down into the split squat again. Jump and change the legs back."],
            mistakes: ["The front knee falls in on the landing. Keep it in line with the toes.",
                       "The trunk leans far forward. Keep the chest up and the hips under the shoulders.",
                       "The back knee hits the floor. Stop the knee a little above the floor."],
            tips: ["Land with the feet hip width apart, not on one line.",
                   "Do few repetitions with good height and soft landings.",
                   "If the landing is not stable, make the jump smaller or do split squats without a jump."]),
    ]
}
