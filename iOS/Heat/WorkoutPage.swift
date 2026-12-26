import Charts
import CoreLocation
import HealthKit
import HeatCore
import MapKit
import SwiftUI

/// The simple page of a workout without a field: time, distance, heart rate, zones, and the route if there is one.
struct WorkoutPage: View {
    let item: OtherWorkout
    @EnvironmentObject var activities: ActivityStore
    @EnvironmentObject var games: GameStore
    @State private var heart: [HeartSample] = []
    @State private var route: [CLLocationCoordinate2D] = []
    @State private var loaded = false

    var body: some View {
        List {
            WorkoutNumbers(minutes: item.workout.duration / 60, meters: item.meters, heart: heart,
                           kilocalories: item.workout.statistics(for: HKQuantityType(.activeEnergyBurned))?.sumQuantity()?.doubleValue(for: .kilocalorie()),
                           source: item.source)
            if route.count > 1 { RouteSection(points: route) }
            if heart.count > 1 { HeartSections(heart: heart, end: item.end, zones: HeartZones(maxBPM: activities.maxHeart.bpm)) }
            else if loaded { Section { Text("This workout has no heart rate in Apple Health.").foregroundStyle(.secondary) } }
        }
        .navigationTitle("\(item.name) · \(item.start.formatted(date: .abbreviated, time: .omitted))")
        .navigationBarTitleDisplayMode(.inline)
        .modifier(SharePath(workout: item.workout, title: item.name))
        .task {
            heart = (try? await activities.heart(item.start, item.end)) ?? []
            route = ((try? await games.fixes(for: Game(workout: item.workout, sport: nil))) ?? [])
                .map { CLLocationCoordinate2D(latitude: $0.lat, longitude: $0.lon) }
            loaded = true
        }
    }
}

struct StravaPage: View {
    let a: StravaActivity
    var body: some View {
        List {
            WorkoutNumbers(minutes: a.movingSeconds / 60, meters: a.distanceMeters > 0 ? a.distanceMeters : nil, heart: [],
                           averageHeart: a.averageHeartRate, maxHeart: a.maxHeartRate, source: "Strava")
            let points = StravaAPI.decodePolyline(a.summaryPolyline ?? "").map { CLLocationCoordinate2D(latitude: $0.latitude, longitude: $0.longitude) }
            if points.count > 1 { RouteSection(points: points) }
        }
        .navigationTitle(a.name).navigationBarTitleDisplayMode(.inline)
    }
}

struct WorkoutNumbers: View {
    let minutes: Double
    let meters: Double?
    let heart: [HeartSample]
    var kilocalories: Double? = nil
    var averageHeart: Double? = nil
    var maxHeart: Double? = nil
    let source: String
    var body: some View {
        Section {
            LabeledContent("Time", value: clock(minutes * 60)).accessibilityIdentifier("workout-time")
            if let m = meters {
                LabeledContent("Distance", value: String(format: "%.2f km", m / 1000))
                if m > 200 { LabeledContent("Pace", value: clock(minutes * 60 / (m / 1000)) + " / km") }
            }
            if let avg = averageHeart ?? (heart.isEmpty ? nil : heart.map(\.bpm).reduce(0, +) / Double(heart.count)) {
                LabeledContent("Average heart rate", value: "\(Int(avg.rounded()))")
            }
            if let top = maxHeart ?? heart.map(\.bpm).max() { LabeledContent("Highest heart rate", value: "\(Int(top.rounded()))") }
            if let k = kilocalories, k > 0 { LabeledContent("Active energy", value: "\(Int(k.rounded())) kcal") }
            LabeledContent("Source", value: source)
        }
        .monospacedDigit()
    }
}

struct RouteSection: View {
    let points: [CLLocationCoordinate2D]
    var body: some View {
        Section("Route") {
            Map(interactionModes: [.pan, .zoom]) { MapPolyline(coordinates: points).stroke(Palette.flame, lineWidth: 4) }
                .mapStyle(.imagery).frame(height: 280).listRowInsets(EdgeInsets())
                .accessibilityIdentifier("workout-route")
        }
    }
}

struct HeartSections: View {
    let heart: [HeartSample]
    let end: Date
    let zones: HeartZones
    static let colors: [Color] = [.gray, .blue, .teal, .green, .orange, .red]
    var body: some View {
        let t0 = heart[0].t
        Section("Heart rate") {
            Chart(Array(heart.enumerated()), id: \.offset) { _, h in
                LineMark(x: .value("Minutes", (h.t - t0) / 60), y: .value("Beats", h.bpm)).foregroundStyle(.red)
            }
            .chartYScale(domain: .automatic(includesZero: false)).chartXAxisLabel("minutes")
            .frame(height: 160).padding(.vertical, 6)
        }
        let seconds = zones.zoneSeconds(heart, end: end.timeIntervalSince1970), all = max(1, seconds.reduce(0, +))
        Section("Time in heart rate zones") {
            ForEach((0...5).reversed(), id: \.self) { z in
                HStack(spacing: 10) {
                    Text(z == 0 ? "Below" : "Zone \(z)").font(.subheadline).frame(width: 60, alignment: .leading)
                    GeometryReader { g in
                        Capsule().fill(Self.colors[z]).frame(width: max(2, g.size.width * seconds[z] / all))
                    }
                    .frame(height: 10)
                    Text(clock(seconds[z])).font(.subheadline.monospacedDigit()).foregroundStyle(.secondary).frame(width: 58, alignment: .trailing)
                }
                .accessibilityElement(children: .combine)
            }
        }
    }
}
