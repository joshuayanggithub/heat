import Foundation

// The built-in plans. Numbers come from the pages in `sources`; where a page gives no number or was only a copy, the text says it.
// Athlete plans: each line says if it is from the source, the nearest match, or chosen by Heat.

public enum PlanCatalog {
    public static let kneeText = "These plans are not rehab. If a knee hurts, do the first knee routine first, and ask a physiotherapist before heavy or deep leg work. Stop if the knee locks, gives way or swells."

    public static let all: [Plan] = [pushPullLegs, pushPullLegs3, upperLower, broSplit, evenTraps, fiveByFive, fullBody, fiveThreeOne, soccerSeason, soccerMixed]
        + athleteSoccer + athleteBasketball + athleteTennis + athleteSprint + [bradyBands, lebronMobility, giggs, haaland, zlatan]
    public static func plan(_ id: String) -> Plan? { all.first { $0.id == id } }

    // MARK: Muscle building

    private static func pull(_ first: PlanItem) -> [PlanItem] {
        [first, PlanItem("lat-pulldown", 3, 8, 12, rest: 120), PlanItem("seated-cable-row", 3, 8, 12, rest: 120), PlanItem("face-pull", 5, 15, 20, rest: 60),
         PlanItem("hammer-curl", 4, 8, 12, rest: 90), PlanItem("dumbbell-curl", 4, 8, 12, rest: 90)]
    }
    private static let pushRest = [PlanItem("incline-dumbbell-press", 3, 8, 12, rest: 120), PlanItem("cable-pushdown", 3, 8, 12, rest: 90),
        PlanItem("overhead-triceps-extension", 3, 8, 12, rest: 90), PlanItem("dumbbell-lateral-raise", 6, 15, 20, rest: 60)]
    private static let more = "The last set: as many as you can with good form."
    private static let pplDays: [PlanDay] = {
        let legs = [PlanItem("back-squat", 3, 5, rest: 240, note: more), PlanItem("romanian-deadlift", 3, 8, 12, rest: 150), PlanItem("leg-press", 3, 8, 12, rest: 150),
                    PlanItem("seated-leg-curl", 3, 8, 12, rest: 90), PlanItem("standing-calf-raise", 5, 8, 12, rest: 90)]
        return [PlanDay("Pull A", pull(PlanItem("deadlift", 1, 5, rest: 240, note: more))),
                PlanDay("Push A", [PlanItem("barbell-bench-press", 5, 5, rest: 240, note: more), PlanItem("overhead-press", 3, 8, 12, rest: 150)] + pushRest),
                PlanDay("Legs A", legs),
                PlanDay("Pull B", pull(PlanItem("barbell-row", 5, 5, rest: 240, note: more))),
                PlanDay("Push B", [PlanItem("overhead-press", 5, 5, rest: 240, note: more), PlanItem("barbell-bench-press", 3, 8, 12, rest: 150)] + pushRest.map { var i = $0; i.id = UUID(); return i }),
                PlanDay("Legs B", legs.map { var i = $0; i.id = UUID(); return i })]
    }()
    private static let frequency = "https://pubmed.ncbi.nlm.nih.gov/30558493/", volume = "https://pubmed.ncbi.nlm.nih.gov/27433992/", load = "https://pubmed.ncbi.nlm.nih.gov/28834797/"
    static let pushPullLegs = Plan(id: "ppl-6", name: "Push, pull, legs (6 days)", kind: .split, author: "Metallicadpa, r/Fitness",
        summary: "Each muscle two times a week. One heavy lift each day, then lighter work.", week: "6 days, then 1 day of rest",
        progress: "Heavy lifts: all repetitions done, then add 5 lb (deadlift 10 lb). Light work: go from the lowest to the highest number of repetitions, then add 5 lb. Missed 3 times: go down 10%.",
        sources: ["https://www.liftosaur.com/programs/metallicadpappl", frequency, volume], rule: PlanRule(missesToDrop: 3), days: pplDays)
    static let pushPullLegs3 = Plan(id: "ppl-3", name: "Push, pull, legs (3 days)", kind: .split, author: "Heat, from the 6-day plan",
        summary: "The same days, but each muscle one time a week. This is half the work, so expect slower gain; with 3 days, a full-body plan gives each muscle more.",
        week: "3 days, with a rest day between", progress: "The same rule as the 6-day plan.", sources: ["https://www.liftosaur.com/programs/metallicadpappl", volume],
        rule: PlanRule(missesToDrop: 3), days: pplDays)
    private static let lower = [PlanItem("back-squat", 3, 6, 8, rest: 180), PlanItem("romanian-deadlift", 3, 6, 8, rest: 180), PlanItem("leg-press", 2, 10, 12, rest: 120),
        PlanItem("seated-leg-curl", 2, 10, 12, rest: 120), PlanItem("standing-calf-raise", 3, 6, 8, rest: 180), PlanItem("seated-calf-raise", 2, 10, 12, rest: 120)]
    static let upperLower = Plan(id: "upper-lower", name: "Upper and lower body (4 days)", kind: .split, author: "Lyle McDonald (from a copy by JC Deen)",
        summary: "Each muscle two times a week, for people who already train. Later, add one set to each exercise.", week: "4 days: Mon, Tue, Thu, Fri",
        progress: "Stop about one repetition before you must. At the highest number of repetitions in all sets, add 5 lb.",
        sources: ["https://jcdfitness.com/2009/01/lyle-mcdonalds-bulking-routine/", frequency], days: [
            PlanDay("Lower A", lower),
            PlanDay("Upper A", [PlanItem("barbell-bench-press", 3, 6, 8, rest: 180), PlanItem("barbell-row", 3, 6, 8, rest: 180), PlanItem("incline-dumbbell-press", 2, 10, 12, rest: 120),
                PlanItem("lat-pulldown", 2, 10, 12, rest: 120), PlanItem("cable-pushdown", 2, 12, 15, rest: 90), PlanItem("dumbbell-curl", 2, 12, 15, rest: 90)]),
            PlanDay("Lower B", lower.map { var i = $0; i.id = UUID(); return i }),
            PlanDay("Upper B", [PlanItem("incline-dumbbell-press", 3, 6, 8, rest: 180), PlanItem("lat-pulldown", 3, 6, 8, rest: 180), PlanItem("overhead-press", 2, 10, 12, rest: 120),
                PlanItem("seated-cable-row", 2, 10, 12, rest: 120), PlanItem("overhead-triceps-extension", 2, 12, 15, rest: 90), PlanItem("hammer-curl", 2, 12, 15, rest: 90)])])
    static let broSplit = Plan(id: "bro-split", name: "Bro split (5 days)", kind: .split, author: "NASM example (Heather Cherry)",
        summary: "One muscle group each day with much work. With equal work, one or two times a week gives about the same growth. Some exercises are the nearest match in Heat.",
        week: "5 days", progress: "The source gives no exact rule. Heat: when all sets have the repetitions, add 5 lb.",
        sources: ["https://www.nasm.org/resource-center/blog/bro-splits", frequency], days: [
            PlanDay("Chest", [PlanItem("dumbbell-bench-press", 5, 5, rest: 150), PlanItem("cable-fly", 4, 8), PlanItem("overhead-triceps-extension", 3, 8), PlanItem("dip", 3, 12), PlanItem("face-pull", 3, 12)]),
            PlanDay("Back", [PlanItem("one-arm-dumbbell-row", 4, 8, rest: 150), PlanItem("seated-cable-row", 4, 10), PlanItem("lat-pulldown", 3, 12), PlanItem("reverse-pec-deck", 3, 12), PlanItem("barbell-curl", 3, 12)]),
            PlanDay("Legs", [PlanItem("back-squat", 4, 8, rest: 180), PlanItem("romanian-deadlift", 3, 8, rest: 150), PlanItem("lying-leg-curl", 4, 10), PlanItem("walking-lunge", 3, 12), PlanItem("seated-calf-raise", 3, 15), PlanItem("hanging-leg-raise", 3, 10)]),
            PlanDay("Shoulders", [PlanItem("dumbbell-shoulder-press", 4, 12, rest: 150), PlanItem("dumbbell-lateral-raise", 3, 12), PlanItem("incline-dumbbell-press", 3, 12), PlanItem("reverse-pec-deck", 3, 10)]),
            PlanDay("Arms", [PlanItem("chin-up", 2, 10), PlanItem("cable-pushdown", 3, 12), PlanItem("hammer-curl", 3, 12), PlanItem("overhead-triceps-extension", 3, 15), PlanItem("dumbbell-curl", 3, 15)])])

