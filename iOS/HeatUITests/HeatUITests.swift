import XCTest

/// Runs the real Apple Health path in the simulator: permission sheet, list, game page with heatmap and numbers,
/// and the Start button (which must answer with a message, success or a clear error).
final class HeatUITests: XCTestCase {
    /// The Health sheet (served by another process, so match by its fixed identifiers): select all, then Allow.
    func allowHealthIfAsked(_ app: XCUIApplication) {
        let all = app.cells["UIA.Health.AuthSheet.AllCategoryButton"]
        guard all.waitForExistence(timeout: 10) else { return }
        all.tap()
        let allow = app.buttons["UIA.Health.Allow.Button"]   // labelled "Continue" on iOS 27
        for _ in 0..<6 where !(allow.exists && allow.isHittable) { app.swipeUp() }
        XCTAssertTrue(allow.waitForExistence(timeout: 5), "the Health sheet has Allow")
        allow.tap()
        // iOS 27: a second page asks how much history to share; take all, then Allow.
        let history = app.descendants(matching: .any)
            .matching(NSPredicate(format: "label BEGINSWITH 'All Recorded Data'")).firstMatch
        if history.waitForExistence(timeout: 5) {
            history.tap()
            let ok = app.buttons.matching(NSPredicate(format: "label == 'Allow'")).firstMatch
            XCTAssertTrue(ok.waitForExistence(timeout: 5))
            ok.tap()
        }
        XCTAssertTrue(all.waitForNonExistence(timeout: 10), "the Health sheet closes")
    }

    /// The seeded 20 min soccer game (other soccer rows can come from the watch tests).
    /// Looks for a row: first down the list, then back up (rows load lazily).
    func find(_ app: XCUIApplication, _ e: XCUIElement) -> Bool {
        for k in 0..<24 {
            if e.waitForExistence(timeout: k == 0 ? 20 : 1.5) { return true }
            if k < 12 { app.swipeUp() } else { app.swipeDown() }
        }
        return e.exists
    }

    /// Scrolls down to it: the list loads rows lazily, and newer games push it down.
    func seededSoccer(_ app: XCUIApplication) -> XCUIElement {
        let row = app.buttons.matching(NSPredicate(format: "identifier == 'game-soccer' AND label CONTAINS '20 min'")).firstMatch
        _ = app.buttons["start-soccer"].waitForExistence(timeout: 20)
        for _ in 0..<15 {
            if row.waitForExistence(timeout: 2) { break }
            app.swipeUp()
        }
        return row
    }

    func testSeededGameShowsHeatmapAndNumbers() throws {
        let app = XCUIApplication()
        app.launchArguments = ["-seed-game"]
        app.launch()
        allowHealthIfAsked(app)   // share + read for the seed
        allowHealthIfAsked(app)   // read for the list (may not ask again)
        let row = seededSoccer(app)
        XCTAssertTrue(row.waitForExistence(timeout: 30), "the seeded soccer workout is in the list")
        add(attachment(app, "list"))
        row.tap()
        XCTAssertTrue(distance(app).waitForExistence(timeout: 20), "the game page shows numbers")
        let map = app.descendants(matching: .any)["satellite-heatmap"].firstMatch
        XCTAssertTrue(map.exists, "the map is there")
        print("MAP LABEL: \(map.label)")
        XCTAssertTrue(map.label.hasPrefix("Satellite map"), "the map has a spoken description")
        XCTAssertTrue(app.staticTexts["field-line"].exists, "the field line says which field")
        XCTAssertTrue(app.buttons["share-heat"].exists, "the share button is there")
        // every map view opens; replay plays
        for mode in ["Runs", "Replay", "Path", "Heat"] {
            app.segmentedControls["map-mode"].buttons[mode].tap()
            XCTAssertTrue(app.segmentedControls["map-mode"].buttons[mode].isSelected, "\(mode) view is selected")
            if mode == "Replay" {
                let play = app.buttons["replay-play"]
                XCTAssertTrue(play.waitForExistence(timeout: 5))
                play.tap(); sleep(2); play.tap()
                add(attachment(app, "replay"))
            }
        }
        app.swipeUp()
        XCTAssertTrue(app.otherElements["intensity"].exists || app.staticTexts["Intensity"].exists, "the intensity card is there")
        XCTAssertFalse(app.staticTexts.matching(NSPredicate(format: "label BEGINSWITH 'This workout has no GPS route'")).firstMatch.exists, "the game has a route")
        add(attachment(app, "game"))
    }

    /// Plain-Start games: the small-court game is guessed as pickleball; Change sets basketball and Heat remembers
    /// it; the indoor game has no GPS, asks for the sport, then shows a drawn court.
    func testPlainStartGamesGetASport() throws {
        let app = XCUIApplication()
        app.launchArguments = ["-seed-game", "-seed-auto", "-reset-sports"]
        app.launch()
        allowHealthIfAsked(app)
        allowHealthIfAsked(app)
        let guessed = app.buttons["auto-pickleball"].firstMatch
        XCTAssertTrue(app.buttons["start-soccer"].waitForExistence(timeout: 40), "the list is loaded")
        XCTAssertTrue(find(app, guessed), "the plain-Start court game is guessed as pickleball")
        XCTAssertTrue(app.staticTexts["guessed"].firstMatch.exists, "the list marks it as guessed")
        add(attachment(app, "auto-list"))
        guessed.tap()
        let row = app.descendants(matching: .any)["sport-row"].firstMatch
        XCTAssertTrue(row.waitForExistence(timeout: 20), "the game page shows the sport row")
        XCTAssertTrue(app.staticTexts.matching(NSPredicate(format: "label BEGINSWITH 'Guessed'")).firstMatch.exists)
        XCTAssertTrue(app.descendants(matching: .any)["satellite-heatmap"].firstMatch.waitForExistence(timeout: 20))
        add(attachment(app, "auto-guessed"))
        app.buttons["change-sport"].firstMatch.tap()
        app.buttons["Basketball"].firstMatch.tap()
        XCTAssertTrue(app.staticTexts.matching(NSPredicate(format: "label BEGINSWITH 'Set by you'")).firstMatch
            .waitForExistence(timeout: 10), "the change is kept")
        add(attachment(app, "auto-changed"))
        app.navigationBars.buttons.firstMatch.tap()
        XCTAssertTrue(find(app, app.buttons["auto-basketball"].firstMatch), "the list shows the new sport")
        let indoor = app.buttons["auto-none"].firstMatch
        XCTAssertTrue(find(app, indoor), "the indoor game is in the list, sport not known")
        XCTAssertTrue(app.staticTexts["choose sport"].firstMatch.exists)
        indoor.tap()
        XCTAssertTrue(app.buttons["change-sport"].firstMatch.waitForExistence(timeout: 20))
        app.buttons["change-sport"].firstMatch.tap()
        app.buttons["Pickleball"].firstMatch.tap()
        XCTAssertTrue(app.descendants(matching: .any)["drawn-court"].firstMatch.waitForExistence(timeout: 10),
                      "an indoor game shows a drawn court")
        add(attachment(app, "indoor-court"))
    }

    func testStartButtonAnswers() throws {
        let app = XCUIApplication()
        app.launch()
        allowHealthIfAsked(app)
        let start = app.buttons["start-soccer"]
        XCTAssertTrue(start.waitForExistence(timeout: 10))
        start.tap()
        let msg = app.staticTexts["start-message"]
        XCTAssertTrue(msg.waitForExistence(timeout: 40), "a start shows a message")   // the app gives up after 15 s; slack for a loaded Mac
        add(attachment(app, "start"))
        print("START MESSAGE: \(msg.label)")
        // when the watch opened, the list shows the game as running until it is saved
        if msg.label.hasPrefix("Heat opened") {
            let live = app.descendants(matching: .any)["live-game"]
            XCTAssertTrue(live.waitForExistence(timeout: 5), "the running game shows in the list")
            print("LIVE ROW: \(live.label)")
        }
    }

