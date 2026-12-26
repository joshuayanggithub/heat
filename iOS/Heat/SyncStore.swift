import CryptoKit
import HeatCore
import SwiftUI
import UIKit

/// Sends Heat's log to the user's own computer (any small receiver that takes the message). Off until the user
/// pastes a setup code. Each message is the complete state, so a lost message does no harm.
@MainActor
final class SyncStore: ObservableObject {
    @Published private(set) var target = Keychain.get("sync.target").flatMap(SyncTarget.init)
    @Published private(set) var busy = false
    @Published private(set) var message: String?
    @Published private(set) var lastSent = UserDefaults.standard.object(forKey: "syncTime") as? Date
    /// Set by the first screen: the present state of all logs.
    var snapshot: (() -> HeatExport)?
    private var waiting: Task<Void, Never>?

    /// false: the text is not a setup code.
    func connect(_ code: String) async -> Bool {
        guard let t = SyncTarget(code) else { return false }
        Keychain.set("sync.target", code.trimmingCharacters(in: .whitespacesAndNewlines))
        target = t
        UserDefaults.standard.removeObject(forKey: "syncHash")
        await send()
        return true
    }
    func disconnect() {
        waiting?.cancel()
        Keychain.set("sync.target", nil); target = nil; message = nil; lastSent = nil
        for k in ["syncHash", "syncTime"] { UserDefaults.standard.removeObject(forKey: k) }
    }

    /// Some seconds after the last change, so that a set and its correction go together.
    func changed() {
        guard target != nil else { return }
        waiting?.cancel()
        waiting = Task {
            try? await Task.sleep(for: .seconds(8))
            if !Task.isCancelled { await send() }
        }
    }

    /// iOS gives a closed app some seconds to finish the message.
    func leaving() {
        guard target != nil else { return }
        waiting?.cancel()
        var id = UIBackgroundTaskIdentifier.invalid
        id = UIApplication.shared.beginBackgroundTask { UIApplication.shared.endBackgroundTask(id); id = .invalid }
        Task {
            await send()
            if id != .invalid { UIApplication.shared.endBackgroundTask(id); id = .invalid }
        }
    }

    func send(force: Bool = false) async {
        guard let target, let snapshot, !busy else { return }
        let state = snapshot()
        // A new installation has empty logs. It must not replace the data on the computer.
        guard !state.sessions.isEmpty || !state.body.isEmpty || !(state.health ?? []).isEmpty else { message = "There is no data to send yet."; return }
        guard let data = try? state.json() else { message = "Could not make the message."; return }
        let hash = SHA256.hash(data: data).map { String(format: "%02x", $0) }.joined()
        guard force || hash != UserDefaults.standard.string(forKey: "syncHash") else { return }
        busy = true; defer { busy = false }
        do {
            let (_, answer) = try await URLSession.shared.data(for: target.request(data))
            guard target == self.target else { return }              // disconnected in the meantime
            switch (answer as? HTTPURLResponse)?.statusCode ?? 0 {
            case 200:
                lastSent = Date(); message = nil
                UserDefaults.standard.set(hash, forKey: "syncHash"); UserDefaults.standard.set(lastSent, forKey: "syncTime")
            case 401: message = "The computer did not accept the setup code. Paste a new one."
            case let code: message = "The computer answered with error \(code). Heat tries again later."
            }
        } catch { message = "Could not reach the computer. Heat tries again later. Check that Tailscale is on." }
    }
}

extension HeatExport {
    /// Workouts from Apple Health without those that stand for a session in Heat's own logs. nil = not read yet.
    @MainActor
    static func health(games: [Game], others: [OtherWorkout], strength: StrengthLog, mobility: MobilityLog) -> [SyncWorkout]? {
        guard !games.isEmpty || !others.isEmpty else { return nil }
        let own = Set(strength.sessions.compactMap(\.workoutID) + mobility.sessions.compactMap(\.workoutID))
        let a = games.map { g in
            row(g.workout.uuid, heat: g.sourceIsHeat, g.title, g.sport == .soccer ? "Soccer" : g.sport == nil ? "Other" : "Cardio", g.start, g.end, OtherWorkout(workout: g.workout))
        }
        let b = others.filter { !own.contains($0.id) && $0.workout.metadata?[StrengthStore.sessionKey] == nil && $0.workout.metadata?[MobilityStore.sessionKey] == nil }
            .map { w in
                row(w.id, heat: w.workout.sourceRevision.source.bundleIdentifier.hasPrefix("com.joshuayanggithub.heat"), w.name,
                    w.kind == .strength ? "Strength" : w.kind == .mobility ? "Mobility" : "Cardio", w.start, w.end, w)
            }
        return (a + b).sorted { $0.start < $1.start }
    }
    @MainActor
    private static func row(_ id: UUID, heat: Bool, _ title: String, _ kind: String, _ start: Date, _ end: Date, _ w: OtherWorkout) -> SyncWorkout {
        SyncWorkout(id: id.uuidString, source: heat ? "Heat" : "Apple Health", title: title, kind: kind, start: start, end: end, meters: w.meters, kcal: w.kcal)
    }
}

