import Foundation

extension ExerciseGuide {
    static let athletes11: [String: ExerciseGuide] = [
        "crunch": ExerciseGuide(
            steps: ["Lie on the back on a mat. Bend the knees and put the feet flat on the floor.",
                    "Put the arms along the body, with the hands a little above the floor.",
                    "Tighten the abdominal muscles. Push the lower back gently into the floor.",
                    "Curl the head, the shoulders and the upper back up. The lower back stays on the floor.",
                    "Hold for 1 second. Then lower the shoulders slowly to the floor."],
            mistakes: ["The lower back comes off the floor. Lift only the shoulders and the upper back.",
                       "The chin pushes onto the chest. Keep a space the size of a fist below the chin.",
                       "The movement goes too fast. Go up and down with control."],
            tips: ["Breathe out as you curl up.",
                   "Think of bringing the ribs toward the hips.",
                   "Look at a point above the knees."]),
        "medicine-ball-sit-up": ExerciseGuide(
            steps: ["Lie on the back on a mat. Bend the knees and put the feet flat on the floor.",
                    "Hold a medicine ball with both hands against the chest.",
                    "Tighten the abdominal muscles. Curl the trunk up until you sit upright.",
                    "At the top, push the ball straight up above the head.",
                    "Bring the ball back to the chest. Lower the back slowly to the floor."],
            mistakes: ["The back drops to the floor fast. Lower it slowly, with control.",
                       "The ball goes forward, not up. Push the ball straight up above the head.",
                       "The lower back arches at the top. Tighten the abdominal muscles and keep the ribs down."],
            tips: ["Start with a light ball. A heavy ball pulls the back down fast.",
                   "Breathe out as you sit up.",
                   "If the full sit-up is too hard, keep the ball at the chest."]),
        "sit-up-twist-throw": ExerciseGuide(
            steps: ["Sit on the floor with the knees bent and the feet flat. Face a partner or a solid wall.",
                    "Catch the ball with both hands and bring it to the chest.",
                    "Lower the back slowly to the floor. Keep the ball at the chest.",
                    "Sit up again. Turn the trunk to one side, then to the other side, with the ball.",
                    "Turn back to the middle and throw the ball forward to the partner or the wall."],
            mistakes: ["Only the arms move in the turn. Turn the chest and the shoulders with the ball.",
                       "The feet come off the floor. Keep the feet flat, or put them under a support.",
                       "The back becomes very round at the top. Sit tall with the chest up."],
            tips: ["Start with a light ball and slow throws.",
                   "Breathe out as you throw.",
                   "Without a partner, throw the ball against a solid wall."]),
    ]
}