    static let evenTraps = Plan(id: "even-traps", name: "Traps, one side at a time", kind: .split, author: "Made by Heat",
        summary: "Upper, middle and lower trapezius with one-sided exercises. Do the smaller side first; the other side does the same weight and the same repetitions. EMG studies chose the exercises. No study that Heat found tested this plan for uneven traps. See a clinician if one shoulder hangs lower, if a shoulder blade sticks out, or if an arm is weaker than before.",
        week: "2 days, 2 or 3 days apart, after or between your other sessions", progress: "At the highest number of repetitions in all sets on the smaller side, add the smallest weight on both sides.",
        sources: ["https://pubmed.ncbi.nlm.nih.gov/12774999/", "https://pubmed.ncbi.nlm.nih.gov/15296366/", "https://www.ncbi.nlm.nih.gov/books/NBK518994/"], days: [
            PlanDay("Upper and lower traps", [PlanItem("one-arm-dumbbell-shrug", 3, 10, 15, rest: 60), PlanItem("one-arm-prone-y-raise", 3, 8, 12, rest: 60), PlanItem("one-arm-high-cable-row", 3, 8, 12, rest: 90),
                mv("side-lying-shoulder-external-rotation"), mv("upper-trap-stretch")]),
            PlanDay("Middle traps and carry", [PlanItem("one-arm-prone-t-raise", 3, 8, 12, rest: 60), PlanItem("incline-dumbbell-shrug", 3, 10, 15, rest: 90), PlanItem("one-arm-cable-y-raise", 3, 8, 12, rest: 60), PlanItem("suitcase-carry", 3, seconds: 30, rest: 60),
                mv("banded-wall-slide")])])

