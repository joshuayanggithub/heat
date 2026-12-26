import Foundation

/// Plans from the research on athletes (24 December 2026). Each line says where it comes from: named by the source, the nearest match, or chosen by Heat.
/// Few athletes have a published plan. Lists with no named origin are not used, or the summary says that the source is weak.
extension PlanCatalog {
    static let own = "The source gives no sets. Heat chose them."
    private static func s(_ id: String, _ sets: Int, _ low: Int? = nil, _ high: Int? = nil, sec: Int? = nil, rest: Double? = nil, _ note: String? = nil) -> PlanItem {
        PlanItem(id, sets, low, high, seconds: sec, rest: rest, basis: .source, note: note)
    }
    private static func s(_ id: String, _ sets: Int, _ note: String) -> PlanItem { PlanItem(id, sets, basis: .source, note: note) }
    private static func s(_ id: String, _ sets: Int, _ low: Int, _ note: String) -> PlanItem { PlanItem(id, sets, low, basis: .source, note: note) }
    private static func n(_ id: String, _ sets: Int, _ low: Int? = nil, _ high: Int? = nil, sec: Int? = nil, rest: Double? = nil, _ note: String) -> PlanItem {
        PlanItem(id, sets, low, high, seconds: sec, rest: rest, basis: .near, note: note)
    }
    private static let addWeight = "At the highest number of repetitions in all sets, add 5 lb."
    private static let jumps = "This plan has jumps. After a knee injury, wait until a physiotherapist says that your knee is ready."

    /// The athlete plans by sport, for a list.
    public static let athleteGroups: [(title: String, plans: [Plan])] = [
        ("soccer", athleteSoccer + [giggs, haaland, zlatan]), ("basketball", athleteBasketball + [lebronMobility]),
        ("tennis", athleteTennis), ("sprint", athleteSprint), ("American football", [bradyBands])]