    /// The opt-in field lookup: tap "Find the real field", the app asks OpenStreetMap (the seeded game is at a
    /// public test point in London) and then shows a field or says why not.
    func testFindTheRealField() throws {
        let app = XCUIApplication()
        app.launchArguments = ["-seed-game"]
        app.launch()
        allowHealthIfAsked(app)
        let row = seededSoccer(app)
        XCTAssertTrue(row.waitForExistence(timeout: 30))
        // the newest soccer game: the one the watch test just recorded on the test pitch
        let rows = app.buttons.matching(identifier: "game-soccer")
        rows.element(boundBy: 0).tap()
        let find = app.buttons["find-field"]
        guard find.waitForExistence(timeout: 20) else {
            print("FIELD: looked up before: \(app.staticTexts["field-line"].label)"); return
        }
        find.tap()
        let line = app.staticTexts["field-line"]
        let answered = NSPredicate { _, _ in
            line.label.hasPrefix("On ") || app.staticTexts.matching(NSPredicate(format:
                "label BEGINSWITH 'No mapped fields' OR label CONTAINS 'none fits' OR label CONTAINS 'servers are busy' OR label BEGINSWITH 'No internet'")).count > 0
        }
        expectation(for: answered, evaluatedWith: NSObject())
        waitForExpectations(timeout: 70)           // the app gives up after 45 s
        print("FIELD: \(line.label)")
        // reopen after a lookup that worked: the saved answer shows, with no second request
        guard !app.staticTexts.matching(NSPredicate(format: "label CONTAINS 'servers are busy' OR label BEGINSWITH 'No internet'")).firstMatch.exists else { return }
        app.navigationBars.buttons.element(boundBy: 0).tap()
        rows.element(boundBy: 0).tap()
        XCTAssertTrue(app.staticTexts["field-line"].waitForExistence(timeout: 20))
        XCTAssertFalse(app.buttons["find-field"].waitForExistence(timeout: 3), "no lookup button after a lookup")
        XCTAssertFalse(app.staticTexts.matching(NSPredicate(format: "label CONTAINS 'NSURLErrorDomain'")).count > 0, "no raw error text")
        add(attachment(app, "field"))
    }

    /// The same flow with the lookup answered from saved real outlines (no network): the game the watch test
    /// recorded on the test pitch must snap to that pitch, and reopening must show it from the cache.
    func testFieldLookupMatchesTheStadium() throws {
        let app = XCUIApplication()
        app.launchArguments = ["-osm-local"]
        app.launch()
        allowHealthIfAsked(app)
        let rows = app.buttons.matching(identifier: "game-soccer")
        XCTAssertTrue(rows.firstMatch.waitForExistence(timeout: 30))
        rows.element(boundBy: 0).tap()
        let line = app.staticTexts["field-line"]
        XCTAssertTrue(line.waitForExistence(timeout: 20))
        let find = app.buttons["find-field"]
        if find.waitForExistence(timeout: 5) { find.tap() }
        let mapped = NSPredicate(format: "label BEGINSWITH 'On '")
        expectation(for: mapped, evaluatedWith: line)
        waitForExpectations(timeout: 20)
        print("FIELD LOCAL: \(line.label)")
        add(attachment(app, "stadium"))
        app.navigationBars.buttons.element(boundBy: 0).tap()
        rows.element(boundBy: 0).tap()
        XCTAssertTrue(line.waitForExistence(timeout: 20))
        XCTAssertTrue(line.label.hasPrefix("On "), "the saved answer is used on reopening")
    }

    /// Share: the first tap makes the image, the second opens the system share sheet with it.
    func testShareSheetOpens() throws {
        let app = XCUIApplication()
        app.launch()
        allowHealthIfAsked(app)
        let rows = app.buttons.matching(identifier: "game-soccer")
        XCTAssertTrue(rows.firstMatch.waitForExistence(timeout: 30))
        rows.element(boundBy: 0).tap()
        let share = app.buttons["share-heat"]
        XCTAssertTrue(share.waitForExistence(timeout: 20))
        share.tap()                                            // make the image
        let ready = NSPredicate(format: "label == 'Share heatmap image'")
        expectation(for: ready, evaluatedWith: share)
        waitForExpectations(timeout: 30)
        share.tap()                                            // open the sheet
        let sheet = app.descendants(matching: .any).matching(NSPredicate(format:
            "label IN {'Save Image', 'Copy', 'Copy Photo', 'Save to Files'} OR identifier == 'ActivityListView'")).firstMatch
        XCTAssertTrue(sheet.waitForExistence(timeout: 15), "the share sheet opens")
        print("SHARE: sheet shows '\(sheet.label)'")
        add(attachment(app, "share-sheet"))
    }

    /// The newest game (in the simulator run, one the watch test recorded) opens with a route, not "no GPS route".
    func testNewestGameHasRoute() throws {
        let app = XCUIApplication()
        app.launch()
        allowHealthIfAsked(app)
        let row = app.buttons.matching(NSPredicate(format: "identifier BEGINSWITH 'game-'")).firstMatch
        XCTAssertTrue(row.waitForExistence(timeout: 20))
        print("NEWEST ROW: \(row.label)")
        row.tap()
        XCTAssertTrue(distance(app).waitForExistence(timeout: 20))
        XCTAssertFalse(app.staticTexts.matching(NSPredicate(format: "label BEGINSWITH 'This workout has no GPS route'")).firstMatch.exists, "the game has a route")
        add(attachment(app, "newest"))
    }

