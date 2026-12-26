import Foundation

// GOATA moves, part B (see the note in MobilityTags: a coaching style; no study tests it).
// Source tags (full addresses in GoataNote.sources and in the research notes):
//   ARC   = Will Sims, "How to walk like a GOATA", https://arcapp.co/blog/how-to-walk-like-a-goata
//   DECK  = "The GOATA Methodology" slide deck, https://www.gomotionapp.com/canbyst/UserFiles/Image/QuickUpload/belleville-beast-dryland-foundations_086696.pdf
//   FORUM = anonymous forum guide, https://looksmax.org/threads/full-guide-on-goata-movement-beginner-exercises.2571443/ (WEAK source)
// Each move has a knee stop rule, and the split squat is the short,
// supported form without a trunk turn.
extension MobilityCatalog {
    static let goataB: [MobilityMove] = [
        // Source: FORUM only (WEAK). Crawling in general is in the "pattern work" block of https://www.wearecomplex.com/blog/what-is-goata-movement-system .
        // Dose: FORUM, 2 x 20 slow steps.
        drill("goata-baby-crawl", "GOATA baby crawl", [.wholeBody, .shoulder, .hip], stretched: [],
              worked: [.abs, .obliques, .frontDelts, .quads], seconds: nil, reps: 20, sets: 2, perSide: false, secondsPerRep: 2,
              steps: ["Go on your hands and knees. Put the hands under the shoulders and the knees under the hips.",
                      "Tuck the toes under. Turn the heels a little out, away from each other.",
                      "Lift the knees about 3 cm off the floor. Keep the back flat and long, and the head up.",
                      "Move one hand and the opposite foot forward a short step at the same time. Then move the other pair.",
                      "Crawl forward a few steps, then crawl backward to the start. Move slowly."],
              mistakes: ["The hips go up high. Keep the hips at the height of the shoulders.",
                         "The heels turn in toward each other. Keep them a little out.",
                         "The hand and the foot of the same side move together. Move the hand with the opposite foot."],
              tips: ["Feel the belly work to keep the trunk still. The knees stay near the floor all the time.",
                     "Stop if the knee has pain, swelling, locking or giving way. Rest the knees on the floor between steps if the right knee aches.",
                     "To make it harder, move more slowly or crawl a longer distance."]),

        // Source: FORUM for the steps (WEAK); the cues come from DECK (corner and hinge, pelvis tilts forward) and ARC (feet close,
        // second toe straight, knee opens a little). Dose: FORUM, 2 x 12.
        reps("goata-iabh-hinge", "GOATA hip hinge (inner ankle bone high)", [.hamstring, .hip, .back], stretched: [.hamstrings, .glutes],
             worked: [.lowerBack, .abductors], reps: 12, sets: 2, perSide: false, secondsPerRep: 4,
             steps: ["Stand with the feet close together, about one fist apart. Point the second toe of each foot straight forward.",
                     "Put a little more weight on the outer edge of each foot, so that the arch and the inner ankle bone lift.",
                     "Bend the knees a little and turn them gently out, over the little toes. Put the hands on the hips.",
                     "Push the hips back behind the ribs. Keep the back long and the shins nearly vertical.",
                     "Stop when you feel a pull in the back of the thighs. Push through the outer edge of the feet to stand up."],
              mistakes: ["The back becomes round. Push the hips back farther and keep the chest long.",
                         "The knees bend a lot and the move becomes a squat. Keep the knees only a little bent.",
                         "The arches fall and the knees move in. Keep the weight on the outer edge of the feet."],
              tips: ["Feel a pull in the back of the thighs while the arches stay up.",
                     "Stop if the knee has pain, swelling, locking or giving way. Do not lock the knees straight.",
                     "To make it harder, hold a light weight at the hips or lower in 3 seconds."]),

        // Source: FORUM for the steps (WEAK); bow and corner from DECK and ARC. Dose: FORUM, 2 x 10 each leg.
        // This is the SAFER form for a painful knee: short range (front knee at about 60 degrees or less), a hand
        // on a support, no turn of the trunk. The turn is only a later step, in a tip.
        reps("goata-bow-corner-split-squat", "GOATA short split squat (bow and corner)", [.hip, .knee], stretched: [],
             worked: [.quads, .glutes, .adductors, .abductors], reps: 10, sets: 2, perSide: true, secondsPerRep: 4,
             steps: ["Stand next to a post or a chair. Hold it with the left hand.",
                     "Step the right foot a short step forward, with the second toe straight. Lift the left heel and turn it a little out.",
                     "Keep the trunk tall, with the hips behind the ribs. Do not turn the trunk.",
                     "Bend both knees slowly, only a short way down. The front knee bends to about 60 degrees or less.",
                     "Let the front knee move a little out, over the little toes. Keep the weight on the outer edge of the front foot.",
                     "Push through the front foot to stand up. Do all repetitions, then change sides."],
              mistakes: ["The front knee falls in. Move it a little out, over the little toes.",
                         "You go down too far. Stop when the front knee is at about 60 degrees.",
                         "The trunk leans forward and the back becomes round. Stand tall and hold the support."],
              tips: ["Stop if the knee has pain, swelling, locking or giving way. Pain must not be more than 3 out of 10 and must settle by the next morning.",
                     "Later, when two weeks are free of pain, turn the chest a little toward the front leg at the bottom.",
                     "Feel the work in the front glute. To make it harder, slow down; do not go deeper."]),

        // Source: ARC ("Rock your feet"); inner ankle bone high and the outer midfoot from DECK and ARC.
        // Dose: ARC says "a couple of minutes" and gives no sets. My choice: 2 x 60 s.
        drill("goata-foot-rock", "GOATA foot rock (find the outer midfoot)", [.ankle, .balance], stretched: [],
              worked: [.calves, .shins], seconds: 60, sets: 2, perSide: false,
              steps: ["Stand with the feet close together, about one fist apart. Point the second toe of each foot straight forward.",
                      "Bend the knees a little. Stand tall, with the hips behind the ribs.",
                      "Put the pressure into the middle of the heels.",
                      "Move the pressure out to the outer edge of the middle of each foot. The arch and the inner ankle bone lift a little.",
                      "Move the pressure back to the heels. Rock slowly between the two points."],
              mistakes: ["The foot rolls onto its outer edge and the big toe comes up. Keep the big toe pad on the floor.",
                         "The arch falls flat. Keep the inner ankle bone high.",
                         "The whole body sways. Move the pressure in the feet only."],
              tips: ["Feel three points on the floor: the outer midfoot, the little toe pad and the big toe pad.",
                     "Stop if the knee has pain, swelling, locking or giving way.",
                     "To make it harder, do it on one leg or with the eyes closed."]),

        // Source: ARC ("The waddle" and "Load and transfer"). Dose: ARC says "a couple of minutes" and gives no sets. My choice: 2 x 60 s.
        drill("goata-waddle-transfer", "GOATA waddle and weight shift", [.ankle, .hip, .balance], stretched: [],
              worked: [.calves, .glutes, .abductors, .shins], seconds: 60, sets: 2, perSide: false,
              steps: ["Stand with the feet close together, about one fist apart. Point the second toes straight forward.",
                      "Bend the knees a little. Keep the arches up and the inner ankle bones high.",
                      "Shift the weight slowly onto the left foot. Move the head over that foot.",
                      "Let the left knee turn a little out, over the little toes. Lift the right heel a little and let it turn out.",
                      "Shift the weight to the right foot in the same way. Continue from side to side."],
              mistakes: ["The kneecap of the loaded leg points in. Turn it a little out, over the little toes.",
                         "The head stays in the middle. Move the head over the loaded foot.",
                         "The arch falls on the loaded side. Keep the weight on the outer edge of the foot."],
              tips: ["Feel the shin turn on top of a steady foot.",
                     "Stop if the knee has pain, swelling, locking or giving way. If the knee hurts, make the turn smaller.",
                     "To make it harder, shift more slowly and hold each side for 2 to 3 seconds."]),

        // Source: ARC ("The march" and "Step drill"). Dose: ARC says "a couple of minutes" and gives no sets. My choice: 2 x 60 s.
        drill("goata-march-step", "GOATA march", [.balance, .hip, .ankle], stretched: [],
              worked: [.quads, .abductors, .calves], seconds: 60, sets: 2, perSide: false,
              steps: ["Stand with the feet close together, about one fist apart. Point the second toes straight forward.",
                      "Stand tall, with the hips behind the ribs. Let the arms hang.",
                      "Lift the right knee up. Turn the toes of the lifted foot a little in, and the heel a little out.",
                      "Put the foot down again with the second toe straight. Lift the left knee in the same way.",
                      "March at walking speed. Swing each arm with the opposite leg."],
              mistakes: ["The feet land across the middle line. Put each foot down under its own hip.",
                         "The trunk leans back when the knee comes up. Stand tall.",
                         "The foot lands turned out. Put it down with the second toe straight."],
              tips: ["Feel a steady standing leg and a light heel.",
                     "Stop if the knee has pain, swelling, locking or giving way.",
                     "Later, step forward and back on the four corners of a rectangle, with the feet under the hips."]),
    ]
}