    static let athleteSoccer: [Plan] = [
        Plan(id: "ronaldo", name: "Ronaldo: home circuit, main lifts, fast feet", kind: .athlete, author: "Cristiano Ronaldo (own video, 2020) and coach Mick Clegg",
            summary: "The circuit is his own, from a video in May 2020. The three lifts and the core drill are from Mick Clegg, his strength coach at Manchester United. The claim of 3,000 sit-ups a day is false: in 2017 he said 3 or 4 core sessions a week, and maybe not 1,000 in total.",
            week: "3 days (chosen by Heat)", progress: "Circuit: first 3 rounds, then 5. Lifts: " + addWeight, knee: jumps,
            sources: ["https://www.goal.com/en/news/cristiano-ronaldo-in-lockdown-training-haircut-diet/11rdavywoxgpd1mg7fwxe7d4o8", "https://www.fourfourtwo.com/us/performance/training/inside-ronaldo-factory", "https://www.fourfourtwo.com/us/performance/training/manchester-uniteds-gym-club-0", "https://fourfourtwo.com/performance/training/ronaldos-training-ground-secrets"], days: [
            PlanDay("Home circuit", [s("forward-lunge", 3, 10, 20, rest: 0), s("side-lunge-jump", 3, 10, 20, rest: 0), s("push-up", 3, 10, 20, rest: 0), s("crunch", 3, 10, 20, rest: 0), s("donkey-kick", 3, 10, 20, rest: 0),
                s("bodyweight-squat", 3, 10, 20, rest: 0), s("plank", 3, sec: 30, rest: 0, "The source gives no time. Heat chose it."), s("prone-back-raise", 3, 10, 20, rest: 60)],
                note: "Do the exercises one after the other, then start again. Ronaldo does 5 rounds. The video gives 3 rounds for beginners."),
            PlanDay("Main lifts", [s("back-squat", 3, 7, rest: 150, "He used about his body weight. Heat chose the number of sets."), s("barbell-bench-press", 3, 7, rest: 150, "Heat chose the number of sets."), s("deadlift", 3, 7, rest: 150, "Heat chose the number of sets.")],
                note: "Clegg: lean and quick, never too heavy."),
            PlanDay("Core and fast feet", [s("sit-up-twist-throw", 3, 10, own), s("fast-feet", 3, "He did about 20 minutes of quick feet and ball skills with ankle weights. Start with no weights.")])]),
        Plan(id: "messi-speed", name: "Train like Messi: speed (2 days)", kind: .athlete, author: "Craig Friedman, Athletes' Performance (about 2009)",
            summary: "This is not Messi's own routine. A coach made it for a magazine, to train the qualities that Messi shows. The first page is gone, so the list comes from copies. Messi's club has published no gym plan.",
            week: "2 days: one straight, one sideways", progress: "First 2 sets, then 3. Keep each jump fast.", knee: jumps, sources: ["https://manofmany.com/culture/fitness/lionel-messis-football-diet-workout-plan", "https://www.goal.com/en-gb/news/how-messi-went-from-injury-prone-teenager-to-bionic-man/bltc57a1278697d35b5"], days: [
            PlanDay("Straight speed", [s("plank", 2, sec: 30, rest: 30), s("knee-hug-lunge", 1), PlanItem("one-leg-hinge-reach", 1, basis: .near, note: "Source: inverted hamstring stretch, 4 on each side."), PlanItem("a-skip", 1, basis: .near, note: "Source: pillar skip, 15 yards."),
                PlanItem("pogo-hops", 2, basis: .near, note: "Source: fast small hops with two feet, 5 seconds."), s("hurdle-hop", 2, "5 hurdles."), s("split-squat-jump", 2, 4, rest: 90, "4 on each side."), s("wall-drive", 2)],
                note: "Then 3 to 5 sprints of 10 yards."),
            PlanDay("Side speed", [s("plank", 2, sec: 30, rest: 30), s("knee-hug-lunge", 1), s("lateral-hurdle-hop", 2, "5 hurdles on each side."), s("skater-jump", 2, 4, rest: 90, "Source: lateral bound, 4 on each side. Hold each landing."), PlanItem("eleven-plant-cut", 2, basis: .near, note: "Source: side shuffle, then cut.")],
                note: "Then 3 or 4 mirror drills of 5 to 10 seconds: copy the moves of a partner.")]),
        Plan(id: "lewandowski-hang", name: "Lewandowski: hanging core circuit", kind: .athlete, author: "Robert Lewandowski (own clip, described by ESPN, 2021)",
            summary: "Four moves one after the other. He does not come off the bar. The clip has no counts.",
            week: "2 or 3 days (chosen by Heat)", progress: "Add one repetition to each move. Then do more rounds.", sources: ["https://africa.espn.com/football/story/_/id/37615673/espn-rates-top-stars-workout-regimes"], days: [
            PlanDay("On the bar", [s("hanging-leg-raise", 3, 6, 10, rest: 0, own), s("hanging-pelvic-tilt", 3, 6, 10, rest: 0, own), s("hanging-scissors", 3, 8, 12, rest: 0, own), s("hanging-bicycle", 3, 8, 12, rest: 90, own)])]),
        Plan(id: "salah-balance", name: "Salah: tree pose and grip", kind: .athlete, author: "Mohamed Salah (clips described by Goal and ESPN)",
            summary: "He says that he is a yoga man, and the tree pose is his goal celebration. A club clip shows him on a peg board with his arms only. No full plan is published.",
            week: "2 days (chosen by Heat)", progress: "Tree pose: close the eyes when 30 seconds are easy.", sources: ["https://www.goal.com/en/news/flexibility-injury-prevention-yoga-salah-haaland-top/blt9987b0143ad38421", "https://africa.espn.com/football/story/_/id/37615673/espn-rates-top-stars-workout-regimes"], days: [
            PlanDay("Balance and grip", [s("tree-pose", 2, own), n("pull-up", 3, 4, 8, "Source: peg board climb with the arms only."), PlanItem("scapular-pull-up", 2, 6, 10, basis: .heat), PlanItem("one-leg-hinge-reach", 2, basis: .heat)])]),
    ]

