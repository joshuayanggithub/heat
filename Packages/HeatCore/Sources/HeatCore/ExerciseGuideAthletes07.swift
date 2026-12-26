import Foundation

extension ExerciseGuide {
    static let athletes07: [String: ExerciseGuide] = [
        "inverted-row": ExerciseGuide(
            steps: ["Set a bar in a rack at about waist height.",
                    "Lie under the bar. Hold it with an overhand grip, a little wider than the shoulders.",
                    "Put the heels on the floor. Make the body straight from the heels to the head.",
                    "Pull the chest up to the bar. Keep the body straight.",
                    "Lower the body slowly until the arms are straight."],
            mistakes: ["The hips sag toward the floor. Tighten the glutes and the abdomen.",
                       "The chest stops far below the bar. Pull until the chest is near the bar.",
                       "The shoulders go up to the ears. Pull the shoulder blades down and back."],
            tips: ["To make it easier, set the bar higher or bend the knees.",
                   "To make it harder, set the bar lower.",
                   "The body turns around the heels. The hands do not move on the bar."]),
        "suspended-row-on-ball": ExerciseGuide(
            steps: ["Hang two straps with handles from a strong point above you.",
                    "Lie on the back under the handles. Hold one handle in each hand with straight arms.",
                    "Put the heels on a large ball. Lift the hips until the body is straight.",
                    "Pull the chest up to the hands. Keep the hips high and the ball still.",
                    "Lower the body slowly until the arms are straight."],
            mistakes: ["The hips sag toward the floor. Tighten the glutes and keep the body straight.",
                       "The elbows go out to the sides. Keep the elbows near the body.",
                       "The chest stops far from the hands. Pull until the hands are near the chest."],
            tips: ["To make it easier, do the row with the heels on the floor.",
                   "Move slowly. A fast movement makes the ball roll."]),
        "push-up-to-row": ExerciseGuide(
            steps: ["Put two dumbbells on the floor below the shoulders.",
                    "Hold the handles and go into a high plank. Put the feet wide.",
                    "Do one push-up. Keep the body straight.",
                    "Pull the left dumbbell up to the ribs. Keep the hips and the shoulders level.",
                    "Put the dumbbell down. Do the next row with the right arm."],
            mistakes: ["The hips sag toward the floor. Tighten the abdomen and the glutes.",
                       "The trunk turns open during the row. Keep the hips and the shoulders square to the floor.",
                       "The hips go up high. Keep the body in one straight line."],
            tips: ["Use dumbbells with flat sides, so that they do not roll.",
                   "Put the feet wider to make the row easier.",
                   "To make it easier, do the push-up with the knees on the floor."]),
    ]
}
