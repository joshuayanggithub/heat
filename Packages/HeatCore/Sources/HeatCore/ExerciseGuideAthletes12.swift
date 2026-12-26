import Foundation

extension ExerciseGuide {
    static let athletes12: [String: ExerciseGuide] = [
        "prone-back-raise": ExerciseGuide(
            steps: ["Lie face down on a mat. Put the arms forward on the floor, a little wider than the shoulders.",
                    "Keep the legs long on the floor and point the toes back.",
                    "Look at the floor. Lift the chest and the arms a small distance off the floor.",
                    "Hold the top position for a short time.",
                    "Lower the chest and the arms slowly to the floor."],
            mistakes: ["The head lifts and the neck bends back. Look at the floor and keep the neck long.",
                       "The chest goes up too high and the lower back arches strongly. Lift only a little.",
                       "The legs come off the floor. Keep the hips and the legs on the mat."],
            tips: ["Squeeze the glutes lightly to keep the hips on the floor.",
                   "Feel the muscles next to the spine and between the shoulder blades work.",
                   "To make it easier, keep the arms along the sides of the body."]),
        "low-leg-raise": ExerciseGuide(
            steps: ["Lie on the back on a mat. Put the arms along the sides with the palms down.",
                    "Press the lower back gently into the floor.",
                    "Lift both straight legs until the heels are about 6 inches above the floor.",
                    "Lift the legs a little higher, then lower them slowly to the start height.",
                    "Do not let the heels touch the floor between repetitions."],
            mistakes: ["The lower back arches off the floor. Press it down, or keep the legs a little higher.",
                       "The heels touch the floor. Stop each repetition just above the floor.",
                       "The knees bend. Keep the legs long and together."],
            tips: ["Breathe out as the legs go up.",
                   "If the lower back lifts, bend the knees a little to make it easier.",
                   "Put the hands under the hips for more support."]),
        "side-plank-knee-drive": ExerciseGuide(
            steps: ["Lie on one side. Put the forearm on the floor with the elbow below the shoulder.",
                    "Lift the hips until the body is in a straight line from the head to the feet.",
                    "Pull the top knee forward toward the chest.",
                    "Push the top leg back until it is long and in line with the body.",
                    "Do all repetitions, then change sides."],
            mistakes: ["The hips drop toward the floor. Keep them up in a straight line.",
                       "The hips go back when the knee comes forward. Push the bottom hip forward.",
                       "The chest turns toward the floor. Keep the chest open to the side."],
            tips: ["Move the leg slowly. The hips and the shoulders stay still.",
                   "To make it easier, put the bottom knee on the floor.",
                   "Breathe out as the knee comes forward."]),
    ]
}