    // MARK: Strength

    static let fiveByFive = Plan(id: "five-by-five", name: "5×5 (3 days)", kind: .strength, author: "StrongLifts, Mehdi Hadim",
        summary: "Two days that alternate, with a squat on each day. For beginners, or after a long break.", week: "3 days, not in a row: A B A, then B A B",
        progress: "All repetitions done: add 5 lb the next time (deadlift 10 lb). Missed: repeat the weight. Missed 3 times: go down 10%.",
        sources: ["https://stronglifts.com/stronglifts-5x5/workout-program/", "https://stronglifts.com/stronglifts-5x5/failure/", load], rule: PlanRule(missesToDrop: 3), days: [
            PlanDay("A", [PlanItem("back-squat", 5, 5, rest: 180), PlanItem("barbell-bench-press", 5, 5, rest: 180), PlanItem("barbell-row", 5, 5, rest: 180)]),
            PlanDay("B", [PlanItem("back-squat", 5, 5, rest: 180), PlanItem("overhead-press", 5, 5, rest: 180), PlanItem("deadlift", 1, 5, rest: 180)])])
    static let fullBody = Plan(id: "full-body-3x5", name: "Full body 3×5 (3 days)", kind: .strength, author: "Based on Starting Strength, Mark Rippetoe",
        summary: "The first phase for a beginner: three lifts each day. The official page could not be read, so the numbers come from two other sites.", week: "3 days, not in a row",
        progress: "All repetitions done: add 5 lb the next time (deadlift 10 lb). Heat uses the 5×5 rule for missed repetitions.",
        sources: ["https://liftvault.com/programs/strength/starting-strength-spreadsheet/", "https://fitnessvolt.com/starting-strength-lp/", load], rule: PlanRule(missesToDrop: 3), days: [
            PlanDay("A", [PlanItem("back-squat", 3, 5, rest: 240), PlanItem("overhead-press", 3, 5, rest: 240), PlanItem("deadlift", 1, 5, rest: 240)]),
            PlanDay("B", [PlanItem("back-squat", 3, 5, rest: 240), PlanItem("barbell-bench-press", 3, 5, rest: 240), PlanItem("deadlift", 1, 5, rest: 240)])])
    static let fiveThreeOne: Plan = {
        let weeks: [(String, [PlanSet])] = [
            ("Fives", [PlanSet(0.65, 5), PlanSet(0.75, 5), PlanSet(0.85, 5, orMore: true)]), ("Threes", [PlanSet(0.70, 3), PlanSet(0.80, 3), PlanSet(0.90, 3, orMore: true)]),
            ("5/3/1", [PlanSet(0.75, 5), PlanSet(0.85, 3), PlanSet(0.95, 1, orMore: true)]), ("Easy week", [PlanSet(0.40, 5), PlanSet(0.50, 5), PlanSet(0.60, 5)])]
        let days: [(String, [String], [PlanItem])] = [
            ("squat and bench", ["back-squat", "barbell-bench-press"], [PlanItem("one-arm-dumbbell-row", 5, 10, rest: 60), PlanItem("dead-bug", 5, 10, rest: 60)]),
            ("deadlift and press", ["deadlift", "overhead-press"], [PlanItem("lat-pulldown", 5, 10, rest: 60), PlanItem("push-up", 5, 10, rest: 60)]),
            ("bench and squat", ["barbell-bench-press", "back-squat"], [PlanItem("face-pull", 5, 10, rest: 60), PlanItem("ab-wheel", 5, 10, rest: 60)])]
        return Plan(id: "five-three-one", name: "5/3/1 (3 days)", kind: .strength, author: "Jim Wendler, plan for beginners",
            summary: "Three-week waves, then an easy week. The weights are parts of a training maximum that is lower than your best, so you rarely miss.", week: "3 days, 4 weeks",
            progress: "The book adds 5 lb (upper body) or 10 lb (squat, deadlift) to the training maximum after each round. Heat calculates the maximum again from your last 8 sessions. The percentages come from a wiki, not from the author's page.",
            sources: ["https://www.jimwendler.com/blogs/jimwendler-com/101065094-5-3-1-for-a-beginner", "https://thefitness.wiki/5-3-1-primer/", load],
            days: weeks.enumerated().flatMap { n, w in days.map { d in
                PlanDay("Week \(n + 1): \(d.0)", d.1.map { PlanItem($0, 3, rest: 180, waves: w.1, note: n < 3 ? "Then 5 × 5 with the weight of the first set." : nil) }
                    + (n < 3 ? d.2.map { var i = $0; i.id = UUID(); return i } : []))
            } })
    }()

