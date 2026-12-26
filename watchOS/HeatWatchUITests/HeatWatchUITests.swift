import XCTest

/// Starts a soccer game on the watch, lets the simulated location move, stops it, and checks it was saved with GPS.
final class HeatWatchUITests: XCTestCase {
    /// Permission prompts (Health, then Location) come late and in several steps. Tap through them until `target`
    /// is hittable with no prompt above it.
    func clearPrompts(_ app: XCUIApplication, until target: XCUIElement, seconds: Double = 60) {
        let names = ["All Recorded Data and Future Data", "Review", "Turn On All", "Allow All", "Next", "Continue", "Allow", "Done",
                     "Allow While Using App", "Allow Once", "UIA.Health.Allow.Button", "Turn On All Categories"]
        let deadline = Date().addingTimeInterval(seconds)
        let system = XCUIApplication(bundleIdentifier: "com.apple.Carousel")
        var quiet = 0
        var dumped = false
        var once: Set<String> = []
        while Date() < deadline {
            var tapped = false
            outer: for host in [app, system] {
                for n in names {
                    for b in [host.buttons[n], host.cells.matching(NSPredicate(format: "label == %@", n)).firstMatch]
                    where b.exists && b.isHittable && !(n.hasPrefix("All Recorded") && once.contains(n)) {
                        print("PROMPT TAP: \(n)"); b.tap(); once.insert(n); tapped = true; break outer
                    }
                }
                let sw = host.switches.matching(NSPredicate(format: "value == '0' OR value == 0")).firstMatch
                if sw.exists, sw.isHittable { print("PROMPT SWITCH: \(sw.label)"); sw.tap(); tapped = true; break outer }
            }
            if !tapped {
                for host in [app, system] where host.buttons["Allow While Using App"].exists {
                    let b = host.buttons["Allow While Using App"]
                    if b.isHittable { b.tap() } else { host.swipeUp() }
                    print("PROMPT LOCATION"); tapped = true; break
                }
            }
            if !tapped, system.buttons["BackButton"].exists {
                let labels = system.buttons.allElementsBoundByIndex.map { "\($0.identifier)|\($0.label)" }
                print("SHEET BUTTONS: \(labels)")
                system.swipeUp(); tapped = true
            }
            if tapped {
                sleep(2)
                let shot = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
                shot.name = "after-tap"; shot.lifetime = .keepAlways; add(shot)
                print("SYSTEM STATE:\n\(system.debugDescription)")
            } else if !dumped, !(target.exists && target.isHittable) {
                print("STUCK SYSTEM STATE:\n\(system.debugDescription)"); dumped = true
            }
            if tapped { quiet = 0; sleep(1); continue }
            if target.exists && target.isHittable { quiet += 1; if quiet >= 6 { return } } else { quiet = 0 }
            sleep(1)
        }
        print("PROMPT STATE:\n\(app.debugDescription)")
    }