    static let athleteBasketball: [Plan] = [
        Plan(id: "lebron-gym", name: "LeBron: trainer's gym session", kind: .athlete, author: "Trainer Mike Mancias (visit by Men's Health)",
            summary: "One of the few sessions with real numbers. The trainer showed it to a magazine. It trains turns, balance and the trunk more than heavy lifts.",
            week: "2 or 3 days (chosen by Heat)", progress: addWeight, sources: ["https://www.yahoo.com/news/nbas-top-training-talent-share-173900292.html", "https://www.tonal.com/blog/lebron-james-training-tips/", "https://www.foxnews.com/health/the-lebron-james-workout.print"], days: [
            PlanDay("Gym session", [s("spider-man-crawl", 1), s("vertical-climber", 3, sec: 30, rest: 20, "No machine: do bear crawls."), s("inverted-row", 3, 8, 10, rest: 60), s("landmine-rotational-press", 3, 8, 12, rest: 60, "On each side."),
                s("multi-planar-lunge", 3, 3, rest: 60, "3 rounds on each side: forward, at an angle, to the side."), s("cable-lateral-chop", 3, 10, rest: 60, "On each side.")], note: "Before: about 10 minutes on a foam roller."),
            PlanDay("Trunk and jump", [s("pallof-press", 3, 8, 12, rest: 60, own), s("straight-arm-pulldown", 3, 8, 12, rest: 60, own), s("plank", 3, sec: 30, rest: 45, own), s("medicine-ball-overhead-jump", 3, 3, 6, rest: 150, "From a strength coach of his club. Wait 1 to 2 seconds after each landing.")])]),
        Plan(id: "lebron-yoga", name: "LeBron: yoga poses and ball balance", kind: .athlete, author: "The Plain Dealer (2009) and ESPN (2018)",
            summary: "The newspaper names these yoga poses, and says that he made the routine with his trainer. The ball drill is from his warm-up before games. No times are published.",
            week: "3 days (chosen by Heat)", progress: "Hold longer before you go deeper.", knee: "The two kneeling poses bend the knee as far as it goes. Leave them out after a knee injury until a clinician agrees.",
            sources: ["https://nikelebron.net/lebrons_extra_edge_devotion_to_yoga_helps_keep_james_healthy/", "https://www.espn.com.sg/nba/story/_/id/22778062/how-lebron-james-fixed-back-track-play-all-82-games-nba"], days: [
            PlanDay("Poses and balance", [s("downward-dog", 2, own), s("thunderbolt-pose", 2, own), s("hero-pose", 2, own), s("kneeling-ball-catch", 2, own), PlanItem("spider-man-crawl", 1, basis: .heat)])]),
        Plan(id: "westbrook", name: "Westbrook: balance strength and jumps", kind: .athlete, author: "STACK (Thunder years) and trainer Ron Everline (2020)",
            summary: "The first day has the sets of the magazine STACK. The second day comes from a sand session in 2020, with no counts. He keeps most of his gym work secret.",
            week: "2 days (chosen by Heat)", progress: addWeight, knee: jumps, sources: ["https://sports.yahoo.com/russell-westbrooks-explosive-speed-workout-091040734.html", "https://www.republicworld.com/sports/basketball/russell-westbrook-kevin-hart-undergo-grueling-training-sessions", "https://news.yahoo.com/nba-player-russell-westbrook-says-180614720.html"], days: [
            PlanDay("Balance strength", [s("suspended-row-on-ball", 3, 6, 10, rest: 90), s("one-leg-curl-to-press", 3, 8, rest: 90, "8 on each leg."), s("push-up-to-row", 2, 8, rest: 90, "8 on each side, 2 to 4 sets."), s("push-up", 1, 25, 50, "He does these each morning.")]),
            PlanDay("Jumps", [s("one-leg-jump", 3, 5, rest: 90, own), s("skater-jump", 3, 8, rest: 90, own), PlanItem("fast-feet", 3, basis: .heat)], note: "The source begins with sprints and backward runs on sand.")]),
        Plan(id: "curry-hips", name: "Curry: hips and one leg, for the ankles", kind: .athlete, author: "Keke Lyles and Brandon Payne (ESPN, 2016)",
            summary: "After many ankle injuries, his trainers moved the work from the ankles to the hips and glutes. About 90 percent of his leg work was on one leg. His trap bar deadlift went from about 200 lb to about 400 lb. No sets are published.",
            week: "2 days (chosen by Heat)", progress: addWeight, sources: ["https://africa.espn.com/nba/story/_/id/14750602/how-golden-state-warriors-stephen-curry-got-best-worst-ankles-sports", "https://www.espn.com/nba/playoffs/2015/story/_/id/13019137/2015-nba-playoffs-how-stephen-curry-put-ankle-issues-him"], days: [
            PlanDay("Hinge", [s("hip-airplane", 2, own), s("trap-bar-deadlift", 3, 5, rest: 180, own), s("one-leg-dumbbell-deadlift", 3, 6, 8, rest: 90, own), PlanItem("banded-one-leg-balance", 2, basis: .near, note: "Source: stand on one leg on a foam pad and catch a ball.")]),
            PlanDay("One leg", [s("hip-airplane", 2, own), s("reverse-lunge", 3, 6, 10, rest: 90, own), s("bulgarian-split-squat", 3, 6, 10, rest: 90, own), PlanItem("side-shuffle", 2, basis: .source, note: own)])]),
        Plan(id: "jordan-grover", name: "Jordan's trainer: jump sequence and core", kind: .athlete, author: "Tim Grover (STACK, on MaxPreps)",
            summary: "Sample sessions by Michael Jordan's trainer. The page calls the core circuit MJ-tested. It does not say that these are Jordan's exact sets.",
            week: "2 days, with 2 rest days or more between them", progress: "Jump sequence: first 1 or 2 rounds, then 3. Change the exercises every 4 weeks.", knee: jumps, sources: ["https://www.maxpreps.com/news/DTeDjT2PYk-Fn64Z6Krz2Q/train-like-mike.htm", "https://www.maxpreps.com/m/news/WpxTIZzCckWkptFeAcuDrw/how-michael-became-his-airness.htm"], days: [
            PlanDay("Jump sequence", [s("back-squat", 2, sec: 30, rest: 60, "Work for 30 seconds. Do not count repetitions."), s("floor-touch-squat-jump", 2, 6, 10, rest: 0), PlanItem("standing-quad-stretch", 2, seconds: 30, basis: .source)], note: "Do the three one after the other. Rest 3 minutes, then repeat."),
            PlanDay("Core circuit", [PlanItem("one-leg-reach-three", 2, basis: .near, note: "Source: reach forward on one leg, 10 to 15."), PlanItem("inchworm", 2, basis: .source, note: "10 to 15."), n("push-up", 2, 10, 15, rest: 45, "Source: with the hands on medicine balls."),
                s("medicine-ball-sit-up", 2, 10, 15, rest: 45), s("low-leg-raise", 2, 10, 15, rest: 45)])]),
        Plan(id: "kobe-gameday", name: "Kobe: ankles, hips and glutes before a game", kind: .athlete, author: "Lakers staff: Seto, Vitti, DiFrancesco (ESPN, 2015)",
            summary: "The staff describe the order of his game day: feet and Achilles, bands for the knee and ankle, then about 5 minutes of hips and glutes with a band. They do not name the moves. The 666 workout on the web has no source.",
            week: "Before each game or training", progress: "Bands: two sessions at the highest number of repetitions, then the next band.", sources: ["https://www.espn.com/nba/story/_/id/14427243/truehoop-presents-kobe-bryant-all-day-process"], days: [
            PlanDay("Before the game", [PlanItem("calf-stretch-straight", 1, basis: .near, note: "Source: toes, foot and Achilles."), PlanItem("banded-ankle-mobilisation", 1, basis: .near, note: "Source: band work for the range of the knee and ankle."), PlanItem("banded-lateral-walk", 2, basis: .near, note: "Source: hips and glutes with a band."),
                PlanItem("banded-clamshell", 1, basis: .near, note: "Source: hips and glutes with a band.")])]),
    ]