    // MARK: Soccer

    static let soccerSeason = Plan(id: "soccer-season", name: "Soccer: strength in the season (2 days)", kind: .soccer, author: "Millar and others, 2020 (study)",
        summary: "Six weeks from a study with 14 high-school players. The hip thrust group and the squat group both became stronger, jumped farther and kicked farther. Heat uses the hip thrust, which is easier on the knee.",
        week: "2 days, 2 or 3 days apart", progress: "The study started at 30% of the 3-repetition maximum and added about 10% each week. Heat adds weight when all sets are complete.",
        sources: ["https://pmc.ncbi.nlm.nih.gov/articles/PMC7039497/", "https://pubmed.ncbi.nlm.nih.gov/21873897/"],
        days: [(1, 8, "4 × 6"), (3, 6, "5 × 4"), (5, 4, "6 × 3")].flatMap { block in (0..<2).flatMap { w -> [PlanDay] in
            let main = "Then \(block.2) with the same exercise: 1 to 2 s down, up as fast as you can."
            return [PlanDay("Week \(block.0 + w), day 1", [PlanItem("hip-thrust", 3, block.1, note: main), PlanItem("barbell-bench-press", 2, 8), PlanItem("one-arm-dumbbell-row", 2, 8), PlanItem("plank", 2, seconds: 30)]),
                    PlanDay("Week \(block.0 + w), day 2", [PlanItem("hip-thrust", 3, block.1, note: main), PlanItem("overhead-press", 2, 8), PlanItem("lat-pulldown", 2, 8), PlanItem("plank", 2, seconds: 30)])]
        } })
    static let soccerMixed = Plan(id: "soccer-mixed", name: "Soccer: strength, hips and ankles (3 days)", kind: .soccer, author: "Made by Heat",
        summary: "Strength for hips, hamstrings, groin and calves, with band work for hip rotation and the ankle in the same plan. No study tested this exact plan.",
        week: "3 days, not the day before a game", progress: "Weights: at the highest number of repetitions, add 5 lb. Bands: two sessions at the highest number, then the next band.",
        sources: ["https://pmc.ncbi.nlm.nih.gov/articles/PMC7039497/", "https://pubmed.ncbi.nlm.nih.gov/32577737/"], days: [
            PlanDay("Hips and push", [PlanItem("hip-thrust", 3, 6, 10, rest: 150), PlanItem("dumbbell-bench-press", 3, 8, 12), PlanItem("hip-adduction-machine", 3, 10, 15), PlanItem("standing-calf-raise", 3, 8, 12),
                mv("banded-seated-hip-internal-rotation"), mv("banded-seated-hip-external-rotation")]),
            PlanDay("Hamstrings and pull", [PlanItem("romanian-deadlift", 3, 6, 10, rest: 150), PlanItem("one-arm-dumbbell-row", 3, 8, 12), PlanItem("seated-leg-curl", 3, 8, 12), PlanItem("pallof-press", 3, 10, 12),
                mv("banded-ankle-dorsiflexion"), mv("knee-to-wall")]),
            PlanDay("Legs and trunk", [PlanItem("leg-press", 3, 8, 12, rest: 150, note: "Only as deep as you can without pain."), PlanItem("lat-pulldown", 3, 8, 12), PlanItem("hip-abduction-machine", 3, 10, 15), PlanItem("seated-calf-raise", 3, 10, 15), PlanItem("side-plank", 3, seconds: 30),
                mv("hip-cars"), mv("adductor-rock-back")])])