    /// The Distance number (its tile is one combined accessibility element, "2.58 km, Distance").
    /// The real strength flow: start a session, add an exercise, log two sets, stop the app in the session,
    /// open it again, finish, and stop and open again: the session and its sets are still there.
    func testStrengthSessionIsLoggedAndKept() throws {
        let app = XCUIApplication()
        app.launchArguments = ["-strength-test", "-strength-reset"]
        app.launch()
        allowHealthIfAsked(app)
        app.tabBars.buttons["Strength"].tap()
        XCTAssertTrue(app.buttons["strength-start"].waitForExistence(timeout: 20), "the Strength tab has Start session")
        app.buttons["strength-start"].tap()
        XCTAssertTrue(app.buttons["add-exercise"].waitForExistence(timeout: 10))
        app.buttons["add-exercise"].tap()
        let search = app.searchFields.firstMatch
        XCTAssertTrue(search.waitForExistence(timeout: 10))
        search.tap()
        search.typeText("back squat")
        let pick = app.buttons["pick-back-squat"]
        XCTAssertTrue(pick.waitForExistence(timeout: 10), "the search finds the barbell back squat")
        pick.tap()

        let weight = app.textFields["weight-back-squat"], reps = app.textFields["reps-back-squat"]
        let log = app.buttons["log-back-squat"]
        XCTAssertTrue(weight.waitForExistence(timeout: 10))
        XCTAssertFalse(log.isEnabled, "no set can be logged with empty fields")
        weight.tap(); weight.typeText("225")
        reps.tap(); reps.typeText("5")
        log.tap()
        let rows = app.descendants(matching: .any).matching(identifier: "set-row")
        XCTAssertTrue(rows.firstMatch.waitForExistence(timeout: 10))
        print("STRENGTH SET: \(rows.firstMatch.label)")
        XCTAssertTrue(rows.firstMatch.label.contains("225 lb × 5"), "pounds are shown exactly as typed")
        XCTAssertTrue(app.staticTexts["rest-clock"].waitForExistence(timeout: 5), "the rest clock starts after a set")
        XCTAssertEqual(weight.value as? String, "225", "the fields keep the last set for the next set")
        log.tap()
        XCTAssertEqual(rows.count, 2)

        // Stop the app in the session: nothing is lost.
        app.terminate()
        app.launchArguments = ["-strength-test"]
        app.launch()
        app.tabBars.buttons["Strength"].tap()
        let go = app.buttons["strength-continue"]
        XCTAssertTrue(go.waitForExistence(timeout: 20), "the open session is still there after a restart")
        print("STRENGTH DRAFT: \(go.label)")
        XCTAssertTrue(go.label.contains("2 sets"))
        go.tap()
        XCTAssertTrue(app.buttons["finish-session"].waitForExistence(timeout: 10))
        XCTAssertEqual(rows.count, 2)
        app.buttons["finish-session"].tap()
        let save = app.buttons["Finish and save"].firstMatch      // the dialog lists its button two times
        XCTAssertTrue(save.waitForExistence(timeout: 10))
        save.tap()
        allowHealthIfAsked(app)                                   // the first save asks to write workouts
        let row = app.descendants(matching: .any).matching(identifier: "session-row").firstMatch
        XCTAssertTrue(row.waitForExistence(timeout: 20), "the finished session is in the list")
        print("STRENGTH ROW: \(row.label)")
        XCTAssertTrue(row.label.contains("2 sets") && row.label.contains("Barbell back squat"))
        // The save to Apple Health runs after the session closes: wait for it on the session page before the restart.
        row.tap()
        let health = app.descendants(matching: .any)["health-line"].firstMatch
        XCTAssertTrue(health.waitForExistence(timeout: 10))
        expectation(for: NSPredicate(format: "label CONTAINS 'Saved as a workout'"), evaluatedWith: health)
        waitForExpectations(timeout: 60)

        app.terminate()
        app.launch()
        app.tabBars.buttons["Strength"].tap()
        XCTAssertTrue(row.waitForExistence(timeout: 20), "the session is still there after a restart")
        XCTAssertTrue(app.buttons["strength-start"].exists, "no session is open now")
        row.tap()
        let sets = app.descendants(matching: .any).matching(identifier: "detail-set")
        XCTAssertTrue(sets.firstMatch.waitForExistence(timeout: 10))
        XCTAssertEqual(sets.count, 2)
        XCTAssertTrue(sets.firstMatch.label.contains("225 lb × 5"))
        XCTAssertTrue(health.waitForExistence(timeout: 5))
        let note = app.staticTexts["health-note"]
        print("STRENGTH HEALTH: \(health.label) \(note.exists ? note.label : "")")
        XCTAssertTrue(health.label.contains("Saved as a workout"), "one workout in Apple Health for the session")
    }

    /// Progress: 8 made-up weeks of squats that get heavier show "Stronger", a graph, the records, and the muscle sets.
    func testStrengthProgressShowsTrendAndRecords() throws {
        let app = XCUIApplication()
        app.launchArguments = ["-strength-test", "-strength-reset", "-strength-seed"]
        app.launch()
        allowHealthIfAsked(app)
        app.tabBars.buttons["Strength"].tap()
        let row = app.descendants(matching: .any)["progress-back-squat"].firstMatch
        XCTAssertTrue(row.waitForExistence(timeout: 20), "the squat has a progress row")
        print("STRENGTH PROGRESS: \(row.label)")
        XCTAssertTrue(row.label.contains("Stronger"), "heavier squats each week = stronger")
        row.tap()
        XCTAssertTrue(app.descendants(matching: .any)["progress-chart"].firstMatch.waitForExistence(timeout: 10), "the graph is shown")
        for (metric, title) in [("Reps", "Sets and repetitions"), ("Volume", "Volume: weight"), ("Weight", "Weight used (lb)")] {
            app.segmentedControls["graph-metric"].buttons[metric].tap()
            XCTAssertTrue(app.staticTexts.matching(NSPredicate(format: "label BEGINSWITH %@", title)).firstMatch.waitForExistence(timeout: 5), "\(metric) graph")
            add(attachment(app, "graph-\(metric)"))
        }
        let trend = app.descendants(matching: .any)["trend-line"].firstMatch
        XCTAssertTrue(trend.exists)
        for _ in 0..<4 where !app.descendants(matching: .any)["record-heaviestWeight"].firstMatch.exists { app.swipeUp() }
        let record = app.descendants(matching: .any)["record-heaviestWeight"].firstMatch
        XCTAssertTrue(record.waitForExistence(timeout: 5))
        print("STRENGTH RECORD: \(record.label)")
        XCTAssertTrue(record.label.contains("255 lb"), "the heaviest set of the 8 weeks is 255 lb")
        app.navigationBars.buttons.firstMatch.tap()
        let muscles = app.descendants(matching: .any)["muscle-week"].firstMatch
        XCTAssertTrue(muscles.waitForExistence(timeout: 10))
        muscles.tap()
        XCTAssertTrue(app.descendants(matching: .any)["muscle-chart"].firstMatch.waitForExistence(timeout: 10))
    }

    /// The animation is in the app and it moves: from the library, and from an open session.
    func testExerciseAnimationPlays() throws {
        let app = XCUIApplication()
        app.launchArguments = ["-tab", "strength", "-strength-test", "-strength-reset", "-strength-seed"]
        app.launch()
        allowHealthIfAsked(app)
        func checkClip(_ place: String) {
            let clip = app.descendants(matching: .any)["figure"].firstMatch
            XCTAssertTrue(clip.waitForExistence(timeout: 15), "the animation is on the page (\(place))")
            sleep(2)
            let first = clip.screenshot().pngRepresentation
            var moved = false
            for _ in 0..<5 where !moved { usleep(700_000); moved = clip.screenshot().pngRepresentation != first }
            print("STRENGTH CLIP: \(place) moved \(moved)")
            XCTAssertTrue(moved, "the animation moves (\(place))")
        }
        let library = app.descendants(matching: .any)["library"].firstMatch
        XCTAssertTrue(library.waitForExistence(timeout: 20))
        library.tap()
        let search = app.searchFields.firstMatch
        XCTAssertTrue(search.waitForExistence(timeout: 10))
        search.tap(); search.typeText("lat pulldown")
        app.descendants(matching: .any)["library-lat-pulldown"].firstMatch.tap()
        checkClip("library")
        app.buttons["figure-back"].tap()
        checkClip("library, back view")
        add(attachment(app, "exercise-back"))
        app.buttons["figure-play"].tap()
        let still = app.descendants(matching: .any)["figure"].firstMatch
        sleep(1); let a = still.screenshot().pngRepresentation; sleep(2)
        XCTAssertEqual(a, still.screenshot().pngRepresentation, "the figure stops")
        app.sliders["figure-slider"].adjust(toNormalizedSliderPosition: 0.45)
        sleep(1); XCTAssertNotEqual(a, still.screenshot().pngRepresentation, "the slider moves the figure")
        let wrong = app.descendants(matching: .any)["mistake-0"].firstMatch
        for _ in 0..<5 where !(wrong.exists && wrong.isHittable) { app.swipeUp() }
        wrong.tap(); XCTAssertTrue(app.staticTexts["Wrong"].waitForExistence(timeout: 10), "the mistake shows next to the correct movement")
        sleep(2); add(attachment(app, "mistake"))

        app.terminate()
        app.launchArguments = ["-tab", "strength", "-strength-test"]
        app.launch()
        XCTAssertTrue(app.buttons["strength-continue"].waitForExistence(timeout: 20))
        app.buttons["strength-continue"].tap()
        let guide = app.buttons["guide-back-squat"]
        XCTAssertTrue(guide.waitForExistence(timeout: 10))
        guide.tap()
        checkClip("session")
        app.buttons["guide-done"].tap()
        XCTAssertTrue(app.buttons["log-back-squat"].waitForExistence(timeout: 10), "the session is still open below")
    }