    static let athleteTennis: [Plan] = [
        Plan(id: "djokovic", name: "Djokovic: stretching, balance and footwork", kind: .athlete, author: "Novak Djokovic, coach Gebhard Gritsch, physio Milan Amanovic",
            summary: "The first day has moves that he or his coach named: his own flexibility challenge, footwork over bands and an intense jump rope. He stretches each day, but no page names the stretches, so Heat chose the other days. The 100 kettlebell swings on the web have no source.",
            week: "Each day, 10 to 20 minutes", progress: "Hold longer before you go deeper.", sources: ["https://www.tennis.com/news/articles/coco-gauff-responds-to-novak-djokovic-s-flexibility-challenge-in-preseason-training", "https://www.tennisnet.com/en/news/gebhard-gritsch-australian-open-final-2012-the-master-s-examination", "https://www.lbc.co.uk/news/sport/tennis/novak-djokovic-workout-age-fitness/", "https://www.puntodebreak.com/2015/12/30/asi-dia-dia-djokovic-segun-fisioterapeuta", "https://journal.aspetar.com/en/journals/volume-3-issue-1/novak-djokovic"], days: [
            PlanDay("Balance and footwork", [s("jump-rope", 3, sec: 30, rest: 30, own), s("band-footwork", 2, own), s("standing-figure-4-reach", 1), PlanItem("one-leg-stand", 2, basis: .near, note: "Source: balance on a half ball, one week after his knee surgery."), PlanItem("banded-lateral-walk", 2, basis: .near, note: "Source: circuits with bands.")]),
            PlanDay("Hips", heat("leg-swing-front", "leg-swing-side", "half-kneeling-hip-flexor", "figure-4-stretch", "butterfly-stretch")),
            PlanDay("Legs", heat("strap-hamstring-stretch", "standing-adductor-stretch", "calf-stretch-straight", "calf-stretch-bent")),
            PlanDay("Back and shoulders", heat("cat-cow", "open-book", "thread-the-needle", "doorway-chest-stretch", "childs-pose"))]),
        Plan(id: "nadal", name: "Nadal: before a match", kind: .athlete, author: "Other players about Rafael Nadal; a fitness blog (weak)",
            summary: "Players tell that he sprints and jumps in the locker room before a match. The shoulder day is from a blog with no named source, so it is weak. His team has published no gym plan.",
            week: "Before a match, and 2 shoulder days (chosen by Heat)", progress: "Bands: two sessions at the highest number of repetitions, then the next band.", knee: jumps, sources: ["https://thesportsrush.com/tennis-news-hes-doing-sprints-next-to-you-novak-djokovic-admits-being-intimidated-by-rafael-nadals-pre-match-routine-during-early-days/", "https://fitness4london.com/fitness-regimes-of-the-top-tennis-players/"], days: [
            PlanDay("Before a match", [PlanItem("fast-feet", 3, basis: .near, note: "Source: short sprints in the corridor."), n("jump-squat", 2, 5, rest: 60, "Source: fast jumps in place. " + own), PlanItem("side-shuffle", 2, basis: .heat), PlanItem("walking-lunge-turn", 1, basis: .near, note: "Source: swings with no ball.")]),
            PlanDay("Shoulder and balance", [s("banded-shoulder-external-rotation", 3, own), s("banded-shoulder-internal-rotation", 3, own), s("push-up-plus", 2, own), s("scapular-pull-up", 2, 6, 10, rest: 60, own), PlanItem("banded-one-leg-balance", 2, basis: .near, note: "Source: one leg on a half ball.")])]),
        Plan(id: "federer", name: "Federer: legs with jumps, quick throws", kind: .athlete, author: "Roger Federer (ShortList, 2012)",
            summary: "His own words: leg work in 3 sets of 7 to 12, together with jumps, and maybe 10 quick throws of a medicine ball. He changes the weight from set to set. He says that he never does push-ups.",
            week: "2 days (chosen by Heat)", progress: "Change the weight from set to set. Move fast.", knee: jumps, sources: ["https://www.shortlist.com/news/training-confidential-roger-federer", "https://www.swissinfo.ch/eng/life-aging/why-age-is-no-barrier-for-roger-federer/30280846", "https://www.tennismajors.com/atp/federer-fleet-of-foot-in-latest-rehab-update-595797.html"], days: [
            PlanDay("Legs and throws", [n("back-squat", 3, 7, 12, rest: 90, "He does not name the lift."), n("jump-squat", 3, 5, rest: 90, "Source: leg work together with jumps. " + own), s("medicine-ball-throw", 1, 10)], note: "Then run: 30 seconds fast, 30 seconds rest. He gives no number of repeats."),
            PlanDay("Footwork", [PlanItem("band-footwork", 3, basis: .near, note: "Source: in and out steps in a ladder, after his knee surgery."), PlanItem("side-shuffle", 3, basis: .near, note: "Source: turns around cones."), PlanItem("crossover-steps", 2, basis: .heat)], note: "His coach uses short rests of 25 and 90 seconds between efforts.")]),
        Plan(id: "alcaraz", name: "Alcaraz: power in the gym", kind: .athlete, author: "Carlos Alcaraz (own clip, described by Vitonica)",
            summary: "Five exercises from one clip, in the order of the clip. No sets are published.",
            week: "2 days (chosen by Heat)", progress: addWeight, knee: jumps, sources: ["https://www.vitonica.com/entrenamiento/calentamiento-carlos-alcaraz-que-se-aleja-mucho-comun-sus-ejercicios-fuerza-para-prevenir-lesiones"], days: [
            PlanDay("Gym", [s("lateral-lunge", 3, 6, 10, rest: 90, own), s("deadlift", 3, 5, rest: 150, own), s("skater-jump", 3, 6, rest: 90, "With a light weight at the chest in the clip. " + own), n("one-arm-high-cable-row", 3, 8, 10, rest: 90, "Source: a pull on a flywheel machine. Pull fast and go back slowly."), s("jump-squat", 3, 5, rest: 90, own)])]),
        Plan(id: "serena-nike", name: "Serena: partner workout by Nike (15 minutes)", kind: .athlete, author: "Trainer Ben Monk, Nike (Sports Illustrated, 2016)",
            summary: "She did this workout at a public event. Nike made it for everybody. It is not her training for tournaments, which is not published.",
            week: "1 to 3 days (chosen by Heat)", progress: "Work 5 seconds longer, up to 40. Then do more rounds.", knee: jumps, sources: ["https://www.si.com/edge/2016/07/12/serena-williams-kevin-hart-workout-nike-training"], days: [
            PlanDay("Warm-up and circuit", [s("bodyweight-squat", 1, sec: 20, rest: 0), PlanItem("heel-kicks", 1, seconds: 20, basis: .source), PlanItem("a-skip", 1, seconds: 20, basis: .source), PlanItem("hip-cars", 1, basis: .near, note: "Source: hip openers to the side."), s("push-up", 2, sec: 40, rest: 20, "With a partner: touch hands at the top."),
                n("one-arm-dumbbell-row", 2, sec: 40, rest: 20, "Source: rows against the hand of a partner."), s("lateral-lunge", 1, sec: 40, rest: 20, "With no weight."), s("side-plank-knee-drive", 2, sec: 40, rest: 20, "Both sides."), s("forward-lunge", 1, sec: 40, rest: 20), PlanItem("side-shuffle", 1, seconds: 40, basis: .source),
                s("skater-jump", 1, sec: 40, rest: 20), s("split-squat-jump", 1, sec: 20, rest: 20, "Heat chose the time."), PlanItem("fast-feet", 1, basis: .source), s("burpee", 2, sec: 20, rest: 30, "Heat chose the time.")])]),
        Plan(id: "murray", name: "Murray: simple lifts, then power", kind: .athlete, author: "Coach Matt Little (interview); Men's Health (weak)",
            summary: "His coach says that the simple lifts stay in all year, and that power work comes on top. The numbers of the power day come only from search results, so they are weak.",
            week: "2 days (chosen by Heat)", progress: addWeight, knee: jumps, sources: ["https://christianbosse.com/matt-little/", "http://www.menshealth.co.uk/workout/the-andy-murray-dynamic-strength-workout"], days: [
            PlanDay("Simple lifts", [s("deadlift", 3, 5, rest: 180, own), s("back-squat", 3, 5, rest: 180, own), s("walking-lunge", 3, 8, rest: 90, own), s("pull-up", 3, 5, 10, rest: 120, "His best was 26 in a row. " + own)]),
            PlanDay("Power", [s("medicine-ball-slam", 3, 5, rest: 30), s("overhead-triceps-extension", 3, 5, rest: 30), n("medicine-ball-throw", 3, 5, rest: 60, "Source: medicine ball twist."), n("split-squat-jump", 3, 4, rest: 90, "From another weak list: lunges together with split jumps.")])]),
    ]

