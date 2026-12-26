import Charts
import HealthKit
import HealthKitUI
import HeatCore
import MapKit
import SwiftUI

@main
struct HeatApp: App {
    @StateObject private var store = GameStore()
    @StateObject private var strength = StrengthStore()
    @StateObject private var mobility = MobilityStore()
    @StateObject private var bodyLog = BodyStore()
    @StateObject private var activities = ActivityStore()
    @StateObject private var strava = StravaStore()
    @StateObject private var sync = SyncStore()
    @StateObject private var plans = PlanStore()
    var body: some Scene {
        WindowGroup {
            #if DEBUG
            if let sport = DemoPreview.sport {
                DemoScreen(a: DemoPreview.analysis(sport)).tint(Palette.accent)
            } else if let id = FigureCheck.requested {
                FigureCheck(id: id)
            } else {
                root
            }
            #else
            root
            #endif
        }
    }
}

extension HeatApp {
    var root: some View {
        RootTabs().environmentObject(store).environmentObject(strength).environmentObject(mobility).environmentObject(bodyLog)
            .environmentObject(activities).environmentObject(strava).environmentObject(sync).environmentObject(plans).tint(Palette.accent)
    }
}

struct RootTabs: View {
    @EnvironmentObject private var strength: StrengthStore
    @EnvironmentObject private var mobility: MobilityStore
    @EnvironmentObject private var strava: StravaStore
    @EnvironmentObject private var games: GameStore
    @EnvironmentObject private var activities: ActivityStore
    @EnvironmentObject private var bodyLog: BodyStore
    @EnvironmentObject private var sync: SyncStore
    @EnvironmentObject private var plans: PlanStore
    @Environment(\.scenePhase) private var phase
    /// The app opens on Activities. Debug builds accept `-tab week|strength|mobility|body` (simulator pictures and tests).
    @State private var tab: String = {
        let args = ProcessInfo.processInfo.arguments
        guard let i = args.firstIndex(of: "-tab"), i + 1 < args.count else { return "activities" }
        return args[i + 1]
    }()
    var body: some View {
        TabView(selection: $tab) {
            WeekTab().tabItem { Label("Week", systemImage: "chart.bar.fill") }.tag("week")
            GameList().tabItem { Label("Activities", systemImage: "figure.run") }.tag("activities")
            StrengthTab().tabItem { Label("Strength", systemImage: "dumbbell.fill") }.tag("strength")
            MobilityTab().tabItem { Label("Mobility", systemImage: "figure.flexibility") }.tag("mobility")
            BodyTab().tabItem { Label("Body", systemImage: "figure.arms.open") }.tag("body")
        }
        .numbersAreReplaced()
        .task {                                      // sessions that did not reach Apple Health the last time
            PhoneLink.shared.activate(strength, mobility, plans)
            await strength.saveMissing()
            await mobility.saveMissing()
            await strava.refresh()
        }
        .task { await RouteExport.exportIfAsked(store: games) }
        .onAppear {
            sync.snapshot = { [games, activities, strength, mobility, bodyLog] in
                HeatExport(strength: strength.log, mobility: mobility.log, body: bodyLog.log,
                           health: HeatExport.health(games: games.games, others: activities.others, strength: strength.log, mobility: mobility.log))
            }
            sync.changed()
        }
        .onChange(of: strength.log, initial: true) { sync.changed(); plans.check(strength.log, mobility.log) }
        .onChange(of: mobility.log) { sync.changed(); plans.check(strength.log, mobility.log) }
        .onChange(of: bodyLog.log) { sync.changed() }
        .onChange(of: games.games) { sync.changed() }
        .onChange(of: activities.others) { sync.changed() }
        .onChange(of: phase) { if phase == .background { sync.leaving() } else if phase == .active { sync.changed() } }
    }
}