    /// A walk and an example Strava run are in the list next to the games; each opens its page. The week counts them.
    func testOtherActivitiesAndTheWeek() throws {
        let app = XCUIApplication()
        app.launchArguments = ["-seed-game", "-seed-walk", "-strava-example"]
        app.launch()
        allowHealthIfAsked(app)
        allowHealthIfAsked(app)
        let walk = app.buttons["other-Walk"].firstMatch
        XCTAssertTrue(find(app, walk), "the walk is in the list")
        add(attachment(app, "activities"))
        walk.tap()
        XCTAssertTrue(app.descendants(matching: .any).matching(NSPredicate(format: "label CONTAINS '45:00'")).firstMatch
            .waitForExistence(timeout: 10), "the walk took 45 minutes")
        app.navigationBars.buttons.firstMatch.tap()
        let run = app.buttons["strava-row"].firstMatch
        XCTAssertTrue(find(app, run), "the example Strava run is in the list")
        run.tap()
        XCTAssertTrue(app.descendants(matching: .any).matching(NSPredicate(format: "label CONTAINS '5.02 km' AND NOT (label CONTAINS 'Strava')")).firstMatch
            .waitForExistence(timeout: 10))
        add(attachment(app, "strava"))

        app.tabBars.buttons["Week"].tap()
        let easy = app.descendants(matching: .any)["week-easy"].firstMatch
        XCTAssertTrue(easy.waitForExistence(timeout: 30))
        print("WEEK EASY: \(easy.label)")
        XCTAssertFalse(easy.label.contains(" 0 of"), "the walk counts as easy time")
        add(attachment(app, "week"))
        app.buttons["settings"].tap()
        XCTAssertTrue(app.buttons["settings-done"].waitForExistence(timeout: 10))
        for _ in 0..<4 where !app.buttons["strava-connect"].isHittable { app.swipeUp() }
        XCTAssertFalse(app.buttons["strava-connect"].isEnabled, "Strava cannot connect without a key")
        add(attachment(app, "settings"))
        app.buttons["settings-done"].tap()
    }

    /// Runs after the watch test testStrengthSession: its session is in the iPhone's list (scripts/watch-test.sh).
    /// The end of a rest gives a notification when Heat is not in front.
    func testRestSignal() throws {
        let app = XCUIApplication(), board = XCUIApplication(bundleIdentifier: "com.apple.springboard")
        app.launchArguments = ["-tab", "strength", "-strength-test", "-strength-reset", "-strength-seed", "-notify"]
        app.launch()
        allowHealthIfAsked(app)
        app.buttons["strength-continue"].tap()
        let log = app.buttons["log-back-squat"]
        XCTAssertTrue(log.waitForExistence(timeout: 10))
        log.tap()
        let allow = board.buttons["Allow"]
        if allow.waitForExistence(timeout: 5) { allow.tap(); log.tap() }      // the rest starts again
        XCTAssertTrue(app.staticTexts["rest-clock"].waitForExistence(timeout: 5))
        XCUIDevice.shared.press(.home)
        let banner = board.descendants(matching: .any).matching(NSPredicate(format: "label CONTAINS 'Rest is over'")).firstMatch
        XCTAssertTrue(banner.waitForExistence(timeout: 25), "the notification shows")
        add(attachment(board, "rest-signal"))
    }

    /// The app stops during a guided session: the place is kept.
    func testGuidedSessionIsKept() throws {
        let app = XCUIApplication()
        app.launchArguments = ["-tab", "mobility", "-mobility-test", "-mobility-reset", "-mobility-fast"]
        app.launch()
        allowHealthIfAsked(app)
        app.buttons["routine-builtin-daily"].firstMatch.tap()
        app.buttons["routine-start"].tap()
        let done = app.buttons["guided-done"], limit = Date().addingTimeInterval(60)
        while !done.exists && Date() < limit { usleep(200_000) }
        done.tap()
        sleep(1)
        app.terminate()
        app.launchArguments = ["-tab", "mobility", "-mobility-test"]
        app.launch()
        let go = app.buttons["mobility-continue"]
        XCTAssertTrue(go.waitForExistence(timeout: 20))
        add(attachment(app, "mobility-continue"))
        go.tap()
        app.buttons["guided-end"].tap()
        app.buttons["End and save"].tap()
        XCTAssertTrue(app.buttons["mobility-save"].waitForExistence(timeout: 5), "the finished moves are kept")
        app.buttons["mobility-save"].tap()
        allowHealthIfAsked(app)
        XCTAssertTrue(app.navigationBars["Mobility"].waitForExistence(timeout: 20))
        XCTAssertFalse(go.waitForExistence(timeout: 2), "nothing is left to continue")
        reach(app, any(app, "mobility-row"))
    }

    /// After the watch test testLeaveAStrengthSessionOpen: the iPhone joins that session, adds a set and ends it.
    func testJoinTheWatchSession() throws {
        let app = XCUIApplication()
        app.launchArguments = ["-tab", "strength"]
        app.launch()
        allowHealthIfAsked(app)
        let before = app.buttons.matching(identifier: "session-row").count
        let join = app.buttons["strength-join"]
        XCTAssertTrue(join.waitForExistence(timeout: 60), "the open session of the watch is offered")
        join.tap()
        XCTAssertTrue(app.descendants(matching: .any)["set-row"].firstMatch.waitForExistence(timeout: 10), "the set of the watch is here")
        add(attachment(app, "joined"))
        let log = app.buttons["log-barbell-bench-press"]
        for _ in 0..<3 where !log.isHittable { app.swipeUp() }
        log.tap()
        app.buttons["finish-session"].tap()
        app.buttons["Finish and save"].tap()
        allowHealthIfAsked(app)
        let row = app.buttons["session-row"].firstMatch
        XCTAssertTrue(row.waitForExistence(timeout: 20))
        print("JOINED: \(row.label)")
        XCTAssertTrue(row.label.contains("2 sets"))
        XCTAssertEqual(app.buttons.matching(identifier: "session-row").count, before + 1, "one session, not two")
    }

    /// The end of a hold gives a notification when Heat is not in front.
    func testHoldSignal() throws {
        let app = XCUIApplication(), board = XCUIApplication(bundleIdentifier: "com.apple.springboard")
        app.launchArguments = ["-tab", "mobility", "-mobility-test", "-mobility-reset", "-notify"]
        app.launch()
        allowHealthIfAsked(app)
        app.buttons["routine-builtin-daily"].firstMatch.tap()
        app.buttons["routine-start"].tap()
        let allow = board.buttons["Allow"]
        if allow.waitForExistence(timeout: 5) { allow.tap() }
        for _ in 0..<12 where !app.staticTexts["guided-clock"].exists { app.buttons["guided-skip"].tap(); usleep(400_000) }
        let name = app.staticTexts["guided-move"].label
        XCUIDevice.shared.press(.home)
        let banner = board.descendants(matching: .any).matching(NSPredicate(format: "label CONTAINS 'Change sides' OR label CONTAINS 'Next move' OR label CONTAINS 'Short rest' OR label CONTAINS 'Hold or move' OR label CONTAINS 'Repeat'")).firstMatch
        XCTAssertTrue(banner.waitForExistence(timeout: 90), "the notification shows after \(name)")
        add(attachment(board, "hold-signal"))
    }

