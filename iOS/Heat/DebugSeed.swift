#if DEBUG
import CoreLocation
import Foundation
import HealthKit

/// Debug builds only: `-seed-game` writes one made-up soccer workout with a GPS route into Apple Health (for the
/// simulator UI test), unless one is already there. The rest of the app then reads it through the normal path.
enum DebugSeed {
    static var requested: Bool { ProcessInfo.processInfo.arguments.contains("-seed-game") }

    static func seed(_ health: HKHealthStore) async throws {
        try await health.requestAuthorization(toShare: [HKObjectType.workoutType(), HKSeriesType.workoutRoute()],
                                              read: [HKObjectType.workoutType(), HKSeriesType.workoutRoute()])
        let existing = try await HKSampleQueryDescriptor(
            predicates: [.workout(NSCompoundPredicate(andPredicateWithSubpredicates: [
                HKQuery.predicateForWorkouts(with: .soccer), HKQuery.predicateForObjects(withMetadataKey: SeedKey)]))],
            sortDescriptors: [], limit: 1)
            .result(for: health)
        if !existing.isEmpty { return }
        let config = HKWorkoutConfiguration()
        config.activityType = .soccer
        config.locationType = .outdoor
        let end = Date().addingTimeInterval(-600)
        let start = end.addingTimeInterval(-20 * 60)
        let builder = HKWorkoutBuilder(healthStore: health, configuration: config, device: .local())
        try await builder.beginCollection(at: start)
        try await builder.addMetadata([SeedKey: true])
        try await builder.endCollection(at: end)
        guard let workout = try await builder.finishWorkout() else { return }
        let route = HKWorkoutRouteBuilder(healthStore: health, device: .local())
        var locs: [CLLocation] = []
        let lat0 = 51.55412, lon0 = -0.02704   // a pitch on Hackney Marshes, London
        for k in 0..<1200 {
            let phase = Double(k) / 60
            let u = 30 * sin(phase) + (k % 240 > 225 ? 20 : 0), v = 15 * cos(phase * 1.7)
            let t = start.addingTimeInterval(Double(k))
            locs.append(CLLocation(coordinate: CLLocationCoordinate2D(latitude: lat0 + v / 111_320,
                                                                      longitude: lon0 + u / (111_320 * cos(lat0 * .pi / 180))),
                                   altitude: 10, horizontalAccuracy: 4, verticalAccuracy: 4,
                                   course: 0, speed: k % 240 > 225 ? 6.5 : 1.5, timestamp: t))
        }
        try await route.insertRouteData(locs)
        _ = try await route.finishRoute(with: workout, metadata: nil)
    }

    /// `-seed-walk` (with -seed-game): a 45 min walk without a route and without heart rate, one hour ago.
    static func seedWalk(_ health: HKHealthStore) async throws {
        let recent = HKQuery.predicateForSamples(withStart: Date().addingTimeInterval(-3 * 3600), end: Date())
        let existing = try await HKSampleQueryDescriptor(
            predicates: [.workout(NSCompoundPredicate(andPredicateWithSubpredicates: [HKQuery.predicateForWorkouts(with: .walking), recent]))],
            sortDescriptors: [], limit: 1).result(for: health)
        if !existing.isEmpty { return }
        let config = HKWorkoutConfiguration()
        config.activityType = .walking
        let start = Date().addingTimeInterval(-3600)
        let b = HKWorkoutBuilder(healthStore: health, configuration: config, device: .local())
        try await b.beginCollection(at: start)
        try await b.addMetadata([SeedKey: true])
        try await b.endCollection(at: start.addingTimeInterval(45 * 60))
        _ = try await b.finishWorkout()
    }

    /// `-seed-auto` (with -seed-game): two plain-Start games, as the watch saves them (type Other + Heat's tag):
    /// a 25 min game inside a 9 × 7 m half pickleball court, and a 30 min indoor game with no GPS route.
    static var autoRequested: Bool { ProcessInfo.processInfo.arguments.contains("-seed-auto") }

    static func seedAuto(_ health: HKHealthStore) async throws {
        let existing = try await HKSampleQueryDescriptor(
            predicates: [.workout(NSCompoundPredicate(andPredicateWithSubpredicates: [
                HKQuery.predicateForWorkouts(with: .other), HKQuery.predicateForObjects(withMetadataKey: SeedKey)]))],
            sortDescriptors: [], limit: 1)
            .result(for: health)
        if !existing.isEmpty { return }
        func workout(start: Date, minutes: Double) async throws -> HKWorkout? {
            let config = HKWorkoutConfiguration()
            config.activityType = .other
            config.locationType = .outdoor
            let b = HKWorkoutBuilder(healthStore: health, configuration: config, device: .local())
            try await b.beginCollection(at: start)
            try await b.addMetadata([HeatAutoKey: true, SeedKey: true])
            try await b.endCollection(at: start.addingTimeInterval(minutes * 60))
            return try await b.finishWorkout()
        }
        // indoor: no route
        _ = try await workout(start: Date().addingTimeInterval(-5 * 3600), minutes: 30)
        // outdoor pickleball: random walk in one half court
        let start = Date().addingTimeInterval(-3 * 3600)
        guard let w = try await workout(start: start, minutes: 25) else { return }
        let lat0 = 51.5620, lon0 = -0.0230
        var x = 0.0, y = 0.0, tx = 0.0, ty = 0.0, seed: UInt64 = 42
        func rnd() -> Double { seed = seed &* 6364136223846793005 &+ 1442695040888963407; return Double(seed >> 11) / Double(1 << 53) }
        var locs: [CLLocation] = []
        for k in 0..<1500 {
            if hypot(tx - x, ty - y) < 1.5 { tx = (rnd() - 0.5) * 9; ty = (rnd() - 0.5) * 7 }
            let d = hypot(tx - x, ty - y); if d > 0 { x += (tx - x) / d * 1.5; y += (ty - y) / d * 1.5 }
            let nx = x + (rnd() - 0.5) * 4, ny = y + (rnd() - 0.5) * 4
            locs.append(CLLocation(coordinate: CLLocationCoordinate2D(latitude: lat0 + ny / 111_320,
                                                                      longitude: lon0 + nx / (111_320 * cos(lat0 * .pi / 180))),
                                   altitude: 10, horizontalAccuracy: 4, verticalAccuracy: 4,
                                   course: 0, speed: 1.5, timestamp: start.addingTimeInterval(Double(k))))
        }
        let route = HKWorkoutRouteBuilder(healthStore: health, device: .local())
        try await route.insertRouteData(locs)
        _ = try await route.finishRoute(with: w, metadata: nil)
    }
}

/// Same string as SportGuess.metadataKey (this file does not import HeatCore).
private let HeatAutoKey = "HeatAutoSport"
/// Marks the made-up games, so games from the watch tests do not count as "already seeded".
private let SeedKey = "HeatDebugSeed"
#endif