    // MARK: From athletes

    /// A mobility move with its own dose.
    static func mv(_ id: String, _ basis: PlanBasis? = nil, _ note: String? = nil) -> PlanItem { PlanItem(id, MobilityCatalog.move(id)?.sets ?? 2, basis: basis, note: note) }
    static func heat(_ ids: String...) -> [PlanItem] { ids.map { mv($0, .heat) } }

    static let bradyBands: Plan = {
        func b(_ id: String, _ basis: PlanBasis, _ note: String? = nil) -> PlanItem { PlanItem(id, 3, seconds: 20, rest: 30, basis: basis, note: note) }
        let roll = "Before: 5 to 10 minutes on a foam roller. TB12 calls this pliability."
        return Plan(id: "tb12-bands", name: "Brady-style bands (5 days)", kind: .athlete, author: "Tom Brady's company TB12 (published guide)",
            summary: "Based on the TB12 strength guide, not on a log of Brady's own sessions. 20 seconds for each exercise, 3 rounds. The guide uses bands for all exercises; use a band where you can. The guide says full speed. Go slowly until your knee is clear.",
            week: "5 days: 2 upper body, 2 lower body, 1 full body", progress: "Do 20 seconds and rate the effort from 1 to 10. 6 or less: a stronger band. 9 or 10, or bad form: a lighter band.",
            sources: ["https://cdn.shopify.com/s/files/1/1004/2586/files/Strength_Conditioning_Guide_2022_13c41928-d7ef-42e7-bb31-694b2d5661b4.pdf"], days: [
                PlanDay("Upper body A", [b("seated-cable-row", .near, "Guide: alternating band rows."), b("dumbbell-lateral-raise", .near, "Guide: frontal flys with a band."), b("pallof-press", .source), b("push-up", .near, "Guide: push-ups with a band."), b("cable-pushdown", .near)], note: roll),
                PlanDay("Lower body A", [b("glute-bridge", .near, "Guide: with a band."), b("romanian-deadlift", .near, "Guide: deadlift with a band."), PlanItem("side-shuffle", 3, seconds: 20, basis: .near, note: "Guide: with a band. Slowly at first."), PlanItem("banded-lateral-walk", 3, basis: .source)], note: roll),
                PlanDay("Full body", [b("plank", .near, "Guide: with leg lifts."), b("goblet-squat", .near, "Guide: squat with body weight. Not deep."), b("pallof-press", .heat), PlanItem("high-knees", 3, seconds: 20, basis: .near, note: "Guide: with a band. Walk at first.")], note: roll),
                PlanDay("Upper body B", [b("face-pull", .near, "Guide: row to external rotation."), b("dumbbell-curl", .near), b("dumbbell-shoulder-press", .heat), b("one-arm-dumbbell-row", .heat)], note: roll),
                PlanDay("Lower body B", [b("goblet-squat", .source, "Not deep."), b("plank", .near, "Guide: with leg lifts."), PlanItem("banded-clamshell", 3, basis: .source), PlanItem("side-lying-hip-abduction", 3, basis: .heat)], note: roll)])
    }()
    static let lebronMobility = Plan(id: "lebron-bottom-up", name: "LeBron-style mobility from the feet up", kind: .athlete, author: "LeBron James and trainer Mike Mancias (interview, 2018)",
        summary: "The trainer checks the big toe first, then the ankle, knee, hip, lower back and shoulders. The order is from the interview. It names no stretches, so Heat chose them.",
        week: "Every other day (the trainer's words for the summer)", progress: "Bands: two sessions at the highest number of repetitions, then the next band.",
        sources: ["https://tim.blog/2018/11/30/the-tim-ferriss-show-transcripts-lebron-james-and-mike-mancias/"], days: [
            PlanDay("Feet to shoulders", heat("ankle-circles", "knee-to-wall", "banded-ankle-dorsiflexion", "quad-set", "heel-slide", "hip-cars", "banded-seated-hip-internal-rotation", "banded-seated-hip-external-rotation", "cat-cow", "open-book", "shoulder-circles"),
                note: "First bend and stretch the big toe with your hand. LeBron also runs 100-yard sprints without a fixed number: leave these out until your knee is clear.")])
    static let giggs = Plan(id: "giggs-yoga", name: "Giggs-style yoga circuit", kind: .athlete, author: "Ryan Giggs (interviews) and yoga teacher Sarah Ramsden",
        summary: "He began yoga at 29 or 30 because of hamstring injuries, and played until 40. The five parts and the 40 minutes come from his video. The poses are not published, so Heat chose the moves.",
        week: "2 days (chosen by Heat), and a short part after games", progress: "Breathe through the nose. Hold longer before you go deeper.",
        sources: ["https://coachweb.com/exercises/sport-workouts/1894/ryan-giggs-interview", "https://www.rsng.com/stories/ryan-giggs/", "https://soccer-training-info.com/?p=11336"], days: [
            PlanDay("Full circuit", heat("cat-cow", "worlds-greatest-stretch", "one-leg-stand", "one-leg-hinge-reach", "standing-side-stretch") + [PlanItem("plank", 2, seconds: 30, basis: .heat), PlanItem("side-plank", 2, seconds: 30, basis: .heat), PlanItem("bird-dog", 2, 8, basis: .heat)]
                + heat("open-book", "thread-the-needle", "strap-hamstring-stretch", "figure-4-stretch", "butterfly-stretch", "childs-pose")),
            PlanDay("After a game", heat("strap-hamstring-stretch", "active-straight-leg-raise", "figure-4-stretch", "butterfly-stretch", "childs-pose"))])
    static let haaland = Plan(id: "haaland", name: "Haaland-style push-ups and trunk", kind: .athlete, author: "Erling Haaland (told by coach Stanislav Macek, 2020)",
        summary: "He told a visiting coach that he does 1,000 sit-ups and 300 press-ups each day at home. That is a story about a young professional, not a dose for you: Heat uses normal sets.",
        week: "3 or 4 days (chosen by Heat; the source says daily)", progress: "Add one repetition each week, then take a harder form.",
        sources: ["https://www.goal.com/en/news/haaland-modern-ibrahimovic-made-for-real-madrid-dortmund/1pn5yjj77xkrx1vitkimbojzqv"], days: [
            PlanDay("Push-ups and trunk", [PlanItem("push-up", 3, 10, 15, basis: .source, note: "The sets are chosen by Heat."), PlanItem("ab-crunch-machine", 3, 10, 15, basis: .near, note: "Source: sit-ups."), PlanItem("dead-bug", 3, 10, basis: .heat), PlanItem("side-plank", 3, seconds: 30, basis: .heat)]
                + heat("adductor-rock-back", "hip-90-90-switch", "butterfly-stretch"))])
    static let zlatan = Plan(id: "zlatan", name: "Zlatan-style flexibility", kind: .athlete, author: "Zlatan Ibrahimovic (interviews, 2013 and 2023)",
        summary: "He has a black belt in taekwondo, took up yoga late, and says that each player must find his own warm-up. He names no exercises, so Heat chose moves for the hip range of a high kick.",
        week: "3 days (chosen by Heat)", progress: "Bands: two sessions at the highest number of repetitions, then the next band.",
        sources: ["https://blogs.bmj.com/bjsm/2013/04/08/zlatan-ibrahimovic-the-passionate-football-star-interviewed-about-physical-health-and-team-doctors/", "https://www.fitbook.de/fitness/zlatan-ibrahimovic-training-ernaehrung"], days: [
            PlanDay("Hips", heat("leg-swing-front", "leg-swing-side", "hip-cars", "hip-90-90-switch", "standing-banded-hip-external-rotation", "standing-banded-hip-internal-rotation", "standing-adductor-stretch")),
            PlanDay("Yoga", heat("worlds-greatest-stretch", "cat-cow", "thread-the-needle", "strap-hamstring-stretch", "figure-4-stretch", "childs-pose"))])
}
