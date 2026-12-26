import CoreLocation
import HealthKit
import HeatCore
import SwiftUI

/// GPS paths from Apple Health as GPX files. Made only when the user asks; the sync never sends them.
@MainActor
enum RouteExport {
    static let folder = FileManager.default.temporaryDirectory.appendingPathComponent("heat-gps")

    /// The paths of one workout. A path that cannot be read gives a line with the reason, and no lost workout.
    static func read(_ w: HKWorkout, title: String, store: GameStore) async -> WorkoutRoute {
        func route(_ segments: [[RoutePoint]], _ error: String? = nil) -> WorkoutRoute {
            WorkoutRoute(id: w.uuid.uuidString, title: title, source: w.sourceRevision.source.name, start: w.startDate, end: w.endDate,
                         meters: OtherWorkout(workout: w).meters, segments: segments, error: error)
        }
        do {
            return route(try await store.routes(of: w).map { $0.map {
                RoutePoint(t: $0.timestamp.timeIntervalSince1970, lat: $0.coordinate.latitude, lon: $0.coordinate.longitude, altitude: $0.altitude,
                           hAcc: $0.horizontalAccuracy, vAcc: $0.verticalAccuracy, speed: $0.speed, course: $0.course)
            } })
        } catch { return route([], error.localizedDescription) }
    }

    static func write(_ r: WorkoutRoute, in dir: URL) throws -> URL {
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        let u = dir.appendingPathComponent(GPX.fileName(r))
        try GPX.text(r).write(to: u, atomically: true, encoding: .utf8)
        return u
    }

    /// Each workout in Apple Health with a path: one GPX file. index.csv is written last, so it also shows that the export is complete.
    static func all(store: GameStore, progress: (Int, Int) -> Void = { _, _ in }) async throws -> (paths: Int, points: Int, failed: Int) {
        let workouts = try await HKSampleQueryDescriptor(predicates: [.workout()], sortDescriptors: [SortDescriptor(\.startDate)]).result(for: store.health)
        try? FileManager.default.removeItem(at: folder)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        var rows: [WorkoutRoute] = [], points = 0, paths = 0
        for (i, w) in workouts.enumerated() {
            progress(i, workouts.count)
            let known = store.games.first { $0.id == w.uuid }?.title
            var r = await read(w, title: known ?? ActivityNames.name(w.workoutActivityType), store: store)
            if r.points > 0 { _ = try write(r, in: folder); paths += 1; points += r.points }
            // the index needs only the counts, so the points of old workouts do not stay in memory
            r.segments = r.segments.map { Array(repeating: RoutePoint(t: 0, lat: 0, lon: 0), count: $0.count) }
            rows.append(r)
        }
        try GPX.index(rows).write(to: folder.appendingPathComponent("index.csv"), atomically: true, encoding: .utf8)
        return (paths, points, rows.filter { $0.error != nil }.count)
    }

    /// The folder as one zip file.
    static func zip() throws -> URL {
        let out = FileManager.default.temporaryDirectory.appendingPathComponent("heat-gps.zip")
        var bad: NSError?, result: Result<Void, Error> = .success(())
        NSFileCoordinator().coordinate(readingItemAt: folder, options: .forUploading, error: &bad) { u in
            result = Result { try? FileManager.default.removeItem(at: out); try FileManager.default.copyItem(at: u, to: out) }
        }
        if let bad { throw bad }
        try result.get()
        return out
    }

    /// `-export-gps <mark>`: the user's Mac starts Heat with this over the cable (scripts/get-gps.sh) and then copies the folder from
    /// the app. The file done-<mark> is written last, so an earlier export cannot be taken for this one.
    static func exportIfAsked(store: GameStore) async {
        let args = ProcessInfo.processInfo.arguments
        guard let i = args.firstIndex(of: "-export-gps"), i + 1 < args.count, args[i + 1].allSatisfy(\.isNumber) else { return }
        var text = ""
        do { await store.load(); _ = try await all(store: store) } catch { text = error.localizedDescription }
        try? FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        try? text.write(to: folder.appendingPathComponent("done-\(args[i + 1])"), atomically: true, encoding: .utf8)
    }
}

/// On the page of a workout: a button that shares its GPS path as one GPX file. Not there when the workout has no path.
/// The page does the reading, because an empty toolbar item never starts its own task.
struct SharePath: ViewModifier {
    let workout: HKWorkout
    let title: String
    @EnvironmentObject private var store: GameStore
    @State private var file: URL?
    func body(content: Content) -> some View {
        content
            .toolbar {
                if let file {
                    ToolbarItem(placement: .topBarTrailing) {
                        ShareLink(item: file) { Image(systemName: "point.bottomleft.forward.to.point.topright.scurvepath") }
                            .accessibilityLabel("Share GPS path, GPX file").accessibilityIdentifier("share-path")
                    }
                }
            }
            .task(id: title) {
                let r = await RouteExport.read(workout, title: title, store: store)
                if r.points > 0 { file = try? RouteExport.write(r, in: FileManager.default.temporaryDirectory.appendingPathComponent("path")) }
            }
    }
}

/// On the Export page: all GPS paths as one zip file.
struct RouteExportSection: View {
    @EnvironmentObject private var store: GameStore
    @State private var file: URL?
    @State private var note: String?
    @State private var working = false
    var body: some View {
        Section {
            if let file {
                ShareLink(item: file) { Label(file.lastPathComponent, systemImage: "map") }.accessibilityIdentifier("gps-file")
            } else {
                Button { Task { await make() } } label: {
                    HStack { Label("Make GPS files", systemImage: "map"); if working { Spacer(); ProgressView() } }
                }
                .disabled(working).accessibilityIdentifier("gps-make")
            }
            if let note { Text(note).font(.footnote).foregroundStyle(.secondary).monospacedDigit().accessibilityIdentifier("gps-note") }
        } header: { Text("GPS paths") } footer: {
            Text("One GPX file for each workout that has a path, and a list of all workouts. The files show the places where you train. Heat never sends them by itself.")
        }
    }
    private func make() async {
        working = true; defer { working = false }
        do {
            let n = try await RouteExport.all(store: store) { note = "Workout \($0 + 1) of \($1)" }
            guard n.paths > 0 else { note = n.failed > 0 ? "Heat could not read the paths. Unlock the iPhone and try again." : "No workout in Apple Health has a GPS path."; return }
            file = try RouteExport.zip()
            note = "\(n.paths) paths, \(n.points.formatted()) points" + (n.failed > 0 ? ". \(n.failed) could not be read; see index.csv." : "")
        } catch { note = "Could not make the files: \(error.localizedDescription)" }
    }
}