    /// A routine from a finished session, a corrected set with effort, and a rest time.
    func testRoutineCorrectionAndRestTime() throws {
        let app = XCUIApplication()
        app.launchArguments = ["-tab", "strength", "-strength-test", "-strength-reset", "-strength-seed"]
        app.launch()
        allowHealthIfAsked(app)
        app.buttons["strength-continue"].tap()
        let set = app.descendants(matching: .any).matching(identifier: "set-row").element(boundBy: 1)
        XCTAssertTrue(set.waitForExistence(timeout: 10))
        app.descendants(matching: .any)["rest-time-back-squat"].firstMatch.tap()
        app.buttons["3:00"].tap()
        set.tap()
        let reps = app.textFields["fix-reps"]
        XCTAssertTrue(reps.waitForExistence(timeout: 20))
        sleep(3); XCTAssertTrue(reps.exists, "the editor stays open")
        reps.tap(); reps.typeText(XCUIKeyboardKey.delete.rawValue + "7")
        app.descendants(matching: .any)["fix-effort"].firstMatch.tap()
        app.buttons["8.5"].tap()
        add(attachment(app, "set-editor"))
        app.buttons["fix-save"].tap()
        XCTAssertTrue(app.descendants(matching: .any).matching(NSPredicate(format: "identifier == 'set-row' AND label CONTAINS '× 7 · effort 8.5'")).firstMatch.waitForExistence(timeout: 5))
        add(attachment(app, "set-corrected"))
        XCTAssertTrue(app.descendants(matching: .any)["rest-time-back-squat"].firstMatch.label.contains("3:00"))
        app.buttons["finish-session"].tap()
        app.buttons["Discard session"].tap()
        let row = app.buttons["session-row"].firstMatch
        for _ in 0..<4 where !(row.exists && row.isHittable) { app.swipeUp() }
        row.tap()
        let save = app.buttons["save-as-routine"]
        for _ in 0..<4 where !(save.exists && save.isHittable) { app.swipeUp() }
        save.tap()
        let name = app.textFields["strength-routine-name"]
        XCTAssertTrue(name.waitForExistence(timeout: 5))
        name.tap(); name.typeText("Leg day")
        add(attachment(app, "strength-routine"))
        app.buttons["strength-routine-save"].tap()
        app.navigationBars.buttons.firstMatch.tap()
        let start = app.buttons["strength-routine"].firstMatch
        for _ in 0..<4 where !(start.exists && start.isHittable) { app.swipeDown() }
        XCTAssertTrue(start.label.contains("Leg day"))
        start.tap()
        XCTAssertTrue(app.buttons["guide-back-squat"].waitForExistence(timeout: 5), "the routine opens a session with its exercises")
    }

    func testSessionFromTheWatchArrives() throws {
        let app = XCUIApplication()
        app.launchArguments = ["-tab", "strength"]
        app.launch()
        allowHealthIfAsked(app)
        let row = app.buttons.matching(NSPredicate(format: "identifier == 'session-row' AND label CONTAINS 'Barbell bench press'")).firstMatch
        XCTAssertTrue(row.waitForExistence(timeout: 60), "the watch session arrives")
        print("FROM WATCH: \(row.label)")
        row.tap()
        sleep(2)
        add(attachment(app, "from-watch"))
    }

    /// After testGuidedMobility on the watch: the session is in the list of the Mobility tab.
    func testMobilityFromTheWatchArrives() throws {
        let app = XCUIApplication()
        app.launchArguments = ["-tab", "mobility"]
        app.launch()
        allowHealthIfAsked(app)
        let row = app.descendants(matching: .any).matching(NSPredicate(format: "identifier == 'mobility-row' AND label CONTAINS 'Hip rotation'")).firstMatch
        let limit = Date().addingTimeInterval(240)            // both simulators must run; the system delivers late when the Mac is busy
        while !row.exists && Date() < limit { app.swipeUp(); sleep(2) }
        XCTAssertTrue(row.exists, "the mobility session of the watch arrives")
        add(attachment(app, "mobility-from-watch"))
    }

    /// A full guided routine (fast clock), knee pain note, save; it is in the list after a restart and in the week.
    func testGuidedMobilityRoutine() throws {
        let app = XCUIApplication()
        app.launchArguments = ["-tab", "mobility", "-mobility-test", "-mobility-reset", "-mobility-fast"]
        app.launch()
        allowHealthIfAsked(app)
        let daily = app.buttons["routine-builtin-daily"].firstMatch
        XCTAssertTrue(daily.waitForExistence(timeout: 20))
        add(attachment(app, "mobility"))
        daily.tap()
        app.buttons["routine-start"].tap()
        XCTAssertTrue(app.staticTexts["guided-move"].waitForExistence(timeout: 10))
        XCTAssertTrue(app.descendants(matching: .any)["figure"].firstMatch.waitForExistence(timeout: 15), "the guided move shows the figure")
        sleep(1); add(attachment(app, "guided"))
        let pain = app.switches["pain-on"], done = app.buttons["guided-done"]
        let limit = Date().addingTimeInterval(240)
        while !pain.exists && Date() < limit { if done.exists && done.isHittable { done.tap() } else { usleep(200_000) } }
        XCTAssertTrue(pain.waitForExistence(timeout: 5), "the routine goes to its end")
        pain.switches.firstMatch.tap()
        XCTAssertTrue(app.sliders["pain-slider"].waitForExistence(timeout: 5))
        app.sliders["pain-slider"].adjust(toNormalizedSliderPosition: 0.3)
        add(attachment(app, "finish"))
        app.buttons["mobility-save"].tap()
        allowHealthIfAsked(app)
        app.navigationBars.buttons.firstMatch.tap()
        let row = app.descendants(matching: .any)["mobility-row"].firstMatch
        XCTAssertTrue(app.buttons["moves"].waitForExistence(timeout: 20))
        for _ in 0..<10 where !row.exists { app.swipeUp() }                  // the sessions are below the routines
        XCTAssertTrue(row.waitForExistence(timeout: 20))
        expectation(for: NSPredicate(format: "NOT (label CONTAINS 'not in Apple Health')"), evaluatedWith: row)
        waitForExpectations(timeout: 60)
        print("MOBILITY ROW: \(row.label)")
        XCTAssertTrue(row.label.contains("knee pain"))
        app.terminate()
        app.launchArguments = ["-tab", "mobility", "-mobility-test"]
        app.launch()
        XCTAssertTrue(app.buttons["moves"].waitForExistence(timeout: 20))
        for _ in 0..<10 where !row.exists { app.swipeUp() }
        XCTAssertTrue(row.exists, "the session is kept")
        for _ in 0..<12 where !(app.buttons["rehab"].exists && app.buttons["rehab"].isHittable) { app.swipeDown() }
        app.buttons["rehab"].tap()
        app.buttons["rehab-add"].tap()
        let name = app.textFields["rehab-name"]
        XCTAssertTrue(name.waitForExistence(timeout: 10))
        name.tap(); name.typeText("Test exercise")
        app.buttons["rehab-save"].tap()
        app.buttons["rehab-done"].firstMatch.tap()
        XCTAssertTrue(app.staticTexts.matching(NSPredicate(format: "label CONTAINS '1 of 3 this week'")).firstMatch.waitForExistence(timeout: 5))
        app.tabBars.buttons["Week"].tap()
        let week = app.descendants(matching: .any)["week-mobility"].firstMatch
        XCTAssertTrue(week.waitForExistence(timeout: 30))
        print("WEEK MOBILITY: \(week.label)")
        XCTAssertTrue(week.label.contains("1 of 3 days"), "the session counts as a mobility day")
    }

