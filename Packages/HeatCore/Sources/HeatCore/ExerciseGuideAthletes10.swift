import Foundation

extension ExerciseGuide {
    static let athletes10: [String: ExerciseGuide] = [
        "hanging-pelvic-tilt": ExerciseGuide(
            steps: ["Hang from a high bar with the arms straight.",
                    "Let the legs hang straight down. Stop the body from swinging.",
                    "Use the abs to curl the pelvis forward and up.",
                    "Let the legs move a little to the front. Keep them straight.",
                    "Lower the pelvis slowly to the start position."],
            mistakes: ["The body swings. Stop the swing before each repetition.",
                       "The knees bend and the legs lift high. Keep the legs straight and make the movement small.",
                       "The shoulders go up to the ears. Pull the shoulders down a little."],
            tips: ["Think of bringing the pubic bone toward the navel.",
                   "Breathe out as you curl the pelvis up."]),
        "hanging-scissors": ExerciseGuide(
            steps: ["Hang from a high bar with the arms straight.",
                    "Raise both straight legs to about hip height.",
                    "Cross one leg over the other leg.",
                    "Open the legs, then cross them the other way.",
                    "Continue in turn. Keep the legs up and the body still."],
            mistakes: ["The legs drop below hip height. Lift them again, or do shorter sets.",
                       "The knees bend. Keep the legs straight.",
                       "The body swings. Make the leg movement smaller and slower."],
            tips: ["If you cannot keep the legs at hip height, do the movement with the legs lower.",
                   "Breathe evenly. Do not hold the breath."]),
        "hanging-bicycle": ExerciseGuide(
            steps: ["Hang from a high bar with the arms straight.",
                    "Stop the body from swinging.",
                    "Bring one knee up toward the chest.",
                    "At the same time, let the other leg go straight down.",
                    "Change legs in a smooth cycling movement."],
            mistakes: ["The body swings. Move the legs more slowly and keep the trunk still.",
                       "The knee does not come up high. Bring each knee up to about hip height or higher.",
                       "The shoulders go up to the ears. Pull the shoulders down a little."],
            tips: ["Think of riding a bicycle in the air.",
                   "If it is too hard, do fewer cycles and rest more."]),
    ]
}
