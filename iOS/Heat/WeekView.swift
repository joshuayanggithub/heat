import Charts
import HeatCore
import SwiftUI

/// The first tab: the time of this week in each category, against a target.
struct WeekTab: View {
    @EnvironmentObject var activities: ActivityStore
    @EnvironmentObject var strength: StrengthStore
    @EnvironmentObject var mobility: MobilityStore
    @EnvironmentObject var strava: StravaStore
    @State private var settings = false
    @Environment(\.dynamicTypeSize) private var textSize

    var body: some View {
        NavigationStack {
            List {
                Section {
                    HStack {
                        Button { move(-1) } label: { Image(systemName: "chevron.left").frame(width: 44, height: 44).contentShape(Rectangle()) }.accessibilityLabel("Week before")
                        Spacer()
                        Text(title).font(.headline).accessibilityIdentifier("week-title")
                        Spacer()
                        Button { move(1) } label: { Image(systemName: "chevron.right").frame(width: 44, height: 44).contentShape(Rectangle()) }.disabled(activities.weekOffset == 0)
                            .accessibilityLabel("Next week")
                    }
                    .buttonStyle(.borderless)
                    .listRowInsets(EdgeInsets()).listRowBackground(Color.clear)
                }
                .listSectionSpacing(0)
                PlanSection()
                if let w = activities.week {
                    let t = activities.targets
                    Section {
                        row("Easy aerobic", "figure.walk", w.easyMinutes, t.easyMinutes, "\(Int(w.easyMinutes.rounded())) of \(Int(t.easyMinutes)) min", "week-easy")
                        row("Hard aerobic", "figure.run", w.hardMinutes, t.hardMinutes, "\(Int(w.hardMinutes.rounded())) of \(Int(t.hardMinutes)) min", "week-hard")
                        row("Strength", "dumbbell.fill", Double(w.strengthDays), Double(t.strengthDays),
                            "\(w.strengthDays) of \(plural(t.strengthDays, "day")) · \(Int(w.strengthMinutes.rounded())) min", "week-strength")
                        row("Mobility", "figure.flexibility", Double(w.mobilityDays), Double(t.mobilityDays),
                            "\(w.mobilityDays) of \(plural(t.mobilityDays, "day")) · \(Int(w.mobilityMinutes.rounded())) min", "week-mobility")
                        row("Steps each day", "shoeprints.fill", w.stepsPerDay ?? 0, t.stepsPerDay,
                            w.stepsPerDay.map { "\(Int($0.rounded()).formatted()) of \(Int(t.stepsPerDay).formatted())" } ?? "No steps found", "week-steps")
                    } footer: {
                        VStack(alignment: .leading, spacing: 4) {
                            Text("Easy is 64 to 77% of your maximum heart rate (\(Int(activities.maxHeart.bpm)), \(activities.maxHeart.basis)). Hard is 77% or more.")
                            if w.estimated > 0 {
                                Text("\(plural(w.estimated, "workout")) had no heart rate. Heat counted the full time as easy or hard by the kind of activity.")
                            }
                        }
                    }
                    if activities.history.contains(where: { $0.summary.aerobicCredit > 0 }) {
                        Section("Aerobic minutes, last 8 weeks") {
                            Chart {
                                ForEach(activities.history, id: \.start) { h in
                                    BarMark(x: .value("Week", h.start, unit: .weekOfYear), y: .value("Minutes", h.summary.easyMinutes))
                                        .foregroundStyle(by: .value("Kind", "Easy"))
                                    BarMark(x: .value("Week", h.start, unit: .weekOfYear), y: .value("Minutes", h.summary.hardMinutes))
                                        .foregroundStyle(by: .value("Kind", "Hard"))
                                }
                            }
                            .chartForegroundStyleScale(["Easy": Palette.accent.opacity(0.45), "Hard": Palette.accent])
                            .frame(height: 170).padding(.vertical, 6)
                            .accessibilityIdentifier("week-chart")
                        }
                    }
                } else if activities.error == nil {
                    ProgressView("Reading Apple Health…")
                }
                Section { PlansLink() }
                if let e = activities.error { Text(e).foregroundStyle(.secondary) }
            }
            .planPages()
            .navigationTitle("Week")
            .toolbar { ToolbarItem(placement: .topBarTrailing) {
                Button { settings = true } label: { Image(systemName: "gearshape") }.accessibilityLabel("Settings").accessibilityIdentifier("settings")
            } }
            .sheet(isPresented: $settings, onDismiss: { Task { await load() } }) { SettingsView() }
            .refreshable { await load() }
            .onAppear { Task { await load() } }
        }
    }

