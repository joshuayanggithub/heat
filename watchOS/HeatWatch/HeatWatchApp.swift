import HealthKit
import HeatCore
import SwiftUI
import WatchKit

/// Receives "start this workout" from the iPhone app (HKHealthStore.startWatchApp): watchOS launches this app and
/// hands over the configuration; the recorder starts that sport at once.
final class AppDelegate: NSObject, WKApplicationDelegate {
    /// watchOS restarted the app while a game was running: carry on with the same workout.
    func handleActiveWorkoutRecovery() {
        Task { @MainActor in await GameRecorder.shared.recover() }
    }

    func handle(_ workoutConfiguration: HKWorkoutConfiguration) {
        Task { @MainActor in
            let sport = GameStoreSport.sport(of: workoutConfiguration.activityType)   // "Other": plain Start
            // One workout at a time: a game that the user starts on the iPhone ends an open mobility session.
            await MobilityRecorder.shared.finish()
            await GameRecorder.shared.start(sport)
        }
    }
}

enum GameStoreSport {
    static func sport(of type: HKWorkoutActivityType) -> Sport? {
        switch type {
        case .pickleball: return .pickleball
        case .basketball: return .basketball
        case .soccer: return .soccer
        case .running: return .run
        default: return nil
        }
    }
}

@main
struct HeatWatchApp: App {
    init() {
        #if DEBUG
        let args = ProcessInfo.processInfo.arguments
        if args.contains("-demo-live") {
            let r = GameRecorder.shared
            r.sport = .soccer; r.startDate = Date().addingTimeInterval(-1834); r.heartRate = 152
            r.fixes = 1790; r.lastAccuracy = 4; r.distance = 3120; r.locationStatus = .authorizedWhenInUse
            r.phase = args.contains("-paused") ? .paused : .running
            if r.phase == .paused { r.pausedAt = Date() }
        }
        #endif
    }

    @WKApplicationDelegateAdaptor(AppDelegate.self) private var delegate
    @StateObject private var recorder = GameRecorder.shared
    @StateObject private var strength = StrengthRecorder.shared
    @StateObject private var mobility = MobilityRecorder.shared

    var body: some Scene {
        WindowGroup {
            Group {
              if strength.isOpen { StrengthWatchView(recorder: strength) }
              else if mobility.isOpen { GuidedWatchView(recorder: mobility) }
              else { games }
            }
            // a game that was running when the app was stopped (crash, or watchOS ended it): take it back
            .task {
                WatchLink.shared.activate()
                await recorder.recover(quiet: true)
                if recorder.phase == .idle { await strength.goOn() }
                if recorder.phase == .idle, !strength.isOpen { await mobility.goOn() }
            }
        }
    }

    var games: some View {
            NavigationStack {
                switch recorder.phase {
                case .idle, .starting:
                    SportPicker(recorder: recorder)
                case .running, .paused, .saving:
                    LiveView(recorder: recorder)
                case .saved(let text):
                    DoneView(title: "Saved", text: text.replacingOccurrences(of: ", ", with: "\n") + "\n\nOpen Heat on the iPhone to see the game.", recorder: recorder)
                case .failed(let text):
                    DoneView(title: "Problem", text: text, recorder: recorder)
                }
            }
            .sheet(isPresented: Binding(get: { strength.done != nil }, set: { if !$0 { strength.done = nil } })) {
                ScrollView {
                    VStack(alignment: .leading, spacing: 8) {
                        Label("Finished", systemImage: "checkmark.circle.fill").font(.headline).foregroundStyle(.green)
                        Text(strength.done ?? "").accessibilityIdentifier("strength-done")
                        Text(strength.note ?? "The sets show in Heat on the iPhone.").font(.footnote).foregroundStyle(.secondary)
                        if let r = mobility.after {
                            Button { strength.done = nil; Task { await mobility.start(r) } } label: { Label("Mobility part", systemImage: "figure.flexibility") }
                                .accessibilityIdentifier("after-mobility")
                        }
                        Button("OK") { strength.done = nil; mobility.after = nil }
                    }
                }
            }
            .sheet(isPresented: Binding(get: { mobility.done != nil }, set: { if !$0 { mobility.done = nil } })) { MobilityDoneView(recorder: mobility) }
    }
}

struct SportPicker: View {
    @ObservedObject var recorder: GameRecorder
    @ObservedObject private var strength = StrengthRecorder.shared
    @ObservedObject private var mobility = MobilityRecorder.shared
    @State private var optionsFor: Sport?

