import Foundation

extension ExerciseGuide {
    static let athletes13: [String: ExerciseGuide] = [
        "donkey-kick": ExerciseGuide(
            steps: ["Go on the hands and knees. Put the hands under the shoulders and the knees under the hips.",
                    "Make the back flat and tighten the stomach.",
                    "Keep the left knee bent at 90 degrees. Push the left foot up toward the ceiling.",
                    "Stop when the thigh is level with the back. Squeeze the buttock for 1 second.",
                    "Lower the knee slowly until it is near the floor. Do all repetitions, then change sides."],
            mistakes: ["The lower back arches as the foot goes up. Lift the foot only as high as the flat back allows.",
                       "The hips turn to the side. Keep both hips level and pointed at the floor.",
                       "The knee opens and the leg kicks back straight. Keep the knee bent at 90 degrees."],
            tips: ["Push the foot up with the buttock, not with the lower back.",
                   "Move slowly. A pause at the top makes the buttock work more."]),
        "fire-hydrant": ExerciseGuide(
            steps: ["Go on the hands and knees. Put the hands under the shoulders and the knees under the hips.",
                    "Make the back flat and tighten the stomach.",
                    "Keep the left knee bent at 90 degrees. Lift the left knee out to the side.",
                    "Stop when the thigh is about level with the hip. Hold for 1 second.",
                    "Lower the knee slowly to the floor. Do all repetitions, then change sides."],
            mistakes: ["The hips turn open with the leg. Keep both hips pointed at the floor.",
                       "The lower back sags. Tighten the stomach and keep the back flat.",
                       "The knee opens and the foot swings out. Keep the knee bent at 90 degrees."],
            tips: ["Push the floor away with the right hand and the right knee. This keeps the trunk still.",
                   "A smaller lift with still hips is better than a high lift with turned hips."]),
        "vertical-climber": ExerciseGuide(
            steps: ["Stand on the two pedals and hold the two handles. Face the column.",
                    "Stand tall and keep the hips near the machine.",
                    "Push the right pedal down and pull the right handle down. The left knee and the right hand go up.",
                    "Then change: push the left pedal down. The right knee and the left hand go up.",
                    "Keep a smooth, even rhythm. Breathe all the time."],
            mistakes: ["The back becomes round. Keep the chest up and the back long.",
                       "The hips go far back from the machine. Keep the hips under the shoulders.",
                       "The steps are short and fast. Use the full range of the pedals."],
            tips: ["Push down with the leg more than you pull with the arms.",
                   "If the knees or the hips feel tight, make the steps shorter and go more slowly.",
                   "Start slowly. Make the rhythm faster only when the movement is smooth."]),
    ]
}