    /// Height, one day of measurements, a wrong number, a goal; all is kept after a restart.
    /// The animations use the body from the Body tab, and the user can switch it off.
    func testAnimationUsesMyBody() throws {
        let app = XCUIApplication()
        app.launchArguments = ["-tab", "body", "-body-test", "-body-reset", "-strength-test", "-strength-reset"]
        app.launch()
        allowHealthIfAsked(app)
        func openSquat() {
            app.tabBars.buttons["Strength"].tap()
            let library = app.descendants(matching: .any)["library"].firstMatch
            XCTAssertTrue(library.waitForExistence(timeout: 20)); library.tap()
            let search = app.searchFields.firstMatch
            XCTAssertTrue(search.waitForExistence(timeout: 10)); search.tap(); search.typeText("back squat")
            app.descendants(matching: .any)["library-back-squat"].firstMatch.tap()
            XCTAssertTrue(app.descendants(matching: .any)["figure"].firstMatch.waitForExistence(timeout: 20))
        }
        XCTAssertTrue(app.buttons["body-profile"].waitForExistence(timeout: 20))
        app.buttons["body-profile"].tap()
        let height = app.textFields["height-value"]
        XCTAssertTrue(height.waitForExistence(timeout: 10)); height.tap(); height.typeText("70")
        app.buttons["profile-done"].tap()
        openSquat()
        let mine = app.descendants(matching: .any)["figure-my-body"].firstMatch
        XCTAssertFalse(mine.exists, "without a weight there is only the standard figure")
        app.tabBars.buttons["Body"].tap()
        for _ in 0..<4 where !app.buttons["body-add"].isHittable { app.swipeUp() }
        app.buttons["body-add"].tap()
        for (id, text) in [("enter-weight", "230"), ("enter-bodyFat", "30")] {
            let f = app.textFields[id]; XCTAssertTrue(f.waitForExistence(timeout: 10)); f.tap(); f.typeText(text)
        }
        app.buttons["body-save"].tap()
        app.tabBars.buttons["Strength"].tap()                       // the squat page is still open there
        XCTAssertTrue(mine.waitForExistence(timeout: 20), "the button shows when there is a body")
        sleep(3); app.buttons["figure-play"].tap()
        XCTAssertTrue(app.descendants(matching: .any)["figure"].firstMatch.waitForExistence(timeout: 20)); add(attachment(app, "my-body-on"))
        mine.tap(); sleep(3); add(attachment(app, "my-body-off"))
        XCTAssertTrue(app.descendants(matching: .any)["figure"].firstMatch.exists)
        mine.tap()                                                  // on again: the setting is kept between tests
    }

    func testBodyMeasurementsAndGoal() throws {
        let app = XCUIApplication()
        app.launchArguments = ["-tab", "body", "-body-test", "-body-reset"]
        app.launch()
        allowHealthIfAsked(app)
        func enter(_ id: String, _ text: String) {
            let f = app.textFields[id]
            XCTAssertTrue(f.waitForExistence(timeout: 10))
            for _ in 0..<5 where !f.isHittable { app.swipeUp() }
            f.tap(); f.typeText(text)
        }
        XCTAssertTrue(app.buttons["body-profile"].waitForExistence(timeout: 20))
        app.buttons["body-profile"].tap()
        enter("height-value", "70")
        app.buttons["profile-done"].tap()
        app.buttons["body-add"].tap()
        enter("enter-weight", "1800")
        XCTAssertFalse(app.buttons["body-save"].isEnabled, "1800 lb is a typing error")
        app.textFields["enter-weight"].typeText(XCUIKeyboardKey.delete.rawValue)
        enter("enter-bodyFat", "20")
        app.buttons["body-save"].tap()
        let figure = app.descendants(matching: .any)["body-figure"].firstMatch
        XCTAssertTrue(figure.waitForExistence(timeout: 20), "the 3D body is on the page")
        sleep(2); add(attachment(app, "body-now"))
        let lean = app.descendants(matching: .any).matching(NSPredicate(format: "label CONTAINS '144 lb'")).firstMatch
        for _ in 0..<3 where !lean.exists { app.swipeUp() }
        XCTAssertTrue(lean.waitForExistence(timeout: 10), "180 lb with 20% fat is 144 lb lean")
        let goal = app.buttons["body-goal"]
        for _ in 0..<4 where !goal.isHittable { app.swipeUp() }
        goal.tap()
        enter("enter-bodyFat", "12")
        app.buttons["body-save"].tap()
        XCTAssertTrue(app.descendants(matching: .any)["goal-bodyFat"].firstMatch.waitForExistence(timeout: 10))
        for _ in 0..<6 where !app.segmentedControls["body-figure-mode"].isHittable { app.swipeDown() }
        app.segmentedControls["body-figure-mode"].buttons["Both"].tap()
        sleep(2); add(attachment(app, "body-goal"))
        app.terminate()
        app.launchArguments = ["-tab", "body", "-body-test"]
        app.launch()
        XCTAssertTrue(figure.waitForExistence(timeout: 20))
        for _ in 0..<3 where !lean.exists { app.swipeUp() }
        XCTAssertTrue(lean.waitForExistence(timeout: 20), "the measurements are kept")
        // a second measurement: two dates next to each other
        for _ in 0..<4 where !app.buttons["body-add"].isHittable { app.swipeUp() }
        app.buttons["body-add"].tap()
        enter("enter-weight", "165"); enter("enter-bodyFat", "10")
        app.buttons["body-save"].tap()
        let mode = app.segmentedControls["body-figure-mode"]
        for _ in 0..<6 where !mode.isHittable { app.swipeDown() }
        mode.buttons["Dates"].tap()
        XCTAssertTrue(app.staticTexts.matching(NSPredicate(format: "label BEGINSWITH 'Newest: '")).firstMatch.waitForExistence(timeout: 10))
        sleep(3); add(attachment(app, "body-dates"))
    }

    func distance(_ app: XCUIApplication) -> XCUIElement {
        app.descendants(matching: .any).matching(NSPredicate(format: "label CONTAINS 'Distance'")).firstMatch
    }

    func attachment(_ app: XCUIApplication, _ name: String) -> XCTAttachment {
        let a = XCTAttachment(screenshot: app.screenshot())
        a.name = name
        a.lifetime = .keepAlways
        return a
    }

    /// Scrolls down to an element until it can be tapped.
    func reach(_ app: XCUIApplication, _ e: XCUIElement, up: Bool = false) {
        for _ in 0..<14 where !(e.exists && e.isHittable) { if up { app.swipeDown() } else { app.swipeUp() } }
        for _ in 0..<20 where !(e.exists && e.isHittable) { if up { app.swipeUp() } else { app.swipeDown() } }
        XCTAssertTrue(e.exists && e.isHittable, "can reach \(e)")
    }
    func any(_ app: XCUIApplication, _ id: String) -> XCUIElement { app.descendants(matching: .any)[id].firstMatch }

