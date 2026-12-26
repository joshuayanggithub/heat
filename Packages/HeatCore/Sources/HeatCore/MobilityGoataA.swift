import Foundation

// GOATA moves, part A (see the note in MobilityTags: a coaching style; no study tests it).
// The text shows forms that are easier for an injured knee: rock only until the hips are just behind the knees
// (a knee bend of about 90 to 100 degrees), a block under the seat in the heel-out sit, a cushion under the hip in
// the bow hip stretch, and pads and a small range for all kneeling moves.
// Source tags (full addresses in GoataNote.sources and in the research notes):
//   PEP = "Ground Based GOATA Warm-Up", The Athletic Recode System (a coach's routine, 2019)
//   MEL = Erik Melgaard training blog (a coach who teaches GOATA)
//   MIT = Phillip Mitchell DPT, "Move pain free with GOATA"
//   NB  = Nick Ball training, bow hip stretch (video caption)
//   FORUM = an anonymous forum guide (weak source; used only for a dose)
extension MobilityCatalog {
    private static let goataAKneeRule = "Knee rule: stop the move if the knee has pain, swelling, locking or a feeling of giving way. Speak to a physiotherapist or doctor if this continues."

    static let goataA: [MobilityMove] = [
        // Source: PEP exercise 1, MEL ("child rockers"), FORUM. Dose: PEP, 20 each set. sets 2 = FORUM (2 x 20).
        // secondsPerRep 3 is our choice (slow rock).
        reps("goata-child-rocker", "GOATA child rocker", [.hip, .ankle], stretched: [.glutes, .quads, .shins], worked: [.abs, .lowerBack],
             reps: 20, sets: 2, perSide: false, secondsPerRep: 3,
             steps: ["Go on your hands and knees on a mat. Put a soft pad under the knees.",
                     "Keep the knees about a fist apart. Put the tops of the feet on the floor and turn the heels out, away from each other.",
                     "Put the hands on the floor in front of the shoulders. Move the hips a little in front of the knees.",
                     "Make the back long. Keep the head and the chest up.",
                     "Slowly rock the hips back. Stop when the hips are just behind the knees, at a knee bend of about 90 degrees.",
                     "Rock forward to the start. Do all repetitions."],
             mistakes: ["The lower back rounds and the tail tucks under. Keep the tail back and the chest up. Rock less far.",
                        "The heels fall in toward each other. Turn the heels out again before the next rock.",
                        "You rock back to sit on the heels. For now, stop when the hips are just behind the knees."],
             tips: [goataAKneeRule,
                    "Feel the hips move back while the back stays long. You can feel a light stretch on the front of the thighs and ankles.",
                    "Harder: when the knee is pain-free for some weeks, rock a little farther. Add range slowly over weeks."]),
        // Source: PEP exercise 2, MEL ("toe tuck child rockers"). Dose: PEP, 20 each set. sets 2 and secondsPerRep 3 are our choice.
        reps("goata-rocker-toes-tucked", "GOATA rocker, toes tucked", [.ankle, .hip], stretched: [.calves, .quads], worked: [.abs, .lowerBack],
             reps: 20, sets: 2, perSide: false, secondsPerRep: 3,
             steps: ["Go on your hands and knees on a mat. Put a soft pad under the knees.",
                     "Tuck the toes under, so that the heels are up. Turn the heels out, away from each other.",
                     "Spread the toes. Push the outer edge of the front of the foot down.",
                     "Put the hands in front of the shoulders. Move the hips a little in front of the knees. Keep the head and the chest up.",
                     "Slowly rock the hips back until they are just behind the knees. Then rock forward to the start."],
             mistakes: ["The weight rolls onto the big-toe side of the foot. Push the outer edge of the foot down.",
                        "The heels fall in toward each other. Turn the heels out again.",
                        "You sit back on the heels with a round back. Stop when the hips are just behind the knees and keep the back long."],
             tips: [goataAKneeRule,
                    "Feel a stretch under the toes and the ball of the foot.",
                    "Easier: put less weight on the feet and more on the hands. Harder: hold each rock back for 2 seconds."]),
        // Source: PEP exercise 5 ("GOATA S corners"), MIT ("side-to-side rocker"). Dose: MIT, 2 sets of 20 for each side;
        // here one repetition = one sway to the left and one to the right. secondsPerRep 4 is our choice.
        reps("goata-side-rocker", "GOATA side-to-side rocker", [.hip, .back], stretched: [.glutes, .adductors], worked: [.obliques, .abs],
             reps: 20, sets: 2, perSide: false, secondsPerRep: 4,
             steps: ["Go on your hands and knees on a mat. Put a soft pad under the knees.",
                     "Keep the knees about a fist apart. Turn the heels out, away from each other.",
                     "Move the hips back a little, until they are just behind the knees. Keep the tail back and the chest up.",
                     "Slowly sway the hips to the left, over the left knee. Then sway them to the right, over the right knee.",
                     "Keep the hips high and the sway small. Do all repetitions."],
             mistakes: ["The lower back bends to the side but the hips do not move. Move the hips, and keep the chest in the middle.",
                        "The heels fall in toward each other. Turn the heels out again.",
                        "You move fast. Take about 2 seconds for each side."],
             tips: [goataAKneeRule,
                    "Feel the hip on the loaded side turn and open.",
                    "Harder: sway a little wider, or move more slowly. Keep the hips high to protect the knees."]),
        // Source: MIT ("seiza sitting position"), FORUM ("heel out sit"); "heel away" is a GOATA deck term.
        // Dose: 45 s, 2 sets from FORUM only (weak source); MIT gives no time.
        hold("goata-heel-out-seiza", "GOATA heel-out sit on a block", [.ankle, .knee], stretched: [.shins, .quads], worked: [.lowerBack],
             seconds: 45, sets: 2, perSide: false,
             steps: ["Put a firm block or two thick cushions on a mat. Kneel with the block between the lower legs.",
                     "Put the tops of the feet on the floor. Turn the heels out and bring the big toes near each other.",
                     "Slowly sit down on the block. Do not sit on the heels.",
                     "Keep the hips behind the ribs. Make the back tall and reach up with the head.",
                     "Breathe slowly and hold."],
             mistakes: ["The arches flatten and the inner ankle bones drop. Turn the heels out a little more.",
                        "The back slumps. Sit tall and pull the elbows in gently to the sides.",
                        "You remove the block while the knee hurts. Keep the seat high. Make it lower only after weeks without pain."],
             tips: [goataAKneeRule,
                    "Feel a stretch on the front of the ankles and the thighs.",
                    "Easier: use a higher block. If the knee still hurts, do not do this move."]),
        // Source: MIT, MEL, NB ("head over knee"); like the pigeon in PEP exercise 6.
        // Dose: MIT, hold 40 to 45 s each side (MEL: 30 s to start). sets 2 is our choice.
        hold("goata-bow-hip", "GOATA bow hip stretch", [.hip, .groin], stretched: [.glutes, .abductors, .quads], worked: [.obliques],
             seconds: 40, sets: 2, perSide: true,
             steps: ["Start on your hands and knees on a mat. Put a cushion next to the right knee.",
                     "Move the right knee forward, under the chest. Put the right foot near the left hip, close to the body.",
                     "Move the left leg back. Keep the left knee down and turn the left heel out.",
                     "Lower the right hip onto the cushion. Move the hands to the sides of the right knee, so that the head is over the knee.",
                     "Turn the chest toward the right knee and sit back into the right hip. Hold, then change sides."],
             mistakes: ["The hips drop to one side and twist. Put a higher cushion under the front hip.",
                        "The back rounds. Make the chest long and move it toward the knee.",
                        "The front knee twists and the side of the knee hurts. Move the front foot closer to the body, or do the figure-4 stretch on your back."],
             tips: [goataAKneeRule,
                    "Feel the stretch deep in the side and the back of the front hip.",
                    "Easier: rest the back leg fully on the floor. Harder: keep the back leg active and push the back knee down."]),
        // Source: PEP exercise 9 ("half crawl"). Dose: PEP, 10 each side. sets 2 and secondsPerRep 4 are our choice.
        drill("goata-half-crawl", "GOATA half crawl", [.hip, .wholeBody], stretched: [.adductors], worked: [.glutes, .obliques, .frontDelts],
              reps: 10, sets: 2, perSide: true, secondsPerRep: 4,
              steps: ["Put pads under the knees. Go on your hands and knees on a mat.",
                      "Bring the right knee forward and point it a little out. Put the right hand in front of the knee.",
                      "Keep the left knee back, pointed a little in, with the heel out. Put the left hand forward on the floor.",
                      "Move the left hand forward and drive the left knee forward at the same time. Now the left knee is in front.",
                      "Turn the body to the new front knee. Make short steps, then do the other side."],
             mistakes: ["The hand and the knee move at different times. Move them together.",
                        "The knees point straight forward. Point the front knee a little out and the back knee a little in.",
                        "The weight is on the inner edges of the hands and the knees. Put the pressure on the outer edges."],
             tips: [goataAKneeRule,
                    "Feel the two hips turn in opposite directions with each step.",
                    "Harder: crawl a longer distance or more slowly. Keep the steps short while the knee recovers."]),
    ]
}