/// One row of the Activities list.
enum ActivityItem: Identifiable {
    case game(Game), other(OtherWorkout), strava(StravaActivity)
    var id: String {
        switch self {
        case .game(let g): return g.id.uuidString
        case .other(let w): return w.id.uuidString
        case .strava(let a): return "strava-\(a.id)"
        }
    }
    var start: Date {
        switch self {
        case .game(let g): return g.start
        case .other(let w): return w.start
        case .strava(let a): return a.start
        }
    }
}
struct StravaRef: Hashable { let id: Int64 }

struct GameList: View {
    @EnvironmentObject var store: GameStore
    @EnvironmentObject var activities: ActivityStore
    @EnvironmentObject var strength: StrengthStore
    @EnvironmentObject var strava: StravaStore
    @State private var startMessage: String?
    @State private var starting: Sport?
    @State private var askHealth = false
    /// The least width of a start tile: four in a row, and fewer with large text.
    @ScaledMetric(relativeTo: .caption) private var tile = 76.0

    /// One sport to start on the watch.
    func startTile(_ sport: Sport) -> some View {
        Button {
            starting = sport
            startMessage = nil
            Task {
                startMessage = await store.startOnWatch(sport)
                starting = nil
            }
        } label: {
            VStack(spacing: 6) {
                if starting == sport { ProgressView().frame(height: 28) }
                else { Image(systemName: sport.symbol).font(.title2).foregroundStyle(Palette.accent).frame(height: 28) }
                Text(sport.title).font(.caption.weight(.medium)).foregroundStyle(Color.primary).lineLimit(1).minimumScaleFactor(0.8)
            }
            .frame(maxWidth: .infinity).padding(.vertical, 12).padding(.horizontal, 4)
            .background(Color(.secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 14))
            .contentShape(Rectangle())
        }
        .buttonStyle(.borderless)
        .disabled(starting != nil)
        .accessibilityLabel("Start \(sport.title) on the watch")
        .accessibilityIdentifier("start-\(sport.rawValue)")
    }

    var body: some View {
        NavigationStack {
            List {
                Section {
                    LazyVGrid(columns: [GridItem(.adaptive(minimum: tile), spacing: 8)], spacing: 8) {
                        ForEach(Sport.allCases) { startTile($0) }
                    }
                    .listRowInsets(EdgeInsets()).listRowBackground(Color.clear)
                } header: {
                    Text("Start on the watch")
                } footer: {
                    VStack(alignment: .leading, spacing: 4) {
                        if let startMessage { Text(startMessage).foregroundStyle(Color.primary).accessibilityIdentifier("start-message") }
                        Text("To pause or end, swipe right on the watch.")
                    }
                }
                Section("Recent") {
                if let live = store.live {
                    TimelineView(.periodic(from: .now, by: 1)) { ctx in
                        HStack(spacing: 12) {
                            Image(systemName: live.sport.symbol).font(.title3).foregroundStyle(Palette.accent)
                                .symbolEffect(.pulse)
                                .frame(width: 30)
                            VStack(alignment: .leading) {
                                Text("\(live.sport.title) on the watch").font(.headline)
                                Text("Started \(clock(ctx.date.timeIntervalSince(live.since))) ago · shows here when you end it")
                                    .font(.subheadline.monospacedDigit()).foregroundStyle(.secondary)
                            }
                        }
                    }
                    .accessibilityElement(children: .combine)
                    .accessibilityIdentifier("live-game")
                }
                if let status = store.status {
                    Text(status).foregroundStyle(.secondary)
                } else if items.isEmpty {
                    Text("No activities yet. Start one above, or start Heat on the watch.").foregroundStyle(.secondary)
                }
                ForEach(items) { item in
                    switch item {
                    case .other(let w): otherRow(w)
                    case .strava(let a): stravaRow(a)
                    case .game(let game): NavigationLink(value: game) {
                        HStack(spacing: 12) {
                            Image(systemName: game.symbol).font(.title3).frame(width: 30)
                                .foregroundStyle(Palette.accent)
                            VStack(alignment: .leading) {
                                HStack(spacing: 6) {
                                    Text(game.title).font(.headline)
                                    if game.basis == .guessed || game.basis == .unknown {
                                        Text(game.sport == nil ? "choose sport" : "guessed")
                                            .font(.caption.weight(.medium)).foregroundStyle(Palette.accent)
                                            .padding(.horizontal, 6).padding(.vertical, 1)
                                            .background(Palette.accent.opacity(0.12), in: Capsule())
                                    }
                                }
                                Text(shortDate(game.start))
                                    .font(.subheadline).foregroundStyle(.secondary)
                                if let summary = GameSummaries.get(game.id) {
                                    Text(summary).font(.subheadline.monospacedDigit()).foregroundStyle(.secondary)
                                        .lineLimit(1)
                                }
                            }
                            Spacer()
                            Text(Self.minutes(game)).font(.subheadline.monospacedDigit()).foregroundStyle(.secondary)
                        }
                    }
                    .accessibilityIdentifier(game.basis == .chosen ? "game-\(game.sport?.rawValue ?? "auto")"
                                             : "auto-\(game.sport?.rawValue ?? "none")")
                    }
                }
                }
            }
            .navigationTitle("Activities")
            .navigationDestination(for: Game.self) { GameDetail(game: $0) }
            .navigationDestination(for: OtherWorkout.self) { WorkoutPage(item: $0) }
            .navigationDestination(for: UUID.self) { SessionDetail(sessionID: $0) }
            .navigationDestination(for: ExerciseRef.self) { ExerciseProgress(exerciseID: $0.id) }
            .navigationDestination(for: GuideRef.self) { ref in
                if let e = ExerciseCatalog.exercise(ref.id) { ExerciseGuideView(exercise: e) }
            }
            .navigationDestination(for: StravaRef.self) { ref in
                if let a = strava.activities.first(where: { $0.id == ref.id }) { StravaPage(a: a) }
            }
            .refreshable { await load() }
            .healthDataAccessRequest(store: store.health, shareTypes: store.shareTypes, readTypes: store.readTypes.union(ActivityStore.readTypes),
                                     trigger: askHealth) { _ in
                Task { await load() }
            }
            .onAppear { askHealth.toggle() }
        }
    }