    /// Use the 5×5 plan (knee form), do day A, and day B is next; the plan is kept after a restart.
    func testPlanDayMovesOn() throws {
        let app = XCUIApplication()
        app.launchArguments = ["-tab", "strength", "-strength-test", "-strength-reset", "-mobility-test", "-mobility-reset", "-plan-test", "-plan-reset"]
        app.launch(); allowHealthIfAsked(app)
        let all = any(app, "plans"); reach(app, all); all.tap()
        XCTAssertTrue(any(app, "plan-ppl-6").waitForExistence(timeout: 10)); add(attachment(app, "plans"))
        let five = any(app, "plan-five-by-five"); reach(app, five); five.tap()
        let use = any(app, "plan-use"); XCTAssertTrue(use.waitForExistence(timeout: 10)); add(attachment(app, "plan-5x5"))
        XCTAssertFalse(app.staticTexts["Barbell back squat"].exists, "the knee form has no deep squat")
        use.tap()
        let day = any(app, "plan-day-0"); reach(app, day); day.tap()
        let start = any(app, "plan-start-strength"); XCTAssertTrue(start.waitForExistence(timeout: 10)); add(attachment(app, "plan-day")); start.tap()
        XCTAssertTrue(any(app, "plan-line-leg-press").waitForExistence(timeout: 10), "the session shows the plan")
        let w = app.textFields["weight-leg-press"]; reach(app, w); w.tap(); w.typeText("100")
        XCTAssertEqual(app.textFields["reps-leg-press"].value as? String, "5", "the repetitions of the plan are ready")
        app.buttons["log-leg-press"].tap()
        add(attachment(app, "plan-session"))
        app.buttons["finish-session"].tap(); any(app, "finish-save").tap(); allowHealthIfAsked(app)
        app.terminate()
        app.launchArguments = ["-tab", "strength", "-strength-test", "-mobility-test", "-plan-test"]
        app.launch()
        let next = any(app, "plan-next"); XCTAssertTrue(next.waitForExistence(timeout: 20))
        XCTAssertTrue(next.label.contains("Next: B"), next.label); add(attachment(app, "plan-next"))
        next.tap()
        XCTAssertTrue(app.staticTexts.matching(NSPredicate(format: "label CONTAINS 'Next: 105 lb' OR label CONTAINS 'First do all'")).firstMatch.waitForExistence(timeout: 10), "the next weight")
        add(attachment(app, "plan-day-b"))
    }

    /// First part of the plan on the watch: a fresh 5×5 plan with the real files (no test files), so the link sends it.
    func testUseAPlanForTheWatch() throws {
        let app = XCUIApplication()
        app.launchArguments = ["-tab", "strength"]
        app.launch(); allowHealthIfAsked(app)
        let all = any(app, "plans"); reach(app, all); all.tap()
        let five = any(app, "plan-five-by-five"); reach(app, five); five.tap()
        let use = any(app, "plan-use"), stop = any(app, "plan-stop")
        _ = use.waitForExistence(timeout: 5)
        if stop.exists { stop.tap() }                      // a plan of an earlier run: start again with day A
        XCTAssertTrue(use.waitForExistence(timeout: 10)); use.tap()
        XCTAssertTrue(stop.waitForExistence(timeout: 10), "the plan is active")
        sleep(8)                                           // time for the message to the watch
    }

    /// Last part: the strength session of the watch finished day A, so day B is next here.
    func testPlanMovedOnFromTheWatch() throws {
        let app = XCUIApplication()
        app.launchArguments = ["-tab", "strength"]
        app.launch(); allowHealthIfAsked(app)
        let next = any(app, "plan-next"); XCTAssertTrue(next.waitForExistence(timeout: 20))
        let limit = Date().addingTimeInterval(60)
        while !next.label.contains("Next: B") && Date() < limit { sleep(2) }
        XCTAssertTrue(next.label.contains("Next: B"), next.label)
        add(attachment(app, "plan-from-watch"))
    }

    /// An own plan with one strength exercise and one mobility move; a day with only mobility opens the guided session.
    func testOwnPlanMixesStrengthAndMobility() throws {
        let app = XCUIApplication()
        app.launchArguments = ["-tab", "strength", "-strength-test", "-strength-reset", "-mobility-test", "-mobility-reset", "-plan-test", "-plan-reset"]
        app.launch(); allowHealthIfAsked(app)
        let all = any(app, "plans"); reach(app, all); all.tap()
        any(app, "plan-new").tap()
        let name = app.textFields["plan-name"]; XCTAssertTrue(name.waitForExistence(timeout: 10)); name.tap(); name.typeText("My week\n")
        any(app, "plan-add-exercise-0").tap()
        let search = app.searchFields.firstMatch; XCTAssertTrue(search.waitForExistence(timeout: 10)); search.tap(); search.typeText("hip thrust")
        any(app, "pick-hip-thrust").tap()
        any(app, "plan-add-move-0").tap()
        XCTAssertTrue(search.waitForExistence(timeout: 10)); search.tap(); search.typeText("hip cars")
        any(app, "pick-hip-cars").tap()
        XCTAssertTrue(any(app, "plan-item-hip-cars").waitForExistence(timeout: 10)); add(attachment(app, "plan-editor"))
        app.buttons["plan-save"].tap()
        let mine = app.buttons.matching(NSPredicate(format: "label CONTAINS 'My week'")).firstMatch
        XCTAssertTrue(mine.waitForExistence(timeout: 10)); mine.tap()
        any(app, "plan-use").tap()
        let day = any(app, "plan-day-0"); reach(app, day); day.tap()
        XCTAssertTrue(any(app, "plan-start-strength").waitForExistence(timeout: 10))
        any(app, "plan-start-mobility").tap()
        XCTAssertTrue(app.staticTexts["guided-move"].waitForExistence(timeout: 10)); add(attachment(app, "plan-guided"))
    }

    func testPlanMakerAndAthletePlans() throws {
        let app = XCUIApplication()
        app.launchArguments = ["-tab", "mobility", "-strength-test", "-strength-reset", "-mobility-test", "-mobility-reset", "-plan-test", "-plan-reset"]
        app.launch(); allowHealthIfAsked(app)
        let all = any(app, "plans"); XCTAssertTrue(all.waitForExistence(timeout: 20)); all.tap()
        any(app, "plan-maker").tap()
        let save = any(app, "maker-save"); reach(app, save); add(attachment(app, "maker")); save.tap()
        any(app, "maker-open").tap()
        XCTAssertTrue(any(app, "plan-use").waitForExistence(timeout: 10))
        app.navigationBars.buttons.firstMatch.tap(); app.navigationBars.buttons.firstMatch.tap()
        let r = any(app, "plan-ronaldo"); reach(app, r); add(attachment(app, "athletes")); r.tap()
        XCTAssertTrue(any(app, "plan-use").waitForExistence(timeout: 10)); add(attachment(app, "ronaldo"))
        app.swipeUp(); add(attachment(app, "ronaldo-days"))
    }

    /// Filter by hip internal rotation and by GOATA, and open a band move with its load.
    func testMoveFiltersAndBandLoad() throws {
        let app = XCUIApplication()
        app.launchArguments = ["-tab", "mobility", "-mobility-test", "-mobility-reset", "-mobility-fast"]
        app.launch(); allowHealthIfAsked(app)
        let moves = any(app, "moves"); reach(app, moves); moves.tap()
        any(app, "filter-type").tap(); app.buttons["Hip internal rotation"].firstMatch.tap()
        let band = any(app, "move-banded-seated-hip-internal-rotation"); reach(app, band); add(attachment(app, "filter-internal")); band.tap()
        XCTAssertTrue(any(app, "figure").waitForExistence(timeout: 15)); sleep(2); add(attachment(app, "band-move"))
        app.navigationBars.buttons.firstMatch.tap()
        reach(app, any(app, "filter-type"), up: true); any(app, "filter-type").tap()
        let goata = app.buttons["GOATA"].firstMatch; if !goata.isHittable { app.swipeUp() }; goata.tap()
        XCTAssertTrue(any(app, "move-goata-child-rocker").waitForExistence(timeout: 10)); add(attachment(app, "goata"))
        app.navigationBars.buttons.firstMatch.tap()
        let r = any(app, "routine-hip-rotation"); reach(app, r, up: true); r.tap(); app.buttons["routine-start"].tap()
        let reps = any(app, "load-reps"), done = app.buttons["guided-done"], end = Date().addingTimeInterval(90)
        while !reps.exists, Date() < end { if done.exists && done.isHittable { done.tap() } else { usleep(200_000) } }
        XCTAssertTrue(reps.exists, "a band move asks for the load"); add(attachment(app, "band-load"))
    }

