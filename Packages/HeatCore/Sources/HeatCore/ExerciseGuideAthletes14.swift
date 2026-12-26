import Foundation

extension ExerciseGuide {
    static let athletes14: [String: ExerciseGuide] = [
        "sled-drag": ExerciseGuide(
            steps: ["Put on the belt or the harness. Attach the two straps to the front of the sled.",
                    "Walk forward until the straps are tight. The sled is behind you.",
                    "Lean the body forward from the ankles. Keep the back straight.",
                    "Push the floor back with strong steps. Swing the arms with the legs.",
                    "Walk for the set distance or time. Then stop and rest."],
            mistakes: ["The trunk stays upright. Lean forward from the ankles.",
                       "The lower back becomes round. Keep the chest up and the back long.",
                       "The head drops down. Look at the floor some steps in front of you."],
            tips: ["Push through the whole foot. Let the heel come up only at the end of the step.",
                   "Start with a light sled. Add weight when each step stays strong.",
                   "Keep the straps tight all the time. A slack strap pulls with a jerk."]),
        "cable-knee-drive": ExerciseGuide(
            steps: ["Attach a cuff to the left ankle. Attach the cuff to a low pulley behind you.",
                    "Stand on the right leg. The left foot is behind you and the cable is tight.",
                    "Stand tall with the chest over the hips. Bend the arms as in a sprint.",
                    "Drive the left knee forward and up to hip height. Swing the right arm forward.",
                    "Lower the leg slowly behind you. Do all repetitions, then change legs."],
            mistakes: ["The trunk leans back as the knee comes up. Keep the chest tall over the hips.",
                       "The knee stops below hip height. Lift the thigh until it is level with the hip.",
                       "The lower back becomes round at the top. Keep the spine long and tall."],
            tips: ["Pull the toes up when the knee comes up, as in a sprint step.",
                   "Hold a support lightly with one hand if your balance is not good.",
                   "Control the return. Do not let the cable pull the leg back fast."]),
    ]
}