    func testRecordAGame() throws {
        let app = XCUIApplication()
        app.launch()
        endRunningGame(app)
        let soccer = revealSoccer(app)
        clearPrompts(app, until: soccer)
        // the Health sheet can come up a moment after the list (first launch): settle, clear again, then tap;
        // if the tap was swallowed by a sheet, tap once more
        sleep(3)
        clearPrompts(app, until: soccer, seconds: 10)
        soccer.tap()
        let clock = app.staticTexts["elapsed"]
        clearPrompts(app, until: clock, seconds: 30)
        if !clock.exists, soccer.exists {
            print("RETRY: Soccer tap did not start a game")
            soccer.tap()
            clearPrompts(app, until: clock, seconds: 30)
        }
        XCTAssertTrue(clock.waitForExistence(timeout: 10), "the game is running")
        let any = app.descendants(matching: .any)
        let gps = any.matching(NSPredicate(format: "label CONTAINS ' pts'")).firstMatch
        clearPrompts(app, until: gps, seconds: 60)
        XCTAssertTrue(gps.waitForExistence(timeout: 10), "GPS points arrive")
        sleep(20)
        add(attachment(app, "running"))
        print("GPS LINE: \(gps.label)")

        // pause: the clock stops and the page says so; resume goes on
        app.swipeRight()
        let pause = app.buttons["pause"]
        XCTAssertTrue(pause.waitForExistence(timeout: 5), "controls page")
        pause.tap()
        app.swipeLeft()
        XCTAssertTrue(any.matching(NSPredicate(format: "label == 'Paused'")).firstMatch.waitForExistence(timeout: 5), "paused shows")
        let held = clock.label; sleep(3)
        XCTAssertEqual(clock.label, held, "the clock stops while paused")
        add(attachment(app, "paused"))
        app.swipeRight()
        pause.tap()                                  // Resume
        XCTAssertTrue(clock.waitForExistence(timeout: 5))
        sleep(5)

        // end asks first; "Keep playing" is the safe choice
        app.swipeRight()
        let end = app.buttons["end"]
        XCTAssertTrue(end.waitForExistence(timeout: 5))
        end.tap()
        let confirm = app.buttons["End and save"]
        XCTAssertTrue(confirm.waitForExistence(timeout: 5), "End asks to confirm")
        add(attachment(app, "confirm"))
        confirm.tap()
        let saved = any.matching(NSPredicate(format: "label CONTAINS 'Saved'")).firstMatch
        XCTAssertTrue(saved.waitForExistence(timeout: 30), "the game is saved")
        let detail = app.staticTexts["done-text"]
        print("SAVED: \(detail.label)")
        XCTAssertTrue(detail.label.contains("GPS points"), "the saved line names the GPS points")
        XCTAssertNil(detail.label.range(of: #"(^|\s)0 GPS points"#, options: .regularExpression), "the route has points")
        add(attachment(app, "saved"))
    }

    /// Plain Start: no sport chosen. The game runs as "Game" and saves (Health type Other, the iPhone guesses).
    func testPlainStart() throws {
        let app = XCUIApplication()
        app.launch()
        endRunningGame(app)
        let start = app.buttons["start-any"]
        XCTAssertTrue(start.waitForExistence(timeout: 20), "the Start button is first")
        clearPrompts(app, until: start)
        sleep(3); clearPrompts(app, until: start, seconds: 10)
        add(attachment(app, "plain-list"))
        start.tap()
        let clock = app.staticTexts["elapsed"]
        clearPrompts(app, until: clock, seconds: 30)
        XCTAssertTrue(clock.waitForExistence(timeout: 10), "the game is running")
        let any = app.descendants(matching: .any)
        XCTAssertTrue(any.matching(NSPredicate(format: "label == 'Game'")).firstMatch.exists, "no sport: shown as Game")
        let gps = any.matching(NSPredicate(format: "label CONTAINS ' pts'")).firstMatch
        clearPrompts(app, until: gps, seconds: 60)
        sleep(10)
        add(attachment(app, "plain-running"))
        app.swipeRight()
        let end = app.buttons["end"]
        XCTAssertTrue(end.waitForExistence(timeout: 5))
        end.tap()
        app.buttons["End and save"].tap()
        let detail = app.staticTexts["done-text"]
        XCTAssertTrue(detail.waitForExistence(timeout: 30), "the game is saved")
        print("SAVED: \(detail.label)")
        XCTAssertTrue(detail.label.hasPrefix("Game"), "saved as Game")
    }

    /// The app is stopped during a game (as when watchOS ends it) and opened again: the workout must come back
    /// (WKApplicationDelegate.handleActiveWorkoutRecovery) and the game must go on, then save.
    func testGameSurvivesAnAppRestart() throws {
        let app = XCUIApplication()
        app.launch()
        endRunningGame(app)
        let soccer = revealSoccer(app)
        clearPrompts(app, until: soccer)
        sleep(3); clearPrompts(app, until: soccer, seconds: 10)
        soccer.tap()
        let clock = app.staticTexts["elapsed"]
        clearPrompts(app, until: clock, seconds: 30)
        XCTAssertTrue(clock.waitForExistence(timeout: 10), "the game is running")
        let gps = app.descendants(matching: .any).matching(NSPredicate(format: "label CONTAINS ' pts'")).firstMatch
        clearPrompts(app, until: gps, seconds: 60)
        XCTAssertTrue(gps.waitForExistence(timeout: 10), "GPS points arrive")
        sleep(15)
        let beforeLabel = gps.label
        let before = Int(beforeLabel.components(separatedBy: " pts").first?.split(separator: " ").last ?? "0") ?? 0
        print("RECOVERY: before restart: \(beforeLabel)")
        app.terminate()
        sleep(2)
        app.launch()
        let back = clock.waitForExistence(timeout: 30)
        print("RECOVERY: game back after restart: \(back), clock \(back ? clock.label : "-")")
        add(attachment(app, "after-restart"))
        XCTAssertTrue(back, "the running game comes back after a restart")
        guard back else { return }
        sleep(10)
        app.swipeRight()
        let end = app.buttons["end"]
        XCTAssertTrue(end.waitForExistence(timeout: 5))
        end.tap()
        let confirm = app.buttons["End and save"]
        XCTAssertTrue(confirm.waitForExistence(timeout: 5)); sleep(1)   // let the dialog finish appearing
        confirm.tap()
        let saved = app.descendants(matching: .any).matching(NSPredicate(format: "label CONTAINS 'Saved'")).firstMatch
        XCTAssertTrue(saved.waitForExistence(timeout: 30), "the recovered game saves")
        let savedText = app.staticTexts["done-text"].label
        print("RECOVERY SAVED: \(savedText)")
        // 15 s before the restart + 10 s after: points from before the restart must be in the route too
        let n = Int(savedText.components(separatedBy: CharacterSet.decimalDigits.inverted).filter { !$0.isEmpty }.last ?? "0") ?? 0
        XCTAssertGreaterThan(n, before, "GPS points from before the restart are kept (\(before) before, \(n) saved)")
    }

    /// The ⋯ button on a sport opens its formats; choosing one starts the game, and the saved game names it.
    func testStartWithAFormat() throws {
        let app = XCUIApplication()
        app.launch()
        endRunningGame(app)
        let options = app.buttons["options-pickleball"]
        XCTAssertTrue(options.waitForExistence(timeout: 20))
        clearPrompts(app, until: options)
        sleep(3); clearPrompts(app, until: options, seconds: 10)
        options.tap()
        let singles = app.buttons["format-singles"]
        XCTAssertTrue(singles.waitForExistence(timeout: 10), "the formats show")
        singles.tap()
        let clock = app.staticTexts["elapsed"]
        clearPrompts(app, until: clock, seconds: 30)
        XCTAssertTrue(clock.waitForExistence(timeout: 10), "the game starts")
        sleep(5)
        app.swipeRight()
        XCTAssertTrue(app.buttons["end"].waitForExistence(timeout: 5))
        app.buttons["end"].tap()
        endAndSave(app)
        let done = app.staticTexts["done-text"]
        XCTAssertTrue(done.waitForExistence(timeout: 30))
        print("FORMAT SAVED: \(done.label)")
        XCTAssertTrue(done.label.hasPrefix("Pickleball · Singles"), "the saved game names the format")
        app.buttons["New game"].tap()
        // the list remembers the choice
        let row = app.buttons["Pickleball"]
        XCTAssertTrue(row.waitForExistence(timeout: 10))
        XCTAssertTrue(app.staticTexts["Singles"].exists, "the list shows the remembered format")
    }

    /// Strength on the watch: an exercise, two sets, the rest clock, an app restart in the middle, then End and save.
    /// First part of the shared session: the iPhone test testJoinTheWatchSession goes on.
    func testLeaveAStrengthSessionOpen() throws {
        let app = XCUIApplication()
        app.launch()
        endRunningGame(app)
        let start = app.buttons["start-strength"]
        XCTAssertTrue(start.waitForExistence(timeout: 20))
        clearPrompts(app, until: start)
        sleep(3); clearPrompts(app, until: start, seconds: 10)
        start.tap()
        let addExercise = app.buttons["strength-add"]
        XCTAssertTrue(addExercise.waitForExistence(timeout: 30))
        addExercise.tap()
        let group = app.buttons["group-chest"]
        for _ in 0..<5 where !(group.exists && group.isHittable) { app.swipeUp() }
        group.tap()
        app.buttons["pick-barbell-bench-press"].tap()
        let log = app.buttons["log-set"]
        XCTAssertTrue(log.waitForExistence(timeout: 10))
        for _ in 0..<3 { app.buttons["plus"].tap() }
        log.tap()
        sleep(8)                                           // time for the message to the iPhone
    }

    /// Last part: the iPhone ended the session, so it ends here too.
    func testTheSharedSessionIsOver() throws {
        let app = XCUIApplication()
        app.launch()
        let done = app.staticTexts["strength-done"], start = app.buttons["start-strength"]
        let limit = Date().addingTimeInterval(60)
        while !done.exists && !start.exists && Date() < limit { usleep(300_000) }
        XCTAssertTrue(done.exists || start.exists, "no open session")
        XCTAssertFalse(app.buttons["strength-end"].exists)
        add(attachment(app, "shared-over"))
        sleep(8)
    }

    func testStrengthSession() throws {
        let app = XCUIApplication()
        app.launch()
        endRunningGame(app)
        let start = app.buttons["start-strength"]
        XCTAssertTrue(start.waitForExistence(timeout: 20))
        clearPrompts(app, until: start)
        sleep(3); clearPrompts(app, until: start, seconds: 10)
        start.tap()
        let addExercise = app.buttons["strength-add"]
        XCTAssertTrue(addExercise.waitForExistence(timeout: 30))
        addExercise.tap()
        let group = app.buttons["group-chest"]
        for _ in 0..<5 where !(group.exists && group.isHittable) { app.swipeUp() }
        group.tap()
        let press = app.buttons["pick-barbell-bench-press"]
        XCTAssertTrue(press.waitForExistence(timeout: 10))
        press.tap()
        let plus = app.buttons["plus"], log = app.buttons["log-set"]
        XCTAssertTrue(log.waitForExistence(timeout: 10))
        for _ in 0..<3 { plus.tap() }
        add(attachment(app, "watch-set"))
        log.tap()
        let rest = app.buttons["strength-rest"]
        XCTAssertTrue(rest.waitForExistence(timeout: 5), "the rest clock starts")
        rest.tap()
        log.tap()
        XCTAssertTrue(app.buttons["log-set"].label.contains("3"), "two sets are in the log: \(log.label)")
        app.terminate()
        app.launch()                                       // the open session comes back
        XCTAssertTrue(app.buttons["item-barbell-bench-press"].waitForExistence(timeout: 20), "the open session is kept")
        XCTAssertTrue(app.buttons["item-barbell-bench-press"].label.contains("2 sets"))
        add(attachment(app, "watch-strength"))
        let end = app.buttons["strength-end"]
        for _ in 0..<4 where !(end.exists && end.isHittable) { app.swipeUp() }
        end.tap()
        endAndSave(app)
        let done = app.staticTexts["strength-done"]
        XCTAssertTrue(done.waitForExistence(timeout: 60))
        print("STRENGTH SAVED: \(done.label)")
        XCTAssertTrue(done.label.contains("1 exercise, 2 working sets"))
        add(attachment(app, "watch-done"))
        sleep(8)                                           // time for the message to the iPhone
    }

    /// A game left running by an earlier run (the app takes it back at launch): end it, then start fresh.
    /// Soccer is below the Start button: clear the first-launch prompts (they block swipes), then scroll to it.
    func revealSoccer(_ app: XCUIApplication) -> XCUIElement {
        let start = app.buttons["start-any"], soccer = app.buttons["Soccer"]
        XCTAssertTrue(start.waitForExistence(timeout: 20))
        clearPrompts(app, until: start)
        for _ in 0..<5 where !(soccer.exists && soccer.isHittable) { app.swipeUp(); sleep(1) }
        XCTAssertTrue(soccer.waitForExistence(timeout: 5), "Soccer is in the list")
        return soccer
    }

    /// The question slides in; a tap during the slide does nothing. So wait, tap, and look if it went away.
    func endAndSave(_ app: XCUIApplication) {
        let b = app.buttons["End and save"]
        XCTAssertTrue(b.waitForExistence(timeout: 10), "End asks to confirm")
        for _ in 0..<4 where b.exists { sleep(2); if b.exists && b.isHittable { b.tap() }; sleep(2) }
    }

    /// A guided routine: skip to the end, do some repetitions, end and save.
    func testGuidedMobility() throws {
        let app = XCUIApplication()
        app.launch()
        endRunningGame(app)
        let start = app.buttons["start-mobility"]
        XCTAssertTrue(start.waitForExistence(timeout: 20))
        clearPrompts(app, until: start)
        sleep(3); clearPrompts(app, until: start, seconds: 10)
        start.tap()
        let routine = app.buttons["routine-hip-rotation"]
        _ = app.buttons["routine-builtin-before-game"].waitForExistence(timeout: 10)
        for _ in 0..<20 where !(routine.exists && routine.isHittable) {          // small steps: a swipe jumps over the row
            XCUIDevice.shared.rotateDigitalCrown(delta: 0.15); usleep(500_000)
        }
        XCTAssertTrue(routine.exists && routine.isHittable, "the routine is in the list")
        add(attachment(app, "mobility-list"))
        routine.tap()
        let go = app.buttons["routine-start"]
        XCTAssertTrue(go.waitForExistence(timeout: 10))
        add(attachment(app, "mobility-routine"))
        go.tap()
        let move = app.staticTexts["guided-move"]
        clearPrompts(app, until: move, seconds: 30)
        XCTAssertTrue(move.waitForExistence(timeout: 10), "the session is open")
        add(attachment(app, "mobility-step"))
        var reps = 0
        for _ in 0..<12 where reps < 2 {
            if app.buttons["guided-done"].exists { app.buttons["guided-done"].tap(); reps += 1 } else { app.buttons["guided-skip"].tap() }
            sleep(1)
        }
        XCTAssertEqual(reps, 2, "the band work waits for a tap")
        let end = app.buttons["guided-end"]
        for _ in 0..<10 where !(end.exists && end.isHittable) { app.swipeUp() }
        add(attachment(app, "mobility-steps-text"))
        end.tap(); endAndSave(app)
        XCTAssertTrue(app.staticTexts["mobility-done"].waitForExistence(timeout: 20), "the session is saved")
        add(attachment(app, "mobility-saved"))
        let close = app.buttons["mobility-close"]
        for _ in 0..<5 where !(close.exists && close.isHittable) { app.swipeUp() }
        close.tap()
        XCTAssertTrue(app.buttons["start-any"].waitForExistence(timeout: 10))
        sleep(8)                                           // time for the message to the iPhone
    }

    /// The plan day of the iPhone (testUseAPlanForTheWatch): start its strength part, see the plan line, log a set, save.
    func testPlanDayOnTheWatch() throws {
        let app = XCUIApplication()
        app.launch()
        endRunningGame(app)
        let plan = app.buttons["start-plan"]
        XCTAssertTrue(app.buttons["start-any"].waitForExistence(timeout: 20))
        clearPrompts(app, until: app.buttons["start-any"])
        XCTAssertTrue(plan.waitForExistence(timeout: 60), "the plan of the iPhone arrives")
        for _ in 0..<4 where !plan.isHittable { app.swipeUp() }
        add(attachment(app, "watch-home"))
        plan.tap()
        let start = app.buttons["plan-strength"]
        XCTAssertTrue(start.waitForExistence(timeout: 10))
        for _ in 0..<4 where !start.isHittable { app.swipeUp() }
        add(attachment(app, "watch-plan"))
        start.tap()
        let item = app.buttons.matching(NSPredicate(format: "identifier BEGINSWITH 'item-'")).firstMatch, log = app.buttons["log-set"]
        let limit = Date().addingTimeInterval(30)
        while !item.exists && !log.exists && Date() < limit { usleep(300_000) }
        add(attachment(app, "watch-plan-session"))
        if !log.exists { item.tap() }
        XCTAssertTrue(log.waitForExistence(timeout: 10))
        XCTAssertTrue(app.descendants(matching: .any)["plan-line"].firstMatch.exists, "the set page shows the plan")
        for _ in 0..<3 { app.buttons["plus"].tap() }
        add(attachment(app, "watch-plan-set"))
        log.tap()
        let rest = app.buttons["strength-rest"]
        if rest.waitForExistence(timeout: 5) { rest.tap() }
        app.terminate(); app.launch()                      // back at the list of the open session
        let end = app.buttons["strength-end"]
        XCTAssertTrue(app.buttons["strength-add"].waitForExistence(timeout: 20) || end.exists)
        for _ in 0..<12 where !(end.exists && end.isHittable) { app.swipeUp() }
        end.tap(); endAndSave(app)
        XCTAssertTrue(app.staticTexts["strength-done"].waitForExistence(timeout: 60))
        add(attachment(app, "watch-plan-done"))
        sleep(8)
    }

    func endRunningGame(_ app: XCUIApplication) {
        if app.buttons["guided-skip"].waitForExistence(timeout: 2) {
            let end = app.buttons["guided-end"]
            for _ in 0..<10 where !(end.exists && end.isHittable) { app.swipeUp() }
            end.tap(); app.buttons["Discard"].tap()
        }
        // a strength session left open by an earlier test hides the sport list
        if app.buttons["strength-add"].waitForExistence(timeout: 4) {
            let end = app.buttons["strength-end"]
            for _ in 0..<5 where !(end.exists && end.isHittable) { app.swipeUp() }
            end.tap(); app.buttons["Discard"].tap()
        }
        // a game left by an earlier test that could not be taken back shows "Problem": start fresh
        if app.buttons["New game"].waitForExistence(timeout: 4) {
            print("RECOVERY: problem screen at launch: \(app.staticTexts["done-text"].label)")
            app.buttons["New game"].tap()
        }
        guard app.staticTexts["elapsed"].waitForExistence(timeout: 8) else { return }
        print("RECOVERY: a running game was taken back at launch")
        app.swipeRight()
        if app.buttons["end"].waitForExistence(timeout: 5) { app.buttons["end"].tap() }
        if app.buttons["End and save"].waitForExistence(timeout: 5) { app.buttons["End and save"].tap() }
        let newGame = app.buttons["New game"]
        if newGame.waitForExistence(timeout: 30) { newGame.tap() }
    }

    func attachment(_ app: XCUIApplication, _ name: String) -> XCTAttachment {
        let a = XCTAttachment(screenshot: app.screenshot())
        a.name = name
        a.lifetime = .keepAlways
        return a
    }
}