struct SyncSettings: View {
    @EnvironmentObject var sync: SyncStore
    @State private var code = ""
    @State private var bad = false
    @FocusState private var typing: Bool
    var body: some View {
        Section {
            if sync.target != nil {
                LabeledContent("Last sync", value: sync.lastSent?.formatted(date: .abbreviated, time: .shortened) ?? "Not yet")
                    .accessibilityIdentifier("sync-last")
                Button("Sync now") { Task { await sync.send(force: true) } }.disabled(sync.busy).accessibilityIdentifier("sync-now")
                Button("Disconnect", role: .destructive) { sync.disconnect() }.accessibilityIdentifier("sync-off")
            } else {
                SecureField("Setup code", text: $code).textInputAutocapitalization(.never).autocorrectionDisabled().focused($typing).accessibilityIdentifier("sync-code")
                Button("Connect") { typing = false; Task { bad = !(await sync.connect(code)); if !bad { code = "" } } }
                    .disabled(code.isEmpty || sync.busy).accessibilityIdentifier("sync-connect")
                if bad { Text("This is not a setup code. It starts with https:// and has a # in it.").font(.footnote).foregroundStyle(Palette.red).accessibilityIdentifier("sync-bad") }
            }
            if let m = sync.message { Text(m).font(.footnote).foregroundStyle(.secondary) }
            NavigationLink("Export files (CSV, GPS)") { ExportPage() }.accessibilityIdentifier("export")
        } header: { Text("Your computer") } footer: {
            Text("Heat sends your sessions, workouts and body measurements to your own computer, for the Fitness tab there. It sends no GPS routes and no heart rate. Without a setup code, it sends nothing.")
        }
    }
}

/// One CSV file for each kind of data, and one JSON file with all of it.
struct ExportPage: View {
    @EnvironmentObject var strength: StrengthStore
    @EnvironmentObject var mobility: MobilityStore
    @EnvironmentObject var bodyLog: BodyStore
    @EnvironmentObject var sync: SyncStore
    @State private var files: [URL] = []
    @State private var error: String?
    var body: some View {
        List {
            Section {
                ForEach(files, id: \.self) { f in
                    ShareLink(item: f) { Label(f.lastPathComponent, systemImage: f.pathExtension == "csv" ? "tablecells" : "curlybraces") }
                        .accessibilityIdentifier("file-\(f.lastPathComponent)")
                }
                if let error { Text(error).foregroundStyle(Palette.red) }
            } footer: { Text("Tap a file to save it or to send it. These files have no GPS paths.") }
            if files.count > 1 { Section { ShareLink("Share all files", items: files).accessibilityIdentifier("share-all") } }
            RouteExportSection()
        }
        .navigationTitle("Export").navigationBarTitleDisplayMode(.inline)
        .task { make() }
    }
    private func make() {
        guard let all = sync.snapshot?() else { return }
        let dir = FileManager.default.temporaryDirectory.appendingPathComponent("export")
        do {
            try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
            let texts = [("heat-strength.csv", CSVExport.strength(strength.log)), ("heat-mobility.csv", CSVExport.mobility(mobility.log)),
                         ("heat-body.csv", CSVExport.body(bodyLog.log)), ("heat-workouts.csv", CSVExport.workouts((all.sessions + (all.health ?? [])).sorted { $0.start < $1.start })),
                         ("heat-all.json", String(decoding: try all.json(), as: UTF8.self))]
            files = try texts.map { name, text in
                let u = dir.appendingPathComponent(name)
                try text.write(to: u, atomically: true, encoding: .utf8)
                return u
            }
        } catch { self.error = "Could not make the files: \(error.localizedDescription)" }
    }
}