    func load() async {
        await store.load()
        await activities.loadOthers()
        await strava.refresh()
    }

    /// Games, the other workouts, and the Strava activities that Apple Health does not have; the newest first.
    var items: [ActivityItem] {
        let health = store.games.map { (start: $0.start, end: $0.end) } + activities.others.map { (start: $0.start, end: $0.end) }
        let all = store.games.map(ActivityItem.game) + activities.others.map(ActivityItem.other)
            + StravaAPI.notInHealth(strava.activities, health: health).map(ActivityItem.strava)
        return all.sorted { $0.start > $1.start }
    }

    /// A strength session of Heat opens its set log; the others open the simple page.
    @ViewBuilder func otherRow(_ w: OtherWorkout) -> some View {
        let session = w.strengthSession.flatMap { id in strength.log.sessions.first { $0.id == id } }
        Group {
            if let session { NavigationLink(value: session.id) { row(w.symbol, w.name, w.start, StrengthTab.summary(session), Self.minutes(w.start, w.end)) } }
            else { NavigationLink(value: w) { row(w.symbol, w.name, w.start, w.meters.map { String(format: "%.2f km", $0 / 1000) }, Self.minutes(w.start, w.end)) } }
        }
        .accessibilityIdentifier("other-\(w.name)")
    }

    func stravaRow(_ a: StravaActivity) -> some View {
        NavigationLink(value: StravaRef(id: a.id)) {
            row(a.kind == .run ? "figure.run" : a.kind == .ride ? "figure.outdoor.cycle" : "figure.walk", a.name, a.start,
                String(format: "%.2f km · Strava", a.distanceMeters / 1000), Self.minutes(a.start, a.end))
        }
        .accessibilityIdentifier("strava-row")
    }