    /// Opens a filter menu and takes a value; a long menu must scroll first.
    func pick(_ app: XCUIApplication, _ filter: String, _ value: String) {
        any(app, filter).tap()
        let b = app.buttons[value].firstMatch; _ = b.waitForExistence(timeout: 5)
        for _ in 0..<5 where !(b.exists && b.isHittable) { app.swipeUp() }
        XCTAssertTrue(b.exists && b.isHittable, "\(value) is in the menu"); b.tap(); sleep(1)
    }

    /// The shoulder rotation filters and routine, the trap filter, a one-sided trap exercise with its mistake, and the trap plan.
    func testShoulderRotationAndTraps() throws {
        let app = XCUIApplication()
        app.launchArguments = ["-tab", "mobility", "-strength-test", "-strength-reset", "-mobility-test", "-mobility-reset", "-mobility-fast", "-plan-test", "-plan-reset"]
        app.launch(); allowHealthIfAsked(app)
        let moves = any(app, "moves"); reach(app, moves); moves.tap()
        pick(app, "filter-type", "Shoulder internal rotation"); add(attachment(app, "shoulder-internal"))
        let belly = any(app, "move-belly-press"); reach(app, belly); belly.tap()
        XCTAssertTrue(any(app, "figure").waitForExistence(timeout: 15)); sleep(3); add(attachment(app, "belly-press"))
        app.navigationBars.buttons.firstMatch.tap()
        reach(app, any(app, "filter-type"), up: true); pick(app, "filter-type", "Shoulder external rotation"); add(attachment(app, "shoulder-external"))
        let side = any(app, "move-side-lying-shoulder-external-rotation"); reach(app, side); side.tap()
        XCTAssertTrue(any(app, "figure").waitForExistence(timeout: 15)); sleep(3); add(attachment(app, "side-lying"))
        app.navigationBars.buttons.firstMatch.tap(); app.navigationBars.buttons.firstMatch.tap()
        let routine = any(app, "routine-shoulder-rotation"); reach(app, routine, up: true); routine.tap()
        XCTAssertTrue(app.buttons["routine-start"].waitForExistence(timeout: 10)); add(attachment(app, "shoulder-routine"))

        app.tabBars.buttons["Strength"].tap()
        let lib = any(app, "library"); reach(app, lib); lib.tap()
        pick(app, "filter-muscle", "Traps"); add(attachment(app, "traps"))
        let shrug = any(app, "library-one-arm-dumbbell-shrug"); reach(app, shrug); shrug.tap()
        XCTAssertTrue(any(app, "figure").waitForExistence(timeout: 15)); sleep(3); add(attachment(app, "one-arm-shrug"))
        let wrong = any(app, "mistake-0"); reach(app, wrong); wrong.tap()
        XCTAssertTrue(app.staticTexts["Wrong"].waitForExistence(timeout: 10)); sleep(2); add(attachment(app, "shrug-mistake"))
        app.terminate(); app.launchArguments = ["-tab", "strength", "-strength-test", "-mobility-test", "-plan-test"]; app.launch()
        let all = any(app, "plans"); reach(app, all); all.tap()
        let plan = any(app, "plan-even-traps"); reach(app, plan); plan.tap()
        XCTAssertTrue(any(app, "plan-use").waitForExistence(timeout: 10)); add(attachment(app, "trap-plan"))
        app.swipeUp(); add(attachment(app, "trap-plan-days"))
    }

    /// Training plans > Athlete sources > an athlete > a source and a plan; the way back from the plan; and the athletes on an exercise page.
    func testAthleteSources() throws {
        let app = XCUIApplication()
        app.launchArguments = ["-tab", "strength", "-strength-test", "-strength-reset", "-mobility-test", "-plan-test", "-plan-reset"]
        app.launch(); allowHealthIfAsked(app)
        let all = any(app, "plans"); reach(app, all); all.tap()
        any(app, "athlete-sources").tap()
        let search = app.searchFields.firstMatch; XCTAssertTrue(search.waitForExistence(timeout: 10)); add(attachment(app, "athlete-list"))
        search.tap(); search.typeText("ronaldo")
        any(app, "athlete-ronaldo").tap()
        XCTAssertTrue(app.staticTexts["Not confirmed or false"].waitForExistence(timeout: 10)); add(attachment(app, "athlete-ronaldo"))
        let link = any(app, "source-link"); reach(app, link); add(attachment(app, "athlete-source"))
        let plan = app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Ronaldo: home circuit'")).firstMatch
        reach(app, plan, up: true); plan.tap()
        XCTAssertTrue(any(app, "plan-use").waitForExistence(timeout: 10))
        let back = any(app, "plan-athlete"); reach(app, back); add(attachment(app, "plan-sources")); back.tap()
        XCTAssertTrue(app.staticTexts["Not confirmed or false"].waitForExistence(timeout: 10), "the plan opens its athlete")
        app.terminate(); app.launchArguments = ["-tab", "strength", "-strength-test", "-plan-test", "-strength-open", "guide", "back-squat"]; app.launch()
        let used = any(app, "used-by-ronaldo"); reach(app, used); add(attachment(app, "exercise-athletes")); used.tap()
        XCTAssertTrue(app.staticTexts["What is known"].waitForExistence(timeout: 10))
    }

    /// All GPS paths as one file, and the path of one game.
    func testExportGPSPaths() throws {
        let app = XCUIApplication()
        app.launchArguments = ["-seed-game"]
        app.launch(); allowHealthIfAsked(app); allowHealthIfAsked(app)
        let row = seededSoccer(app); XCTAssertTrue(row.waitForExistence(timeout: 30)); row.tap()
        XCTAssertTrue(app.buttons["share-path"].waitForExistence(timeout: 20), "the game page shares its path"); add(attachment(app, "gps-game"))
        app.tabBars.buttons["Week"].tap(); any(app, "settings").tap()
        let ex = any(app, "export"); reach(app, ex); ex.tap()
        let make = any(app, "gps-make"); reach(app, make); make.tap()
        XCTAssertTrue(any(app, "gps-file").waitForExistence(timeout: 60)); add(attachment(app, "gps-export"))
        XCTAssertTrue(any(app, "gps-note").label.contains("points"))
    }

    func testExerciseFilterSyncAndExport() throws {
        let app = XCUIApplication()
        app.launchArguments = ["-tab", "strength", "-strength-test", "-strength-reset", "-strength-seed"]
        app.launch(); allowHealthIfAsked(app)
        let lib = any(app, "library"); reach(app, lib); lib.tap()
        any(app, "filter-muscle").tap(); app.buttons["Hamstrings"].firstMatch.tap(); sleep(1); add(attachment(app, "filter-hamstrings"))
        app.tabBars.buttons["Week"].tap()
        any(app, "settings").tap()
        let code = app.secureTextFields["sync-code"]; reach(app, code); code.tap(); code.typeText("not a code")
        any(app, "sync-connect").tap()
        XCTAssertTrue(any(app, "sync-bad").waitForExistence(timeout: 10)); add(attachment(app, "sync"))
        app.swipeDown()
        let ex = any(app, "export"); reach(app, ex); ex.tap()
        XCTAssertTrue(app.descendants(matching: .any).matching(NSPredicate(format: "identifier BEGINSWITH 'file-'")).firstMatch.waitForExistence(timeout: 10)); add(attachment(app, "export"))
    }
}