    var title: String {
        switch activities.weekOffset {
        case 0: return "This week"
        case -1: return "Last week"
        default: return "Week of " + activities.weekInterval(activities.weekOffset).start.formatted(.dateTime.month().day())
        }
    }

    func move(_ by: Int) { activities.weekOffset = min(0, activities.weekOffset + by); Task { await load() } }

    func load() async {
        let local = strength.log.sessions.filter { $0.workoutID == nil }.compactMap { s in
            s.end.map { WeekWorkout(id: s.id.uuidString, start: s.start, end: $0, kind: .strength) }
        }
            + mobility.log.sessions.filter { $0.workoutID == nil }.map {
                WeekWorkout(id: $0.id.uuidString, start: $0.start, end: $0.end, kind: .mobility)
            }
        await activities.loadWeek(local: local, strava: strava.activities)
    }

    /// One target: the name, the value and a thin bar. Green means that the target is reached.
    func row(_ name: String, _ symbol: String, _ value: Double, _ target: Double, _ text: String, _ id: String) -> some View {
        let part = target > 0 ? min(1, value / target) : 1, done = part >= 1
        let title = Label { Text(name) } icon: { Image(systemName: symbol).foregroundStyle(done ? Palette.green : Palette.accent) }
        let detail = HStack(spacing: 6) {
            Text(text).font(.subheadline.monospacedDigit()).foregroundStyle(.secondary)
            if done { Image(systemName: "checkmark.circle.fill").foregroundStyle(Palette.green).accessibilityLabel("Target reached") }
        }
        return VStack(alignment: .leading, spacing: 8) {
            if textSize.isAccessibilitySize { VStack(alignment: .leading, spacing: 4) { title; detail } }
            else { HStack { title; Spacer(minLength: 8); detail } }
            GeometryReader { g in
                ZStack(alignment: .leading) {
                    Capsule().fill(Color.secondary.opacity(0.15))
                    Capsule().fill(done ? Palette.green : Palette.accent).frame(width: g.size.width * part)
                }
            }
            .frame(height: 6)
        }
        .padding(.vertical, 4)
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier(id)
    }
}

/// Targets, maximum heart rate and Strava.
struct SettingsView: View {
    @EnvironmentObject var activities: ActivityStore
    @EnvironmentObject var strava: StravaStore
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    Stepper("Easy aerobic: \(Int(activities.targets.easyMinutes)) min", value: $activities.targets.easyMinutes, in: 0...600, step: 10)
                    Stepper("Hard aerobic: \(Int(activities.targets.hardMinutes)) min", value: $activities.targets.hardMinutes, in: 0...300, step: 5)
                    Stepper("Strength: \(plural(activities.targets.strengthDays, "day"))", value: $activities.targets.strengthDays, in: 0...7)
                    Stepper("Mobility: \(plural(activities.targets.mobilityDays, "day"))", value: $activities.targets.mobilityDays, in: 0...7)
                    Stepper("Steps each day: \(Int(activities.targets.stepsPerDay).formatted())", value: $activities.targets.stepsPerDay, in: 0...30_000, step: 500)
                } header: { Text("Targets for a week") } footer: {
                    Text("The World Health Organization advises 150 to 300 easy minutes, or 75 to 150 hard minutes, or a mix, and strength on 2 or more days.")
                }
                Section {
                    Toggle("Use my own value", isOn: Binding(get: { activities.ownMaxHeart != nil },
                                                             set: { activities.ownMaxHeart = $0 ? activities.maxHeart.bpm : nil }))
                    if activities.ownMaxHeart != nil {
                        Stepper("\(Int(activities.maxHeart.bpm)) beats per minute",
                                value: Binding(get: { activities.maxHeart.bpm }, set: { activities.ownMaxHeart = $0 }), in: 120...230)
                    } else {
                        LabeledContent("Now", value: "\(Int(activities.maxHeart.bpm)), \(activities.maxHeart.basis)")
                    }
                } header: { Text("Maximum heart rate") } footer: {
                    Text("An estimate from age can be wrong by about 10 beats. If you know your highest measured value, use it.")
                }
                SyncSettings()
                StravaSettings()
                Section { NavigationLink("Credits and licences") { CreditsView() }.accessibilityIdentifier("credits") }
            }
            .scrollDismissesKeyboard(.immediately)          // the keyboard covered the rows below a text field
            .navigationTitle("Settings").navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .topBarTrailing) { Button("Done") { dismiss() }.accessibilityIdentifier("settings-done") } }
        }
        .tint(Palette.accent)
    }
}