    func row(_ symbol: String, _ title: String, _ start: Date, _ line: String?, _ time: String) -> some View {
        HStack(spacing: 12) {
            Image(systemName: symbol).font(.title3).frame(width: 30).foregroundStyle(Palette.accent)
            VStack(alignment: .leading) {
                Text(title).font(.headline)
                Text(shortDate(start)).font(.subheadline).foregroundStyle(.secondary)
                if let line { Text(line).font(.subheadline.monospacedDigit()).foregroundStyle(.secondary).lineLimit(1) }
            }
            Spacer()
            Text(time).font(.subheadline.monospacedDigit()).foregroundStyle(.secondary)
        }
    }

    static func minutes(_ g: Game) -> String { minutes(g.start, g.end) }
    static func minutes(_ start: Date, _ end: Date) -> String {
        let s = end.timeIntervalSince(start)
        return s < 60 ? "\(Int(s)) s" : "\(Int(s / 60)) min"
    }
}

struct GameDetail: View {
    let game: Game
    @EnvironmentObject var store: GameStore
    @State private var analysis: GameAnalysis?
    @State private var fixes: [Fix] = []
    @State private var heart: [HeartSample] = []
    @State private var message = "Loading…"
    @State private var fieldNote: String?
    @State private var findingField = false
    @State private var lookedUp = false
    @State private var pitches: [Pitch] = []

    /// The game as the store has it now (the sport can be guessed or changed after this page opened).
    var current: Game { store.games.first { $0.id == game.id } ?? game }

    var body: some View {
        ScrollView {
            VStack(spacing: 14) {
                if message != "Loading…" || analysis != nil {
                    SportRow(game: current) { changeSport(to: $0) }.padding([.horizontal, .top])
                }
                if let a = analysis {
                    GameBody(a: a, format: current.format, findField: findField, findingField: findingField, fieldNote: fieldNote)
                        .id(a.sport)
                } else if message == "Loading…" {
                    ProgressView("Reading the route from Apple Health…").padding(.top, 80)
                } else {
                    IndoorGame(sport: current.sport, duration: game.end.timeIntervalSince(game.start), heart: heart,
                               note: message)
                        .padding(.horizontal)
                }
            }
        }
        .background(Color(.systemGroupedBackground))
        .navigationTitle("\(current.title) · \(game.start.formatted(date: .abbreviated, time: .omitted))")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            if let a = analysis {
                ToolbarItem(placement: .topBarTrailing) { ShareHeatButton(a: a, title: current.title) }
            }
        }
        .modifier(SharePath(workout: game.workout, title: current.title))
        .task { await load() }
    }

    func changeSport(to sport: Sport) {
        let good = fixes.filter { $0.accuracy >= 0 && $0.accuracy <= Track.maxAccuracy }
        store.setSport(sport, for: current, place: SportMemory.center(good))
        if !fixes.isEmpty { analyze(pitches: pitches) }
    }

    var findField: (() -> Void)? {
        guard !fixes.isEmpty, !lookedUp else { return nil }
        if case .mapped = analysis?.fieldMatch.source { return nil }
        return { Task { await lookUpField() } }
    }

    func load() async {
        do {
            fixes = try await store.fixes(for: game)
            heart = (try? await store.heart(for: game)) ?? []
            if current.auto && SportMemory.entry(game.id) == nil {
                let e = SportMemory.resolve(game.id, fixes: fixes)
                if let i = store.games.firstIndex(where: { $0.id == game.id }) {
                    store.games[i].sport = e.sport; store.games[i].basis = e.basis; store.games[i].reason = e.reason
                }
            }
            if fixes.isEmpty {
                message = game.sourceIsHeat
                    ? "No GPS was recorded (indoors, or location was off), so there is no heatmap."
                    : "This workout has no GPS route. Apple's Workout app does not save one for most sports; record games with Heat on the watch."
                return
            }
            analyze(pitches: [])
            // a lookup done before for this place (stored under the play-area centre, as in lookUpField)
            let cached = playCenter.flatMap { FieldFinder.cached($0.lat, $0.lon) }
            if let cached, !cached.isEmpty { analyze(pitches: cached) }
            if let cached {
                lookedUp = true
                if case .gps? = analysis?.fieldMatch.source {
                    fieldNote = cached.isEmpty ? "No mapped fields here. Heat keeps the field from your GPS."
                        : "\(cached.count) mapped areas nearby, but none fits where you played."
                }
            }
            if analysis == nil {
                message = current.sport == nil ? "Too few good GPS points (\(fixes.count)) to guess the sport or draw a heatmap. Indoors, GPS does not work."
                    : "Too few good GPS points (\(fixes.count)) to draw a heatmap. Indoors, GPS does not work."
            }
        } catch {
            message = "Could not read the route: \(error.localizedDescription)"
        }
    }

    /// Where the field lookup asks about: the centre of the GPS play area.
    var playCenter: (lat: Double, lon: Double)? {
        analysis.map { $0.frame.unproject($0.fieldMatch.playRect.center) }
    }

    func analyze(pitches: [Pitch]) {
        self.pitches = pitches
        guard let sport = current.sport else { analysis = nil; return }
        analysis = GameAnalysis.analyze(fixes: fixes, sport: sport, heart: heart, pitches: pitches)
        if let a = analysis { GameSummaries.set(game.id, GameSummaries.line(a)) }
    }

    /// Only ever from a tap on the button: each game's place is sent only when the user asks for that game.
    func lookUpField() async {
        guard let c = playCenter else { return }
        findingField = true
        defer { findingField = false }
        do {
            let pitches = try await FieldFinder.find(lat: c.lat, lon: c.lon)
            analyze(pitches: pitches)
            lookedUp = true
            if case .gps? = analysis?.fieldMatch.source {
                fieldNote = pitches.isEmpty ? "No mapped fields here. Heat keeps the field from your GPS."
                    : "\(pitches.count) mapped areas nearby, but none fits where you played."
            } else { fieldNote = nil }
        } catch {
            fieldNote = error.localizedDescription
        }
    }
}