    static let athleteSprint: [Plan] = [
        Plan(id: "lyles", name: "Noah Lyles: power lifts and sprint drills", kind: .athlete, author: "Noah Lyles (Men's Health, 2024)",
            summary: "He gave the four lifts and the sets himself. The drills are from his video about faster running. This is one of the best sources in this list.",
            week: "2 days (chosen by Heat)", progress: addWeight, knee: jumps, sources: ["https://www.aol.com/olympic-champion-noah-lyles-shares-185200225.html", "https://www.t3.com/active/workouts/olympic-gold-winner-noah-lyles-8-tips-to-increase-running-speed"], days: [
            PlanDay("Lifts", [s("power-clean", 3, 4, 6, rest: 180), s("box-squat", 3, 4, 6, rest: 180), s("barbell-bench-press", 3, 8, 10, rest: 120), s("hip-thrust", 3, 8, 10, rest: 120)]),
            PlanDay("Sprint drills", [s("pogo-hops", 1), s("high-knees", 1, own), s("a-skip", 2, own), s("b-skip", 2, own), s("c-skip", 2, own), s("carioca", 2, "First walk, then go faster.")])]),
        Plan(id: "bolt", name: "Usain Bolt: legs in the gym", kind: .athlete, author: "Bolt's own clips (listed by Bret Contreras)",
            summary: "A list of the exercises in his clips and in a film, with no sets. Bolt says that core and back work keeps the pain from his scoliosis away. The well-known list of core exercises, 3 times 10, has no origin.",
            week: "2 days (chosen by Heat)", progress: addWeight, sources: ["https://bretcontreras.com/how-does-usain-bolt-train/", "https://coachweb.com/sport/2095/mf-meets-olympic-champion-usain-bolt"], days: [
            PlanDay("Power and push", [s("hang-clean", 3, 5, rest: 150, "About 135 lb in the clips. " + own), s("leg-press", 3, 8, 10, rest: 120, own), s("step-up", 3, 8, rest: 90, own), s("sled-drag", 3, sec: 20, rest: 90, own)]),
            PlanDay("Hips and calves", [s("walking-lunge", 3, 8, rest: 90, own), n("donkey-kick", 3, 10, rest: 60, "Source: the same movement on a machine."), s("leg-extension", 3, 10, rest: 60, own), s("standing-calf-raise", 3, 10, 15, rest: 60, own), PlanItem("cable-knee-drive", 3, 10, basis: .near, note: "From a weak list."), PlanItem("prone-back-raise", 3, 10, basis: .heat)])]),
    ]
}