/// The licences of the 3D figure ask for these lines.
struct CreditsView: View {
    var body: some View {
        List {
            Section("Muscles and bones of the 3D figure") {
                Text("Z-Anatomy, by the Z-Anatomy project (z-anatomy.com). Licence: Creative Commons Attribution-ShareAlike 4.0 International (CC BY-SA 4.0).")
                Text("Z-Anatomy is based on BodyParts3D, © The Database Center for Life Science, licensed under CC Attribution 4.0 International.")
                Text("Changes for Heat: only the muscles of movement and the bones are used. They are simplified, put in groups, put on a movable skeleton and coloured. The changed model has the same licence, CC BY-SA 4.0.")
                Link("https://creativecommons.org/licenses/by-sa/4.0/", destination: URL(string: "https://creativecommons.org/licenses/by-sa/4.0/")!)
            }
            Section("Body figure") { Text("The skin of the figure in the Body tab and the joint names come from MakeHuman (makehumancommunity.org), CC0. The muscle shapes under the skin are measured from the Z-Anatomy model above, CC BY-SA 4.0.") }
            Section("Maps") {
                Text("Field outlines: © OpenStreetMap contributors, Open Database License. Satellite pictures: Apple Maps.")
                Link("https://www.openstreetmap.org/copyright", destination: URL(string: "https://www.openstreetmap.org/copyright")!)
            }
            Section {
                ForEach(["https://exrx.net/Lists/Directory", "https://www.acefitness.org/resources/everyone/exercise-library/",
                         "https://www.nhs.uk/live-well/exercise/how-to-improve-strength-flexibility/",
                         "https://www.orthoinfo.org/bodypart/kneelower-leg/knee-conditioning-program/",
                         "https://www.orthoinfo.org/bodypart/hip-thigh/hip-conditioning-program/",
                         "https://www.orthoinfo.org/bodypart/foot-ankle/foot-and-ankle-conditioning-program/",
                         "https://www.who.int/publications/i/item/9789240015128"], id: \.self) { Link($0, destination: URL(string: $0)!) }
            } header: { Text("Training text") } footer: {
                Text("The exercise and mobility texts were written by an AI from general coaching knowledge. No coach or physician checked them. You can compare them with these exercise libraries, the pages of the British health service and of the American Academy of Orthopaedic Surgeons, and the activity guidelines of the World Health Organization. They are not medical advice.")
            }
            Section("Band work, hips, ankles and knees") {
                Text("Resistance training over the full range improves the range of motion about as much as stretching.")
                links(["https://pubmed.ncbi.nlm.nih.gov/36622555/"])
                Text("Bands give about the same strength as weights.")
                links(["https://pmc.ncbi.nlm.nih.gov/articles/PMC6383082"])
                Text("Ankle bands in four directions: 3 sets of 10, 3 times a week, in high-school athletes.")
                links(["https://pubmed.ncbi.nlm.nih.gov/32577737/"])
                Text("No study was found that tests band work for the range of hip internal rotation.")
            }
            Section("FIFA 11+") { Text("The warm-up programme FIFA 11+ was made by FIFA's medical centre. The names and doses come from its poster. The animations are made for Heat.") }
            Section("GOATA") { Text(GoataNote.text); links(GoataNote.sources) }
            Section("Athletes") { NavigationLink("Athlete sources") { AthleteSourceList(links: false) }.accessibilityIdentifier("athlete-sources") }
            Section("Training plans") {
                Text("Each plan shows its own sources. General studies on how often, how much and how heavy:")
                links(["https://pubmed.ncbi.nlm.nih.gov/30558493/", "https://pubmed.ncbi.nlm.nih.gov/27433992/", "https://pubmed.ncbi.nlm.nih.gov/28834797/"])
            }
        }
        .navigationTitle("Credits").navigationBarTitleDisplayMode(.inline)
    }
    private func links(_ list: [String]) -> some View {
        ForEach(list, id: \.self) { s in if let u = URL(string: s) { Link(s, destination: u).font(.footnote) } }
    }
}