/// The game page content, shared by real games and the demo.
struct GameBody: View {
    let a: GameAnalysis
    var format: GameFormat? = nil
    var findField: (() -> Void)?
    var findingField = false
    var fieldNote: String?
    @State private var mode: MapMode
    @State private var replay: Double = DebugArgs.replayAt ?? 0
    @State private var playing = DebugArgs.play
    @State private var showServers = false

    init(a: GameAnalysis, format: GameFormat? = nil, findField: (() -> Void)? = nil, findingField: Bool = false,
         fieldNote: String? = nil) {
        self.a = a; self.format = format; self.findField = findField; self.findingField = findingField
        self.fieldNote = fieldNote
        // Heat first for every sport: tried Path for runs (19 Dec), but 5 overlaid GPS laps read worse than the heat
        _mode = State(initialValue: DebugArgs.mapMode ?? .heat)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text(Headline.of(a, format: format))
                .font(.title3.weight(.semibold).monospacedDigit())
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityAddTraits(.isHeader)
                .accessibilityIdentifier("headline")
            VStack(spacing: 10) {
                Picker("View", selection: $mode) {
                    ForEach(MapMode.allCases) { Text($0.rawValue).tag($0) }
                }
                .pickerStyle(.segmented)
                .accessibilityIdentifier("map-mode")
                SatelliteHeatMap(analysis: a, mode: mode, replayTime: replay)
                    .frame(height: 420)
                    .accessibilityElement(children: .ignore)
                    .accessibilityLabel(mapDescription)
                    .accessibilityIdentifier("satellite-heatmap")
                    .clipShape(RoundedRectangle(cornerRadius: 14))
                    .overlay(alignment: .topLeading) { legend.padding(10) }
                if mode == .replay { replayBar }
                FieldLine(match: a.fieldMatch, sport: a.sport)
                if let findField {
                    Button(action: findField) {
                        HStack {
                            if findingField { ProgressView() } else { Image(systemName: "scope") }
                            Text("Find the real field on the map")
                        }
                    }
                    .buttonStyle(.bordered)
                    .disabled(findingField)
                    .accessibilityIdentifier("find-field")
                    HStack(alignment: .firstTextBaseline, spacing: 4) {
                        Text("Sends one point of this game's place to OpenStreetMap, only when you tap.")
                        Button { showServers.toggle() } label: { Image(systemName: "info.circle") }
                            .buttonStyle(.plain).foregroundStyle(Palette.accent)
                            .accessibilityLabel("Which servers")
                    }
                    .font(.caption).foregroundStyle(.secondary)
                    if showServers {
                        Text("Servers, in order: overpass-api.de, overpass.kumi.systems, overpass.private.coffee, then api.openstreetmap.org. The answer is kept on the phone, so the same place is not sent again.")
                            .font(.caption).foregroundStyle(.secondary)
                    }
                }
                if let fieldNote { Text(fieldNote).font(.caption).foregroundStyle(.secondary) }
            }
            StatsGrid(a: a, game: nil).id("stats")
            // the cards that answer this sport's question first, then the rest under "More detail"
            ForEach(Array(cardOrder.prefix(keyCount).enumerated()), id: \.offset) { _, k in card(k) }
            if cardOrder.count > keyCount {
                Text("More detail").font(.title3.weight(.semibold)).padding(.top, 6)
                    .accessibilityAddTraits(.isHeader)
                ForEach(Array(cardOrder.dropFirst(keyCount).enumerated()), id: \.offset) { _, k in card(k) }
            }
            Text(note).font(.footnote).foregroundStyle(.secondary)
        }
        .padding()
    }

    enum CardKind { case laps, runs, intensity, splits, periods, zones, position, speedZones, direction, heart }

    /// Per sport: which cards, in which order. Cards with no data drop out.
    var cardOrder: [CardKind] {
        let order: [CardKind]
        switch a.sport {
        case .run: order = [.laps, .splits, .intensity, .speedZones, .heart]
        case .soccer: order = [.runs, .position, .periods, .zones, .intensity, .speedZones, .direction, .heart]
        case .basketball: order = [.runs, .periods, .zones, .position, .intensity, .speedZones, .direction, .heart]
        case .pickleball: order = [.zones, .periods, .intensity, .speedZones, .direction, .heart]
        }
        let mapped: Bool = { if case .mapped = a.fieldMatch.source { return true }; return false }()
        return order.filter { k in
            switch k {
            case .laps: return !a.laps.isEmpty
            case .runs: return a.sport.runSpeed != nil
            case .splits: return a.sport == .run && !a.splits.isEmpty
            case .periods: return a.sport != .run && a.periods().count >= 3
            case .zones: return a.sport != .run && mapped
            case .position: return a.sport != .run && mapped && a.fieldPositions().count >= 6
            case .heart: return !a.heart.isEmpty
            case .intensity, .speedZones, .direction: return true
            }
        }
    }
    var keyCount: Int { 3 }

    @ViewBuilder func card(_ k: CardKind) -> some View {
        switch k {
        case .laps:
            Card(title: "Laps", subtitle: "Same loop \(a.laps.count) times · best \(clock(a.laps.map(\.time).min() ?? 0))") {
                LapsCard(laps: a.laps)
            }
        case .runs:
            Card(title: "Runs", subtitle: a.sport == .basketball ? "A court length covers most of the court in one run"
                    : "A long run is \(Int(a.sport.longRunDistance)) m or more at running speed") {
                RunsSummary(a: a)
            }
        case .intensity:
            Card(title: "Intensity", subtitle: a.sport == .run ? "Mean speed, 20-second steps" : "Mean speed, 20-second steps · ticks mark long runs") { IntensityTimeline(a: a) }.id("intensity")
        case .splits:
            Card(title: "Splits", subtitle: "Time for each kilometre") { SplitsCard(splits: a.splits) }
        case .periods:
            Card(title: "Effort by period", subtitle: "Metres covered each 5 minutes · darker = more running") {
                PeriodsChart(periods: a.periods())
            }
            .id("periods")
        case .zones:
            Card(title: "Field zones", subtitle: "Time in each part of the field") { ZoneGridView(grid: a.zoneGrid) }
                .id("zones")
        case .position:
            let step: Double = a.duration > 20 * 60 ? 2 : 1
            Card(title: "Up and down the field",
                 subtitle: "Where along the field you played, every \(step == 1 ? "minute" : "2 minutes")") {
                FieldPositionChart(positions: a.fieldPositions(minutes: step), shift: a.halfShift)
            }
            .id("position")
        case .speedZones:
            Card(title: "Speed zones", subtitle: "Time at each speed, in km/h") { ZonesBar(zones: a.zones, limits: a.sport.zoneLimits) }
        case .direction:
            Card(title: "Direction", subtitle: "Where your running goes") {
                DirectionRose(bins: a.directions, relativeToField: { if case .mapped = a.fieldMatch.source { return true }
                    return a.sport == .basketball || a.sport == .pickleball }())
            }
        case .heart:
            Card(title: "Heart rate") { HeartChart(a: a) }
        }
    }

    /// What the map shows, in words, for VoiceOver.
    var mapDescription: String {
        var parts = ["Satellite map, \(mode.rawValue) view"]
        if case .mapped = a.fieldMatch.source {
            let g = a.zoneGrid
            let cells = (0..<3).flatMap { r in (0..<3).map { c in (r, c, g[r][c]) } }
            if let top = cells.max(by: { $0.2 < $1.2 }), top.2 > 0 {
                let along = ["near one end", "in the middle", "near the other end"][top.1]
                let across = ["along one side", "in the centre", "along the other side"][top.0]
                parts.append("most time \(along), \(across) of the field (\(Int(top.2 * 100))%)")
            }
        }
        if mode == .runs { parts.append("\(a.runs.count) runs drawn") }
        if mode == .replay { parts.append("player at \(clock(replay)) of \(clock(a.duration))") }
        return parts.joined(separator: ", ")
    }

    @ViewBuilder var legend: some View {
        switch mode {
        case .heat:
            HStack(spacing: 6) {
                Text("less").font(.caption2)
                LinearGradient(colors: (0...4).map { let c = Palette.heat(Double($0) / 4); return Color(red: c.0, green: c.1, blue: c.2) },
                               startPoint: .leading, endPoint: .trailing).frame(width: 70, height: 6).clipShape(Capsule())
                Text("more time").font(.caption2)
            }
            .padding(.horizontal, 8).padding(.vertical, 5).background(.ultraThinMaterial, in: Capsule())
        case .runs:
            Text("\(a.runs.count) runs · thicker = long").font(.caption2)
                .padding(.horizontal, 8).padding(.vertical, 5).background(.ultraThinMaterial, in: Capsule())
        default: EmptyView()
        }
    }

    var replayBar: some View {
        HStack(spacing: 12) {
            Button { playing.toggle() } label: {
                Image(systemName: playing ? "pause.fill" : "play.fill").font(.title3)
                    .frame(width: 44, height: 44).contentShape(Rectangle())
            }
            .accessibilityLabel(playing ? "Pause replay" : "Play replay")
            .accessibilityIdentifier("replay-play")
            Slider(value: $replay, in: 0...max(1, a.duration))
                .accessibilityLabel("Game time")
                .accessibilityValue(clock(replay))
            Text(clock(replay)).font(.footnote.monospacedDigit()).frame(width: 52, alignment: .trailing)
        }
        .task(id: playing) {
            // 1 s of game per 1/30 s: a 60-minute game plays in about 2 minutes
            while playing {
                try? await Task.sleep(for: .milliseconds(33))
                replay = replay + 1 >= a.duration ? 0 : replay + 1
            }
        }
    }

    var note: String {
        "Drawn from your GPS points on Apple satellite imagery. Watch GPS is often off by 3–8 m and the photo by a few "
            + "metres, so on small courts read zones, not exact spots. \(a.samples.count) GPS points used, "
            + "\(a.droppedFixes) dropped as poor or impossible"
            + (a.offFieldSeconds > 60 ? ". \(Int(a.offFieldSeconds / 60)) min before, after or away from the field are not "
               + "counted as game time and are left out of the heat." : ".")
    }
}