    var body: some View {
        List {
          Button {
              Task { await recorder.start(nil) }
          } label: {
              HStack(spacing: 8) {
                  if recorder.phase == .starting && recorder.sport == nil { ProgressView().frame(width: 20) }
                  else { Image(systemName: "play.fill") }
                  Text("Start").font(.title3.weight(.semibold))
              }
              .frame(maxWidth: .infinity, minHeight: 52)
              .foregroundStyle(.black)
          }
          .listRowBackground(Capsule().fill(Color(red: 1.0, green: 0.42, blue: 0.16)))
          .disabled(recorder.phase == .starting)
          .accessibilityLabel("Start, sport guessed later")
          .accessibilityIdentifier("start-any")
          Button {
              Task { await StrengthRecorder.shared.start() }
          } label: {
              VStack(alignment: .leading, spacing: 1) {
                  Label("Strength", systemImage: "dumbbell.fill").font(.headline)
                  if let o = strength.log.other, !o.isStale(now: Date()) {
                      Text("Join the session on the iPhone").font(.caption2).foregroundStyle(.secondary)
                  }
              }
              .frame(minHeight: 40)
          }
          .disabled(recorder.phase == .starting)
          .accessibilityIdentifier("start-strength")
          NavigationLink { RoutineListView() } label: {
              Label("Mobility", systemImage: "figure.flexibility").font(.headline).frame(minHeight: 40)
          }
          .disabled(recorder.phase == .starting)
          .accessibilityIdentifier("start-mobility")
          if let p = mobility.log.training.plan {
              NavigationLink { PlanWatchView() } label: {
                  VStack(alignment: .leading, spacing: 1) {
                      Label("Plan", systemImage: "list.bullet.clipboard").font(.headline)
                      Text(p.day.name).font(.caption2).foregroundStyle(.secondary).lineLimit(1)
                  }
                  .frame(minHeight: 40)
              }
              .disabled(recorder.phase == .starting)
              .accessibilityIdentifier("start-plan")
          }
          Section {
          ForEach(Sport.allCases) { sport in
            HStack(spacing: 0) {
                Button {
                    Task { await recorder.start(sport) }
                } label: {
                    HStack(spacing: 10) {
                        Image(systemName: sport.symbol).font(.title3).foregroundStyle(Color(red: 1.0, green: 0.42, blue: 0.16))
                            .frame(width: 28)
                        VStack(alignment: .leading, spacing: 1) {
                            Text(sport.title).font(.headline).lineLimit(1).minimumScaleFactor(0.7)
                            if let f = GameRecorder.savedFormat(sport) {
                                Text(f.title).font(.caption2).foregroundStyle(.secondary)
                            }
                        }
                        Spacer(minLength: 0)
                        if recorder.phase == .starting && recorder.sport == sport { ProgressView().frame(width: 20) }
                    }
                    .padding(.vertical, 8)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel(sport.title)
                .accessibilityIdentifier(sport.title)
                if !GameFormat.options(for: sport).isEmpty {
                    Button { optionsFor = sport } label: {
                        Image(systemName: "ellipsis.circle").font(.title3).foregroundStyle(.secondary)
                            .frame(width: 36, height: 44).contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("\(sport.title) options")
                    .accessibilityIdentifier("options-\(sport.rawValue)")
                }
            }
            .disabled(recorder.phase == .starting)
          }
          } header: {
              Text("Or choose the sport")
          } footer: {
              Text("With Start, the iPhone guesses the sport from where you played. You can change it there.")
          }
          #if DEBUG
          Text("build \(Bundle.main.object(forInfoDictionaryKey: "CFBundleVersion") as? String ?? "?")")
              .font(.caption2).foregroundStyle(.tertiary)
              .frame(maxWidth: .infinity)
              .listRowBackground(Color.clear)
              .accessibilityIdentifier("build")
          #endif
        }
        .navigationTitle("Heat")
        .sheet(item: $optionsFor) { sport in
            List {
                Section {
                    ForEach(GameFormat.options(for: sport)) { f in
                        Button {
                            optionsFor = nil
                            Task { await recorder.start(sport, format: f) }
                        } label: {
                            HStack {
                                Text(f.title)
                                Spacer()
                                if GameRecorder.savedFormat(sport) == f { Image(systemName: "checkmark").foregroundStyle(.secondary) }
                            }
                        }
                        .accessibilityIdentifier("format-\(f.rawValue)")
                    }
                } header: {
                    Text("Start \(sport.title.lowercased())")
                }
            }
        }
        .task { await recorder.requestPermissions() }
    }
}

/// During a game: numbers on the main page; swipe right for Pause and End (as in Apple's Workout app).
struct LiveView: View {
    @ObservedObject var recorder: GameRecorder
    @State private var page = 1
    @State private var confirmEnd = false

    var body: some View {
        TabView(selection: $page) {
            controls.tag(0)
            metrics.tag(1)
        }
        .tabViewStyle(.page(indexDisplayMode: .always))   // the dots show there is a page to the left
        .navigationBarBackButtonHidden()
        .confirmationDialog("End this game?", isPresented: $confirmEnd, titleVisibility: .visible) {
            Button("End and save") { Task { await recorder.stop() } }
                .accessibilityIdentifier("confirm-end")
            Button("Keep playing", role: .cancel) { page = 1 }
        }
    }

    var metrics: some View {
        TimelineView(.periodic(from: .now, by: 1)) { ctx in
            let live = ctx.cadence == .live
            VStack(alignment: .leading, spacing: 2) {
                HStack(spacing: 4) {
                    Image(systemName: recorder.sport?.symbol ?? "figure.mixed.cardio")
                    Text(recorder.phase == .paused ? "Paused" : recorder.sport?.title ?? "Game")
                }
                .font(.footnote.weight(.medium))
                .foregroundStyle(recorder.phase == .paused ? Color.yellow : Color.secondary)
                Text(clock(recorder.elapsed(at: ctx.date), seconds: live))
                    .font(.system(.largeTitle, design: .rounded).weight(.semibold).monospacedDigit())
                    .foregroundStyle(recorder.phase == .paused ? Color.yellow : Color(red: 1.0, green: 0.42, blue: 0.16))
                    .lineLimit(1).minimumScaleFactor(0.6)
                    .accessibilityIdentifier("elapsed")
                metric(recorder.heartRate > 0 ? "\(Int(recorder.heartRate))" : "––", "BPM", .red)
                metric(String(format: "%.2f", recorder.distance / 1000), "KM", .primary)
                Spacer(minLength: 2)
                HStack(spacing: 5) {
                    Circle().fill(gpsColor).frame(width: 6, height: 6)
                    Text(gpsLine).lineLimit(2)
                }
                .font(.caption2).foregroundStyle(.secondary)
                .accessibilityElement(children: .combine)
                .accessibilityIdentifier("gps-line")
                if recorder.elapsed(at: ctx.date) < 20 {
                    Label("Swipe right to pause or end", systemImage: "chevron.left")
                        .font(.caption2).foregroundStyle(.secondary)
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
            .padding(.horizontal, 4)
        }
    }

    func metric(_ value: String, _ unit: String, _ color: Color) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 3) {
            Text(value).font(.system(.title2, design: .rounded).weight(.medium).monospacedDigit())
            Text(unit).font(.caption2.weight(.semibold)).foregroundStyle(color == .primary ? .secondary : color)
        }
        .accessibilityElement(children: .combine)
    }

    var controls: some View {
        VStack(spacing: 10) {
            HStack(spacing: 10) {
                control(recorder.phase == .paused ? "Resume" : "Pause",
                        recorder.phase == .paused ? "play.fill" : "pause.fill", .yellow) {
                    if recorder.phase == .paused { recorder.resume(); page = 1 } else { recorder.pause() }
                }
                .accessibilityIdentifier("pause")
                control("End", "xmark", .red) { confirmEnd = true }
                    .accessibilityIdentifier("end")
            }
            if recorder.phase == .saving { ProgressView("Saving…") }
        }
        .disabled(recorder.phase == .saving)
    }

    func control(_ title: String, _ symbol: String, _ color: Color, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            VStack(spacing: 6) {
                Image(systemName: symbol).font(.title3.weight(.semibold)).foregroundStyle(color)
                    .frame(width: 58, height: 46)
                    .background(color.opacity(0.22), in: Capsule())
                Text(title).font(.footnote)
            }
        }
        .buttonStyle(.plain)
        .accessibilityLabel(title)
    }

    /// 12:03 under an hour, 1:02:03 above; minutes only when the screen is dimmed (wrist down).
    func clock(_ t: TimeInterval, seconds: Bool) -> String {
        let s = Int(t)
        if !seconds { return s >= 3600 ? String(format: "%d:%02d", s / 3600, s / 60 % 60) : "\(s / 60) min" }
        return s >= 3600 ? String(format: "%d:%02d:%02d", s / 3600, s / 60 % 60, s % 60)
            : String(format: "%d:%02d", s / 60, s % 60)
    }

    var gpsLine: String {
        switch recorder.locationStatus {
        case .denied, .restricted: return "GPS off: iPhone Watch app › Privacy › Location"
        case .notDetermined: return "GPS: waiting for permission"
        default: break
        }
        if recorder.phase == .paused { return "GPS paused" }
        if recorder.lastAccuracy < 0 {
            return recorder.locationError.map { "GPS searching (\($0))" } ?? "GPS searching…"
        }
        return "GPS ±\(Int(recorder.lastAccuracy)) m · \(recorder.fixes) pts"
    }

    var gpsColor: Color {
        if recorder.locationStatus == .denied || recorder.locationStatus == .restricted { return .red }
        if recorder.phase == .paused { return .yellow }
        return recorder.lastAccuracy < 0 ? .orange : recorder.lastAccuracy <= 10 ? .green : .orange
    }
}

struct DoneView: View {
    let title: String
    let text: String
    @ObservedObject var recorder: GameRecorder

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 8) {
                Label(title, systemImage: title == "Saved" ? "checkmark.circle.fill" : "exclamationmark.triangle.fill")
                    .font(.headline).foregroundStyle(title == "Saved" ? Color.green : Color.orange)
                Text(text).font(.footnote)
                    .accessibilityLabel(text.replacingOccurrences(of: "\n", with: ", "))
                    .accessibilityIdentifier("done-text")
                Button("New game") { recorder.reset() }.padding(.top, 4)
            }
        }
    }
}