/// The key numbers in one card: three across, two rows, chosen for the sport.
struct StatsGrid: View {
    let a: GameAnalysis
    let game: Game?
    @Environment(\.dynamicTypeSize) private var typeSize

    var items: [(String, String)] {
        let time = clock(a.duration)
        let heart = [("Avg heart", a.meanHeart.map { "\(Int($0))" } ?? "–"), ("Max heart", a.maxHeart.map { "\(Int($0))" } ?? "–")]
        if a.sport == .run {
            let pace = a.distance > 50 ? a.duration / (a.distance / 1000) : 0
            return [("Distance", String(format: "%.2f km", a.distance / 1000)), ("Time", time),
                    ("Pace", pace > 0 ? clock(pace) + " /km" : "–")] + heart
                + [("Best lap", a.laps.map(\.time).min().map(clock) ?? "–")]
        }
        return [("Distance", String(format: "%.2f km", a.distance / 1000)), ("Time", time),
                ("Top speed", kmh(a.topSpeed))] + heart
            + [("Work rate, m/min", String(format: "%.0f", a.distance / max(1, a.duration / 60)))]
    }

    var body: some View {
        // three across; two at the accessibility text sizes, so labels do not cut off
        let cols = typeSize.isAccessibilitySize ? 2 : 3
        Grid(alignment: .leading, horizontalSpacing: 12, verticalSpacing: 14) {
            ForEach(0..<(items.count / cols), id: \.self) { row in
                GridRow(alignment: .top) {
                    ForEach(0..<cols, id: \.self) { col in
                        let item = items[row * cols + col]
                        VStack(alignment: .leading, spacing: 2) {
                            (Text(item.1).font(.title3.weight(.semibold).monospacedDigit())
                                + Text(item.0.contains("heart") && item.1 != "–" ? " bpm" : "")
                                    .font(.footnote.weight(.medium)).foregroundStyle(.secondary))
                                .lineLimit(1).minimumScaleFactor(0.7)
                            Text(item.0)
                                .font(.caption).foregroundStyle(.secondary).lineLimit(2)
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .accessibilityElement(children: .combine)
                    }
                }
            }
        }
        .padding(14)
        .background(Color(.secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 14))
    }
}

struct HeartChart: View {
    let a: GameAnalysis
    @ScaledMetric(relativeTo: .caption) private var chartHeight = 150.0
    var body: some View {
        let t0 = a.samples.first?.t ?? 0
        Chart {
            ForEach(Array(a.heart.enumerated()), id: \.offset) { _, h in
                LineMark(x: .value("min", (h.t - t0) / 60), y: .value("bpm", h.bpm))
                    .foregroundStyle(Color(.systemRed))
                    .interpolationMethod(.monotone)
            }
            if let m = a.meanHeart {
                RuleMark(y: .value("avg", m)).foregroundStyle(.secondary.opacity(0.6))
                    .lineStyle(StrokeStyle(lineWidth: 1, dash: [4, 3]))
                    .annotation(position: .top, alignment: .leading) {
                        Text("avg \(Int(m))").font(.caption2).foregroundStyle(.secondary)
                    }
            }
        }
        .chartYScale(domain: .automatic(includesZero: false))
        .chartYAxis { AxisMarks(values: .automatic(desiredCount: 3)) }
        .chartXAxisLabel("minutes")
        .chartYAxisLabel("bpm")
        .frame(height: chartHeight)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Heart rate through the game")
        .accessibilityValue({
            guard let top = a.heart.max(by: { $0.bpm < $1.bpm }) else { return "No heart rate" }
            let avg = a.meanHeart.map { "average \(Int($0)), " } ?? ""
            return avg + "highest \(Int(top.bpm)) at \(Int((top.t - t0) / 60)) minutes"
        }())
    }
}

#if !DEBUG
/// Release builds take no launch flags.
enum DebugArgs {
    static var mapMode: MapMode? { nil }
    static var replayAt: Double? { nil }
    static var play: Bool { false }
}
#endif
