import Foundation

// GPS paths as files (GPX 1.1, one file for each workout, and one index of all workouts). They are made only when the
// user asks for them, and they are not part of `HeatExport`: the message to the user's computer has no positions.

public struct RoutePoint: Equatable, Sendable {
    public var t: Double, lat: Double, lon: Double
    public var altitude: Double
    /// Metres; negative = unknown (then the altitude is not valid either, for `vAcc`).
    public var hAcc: Double, vAcc: Double
    /// m/s and degrees; negative = unknown.
    public var speed: Double, course: Double
    public init(t: Double, lat: Double, lon: Double, altitude: Double = 0, hAcc: Double = -1, vAcc: Double = -1, speed: Double = -1, course: Double = -1) {
        self.t = t; self.lat = lat; self.lon = lon; self.altitude = altitude; self.hAcc = hAcc; self.vAcc = vAcc; self.speed = speed; self.course = course
    }
}

/// One workout and its paths. A workout can have more than one route; each one is a segment.
public struct WorkoutRoute: Equatable, Sendable {
    public var id: String, title: String, source: String
    public var start: Date, end: Date
    public var meters: Double?
    public var segments: [[RoutePoint]]
    /// Why the path could not be read, if so.
    public var error: String?
    public init(id: String, title: String, source: String, start: Date, end: Date, meters: Double? = nil, segments: [[RoutePoint]] = [], error: String? = nil) {
        self.id = id; self.title = title; self.source = source; self.start = start; self.end = end; self.meters = meters
        self.segments = segments.map { $0.sorted { $0.t < $1.t } }.filter { !$0.isEmpty }.sorted { $0[0].t < $1[0].t }
        self.error = error
    }
    public var points: Int { segments.reduce(0) { $0 + $1.count } }
}

public enum GPX {
    /// "2026-12-19_2330_soccer_3f2c93dc.gpx": local start time, sport, and the start of the workout's id.
    public static func fileName(_ r: WorkoutRoute, zone: TimeZone = .current) -> String {
        let f = DateFormatter(); f.locale = Locale(identifier: "en_US_POSIX"); f.timeZone = zone; f.dateFormat = "yyyy-MM-dd_HHmm"
        let words = r.title.lowercased().split { !($0.isASCII && ($0.isLetter || $0.isNumber)) }.joined(separator: "-")
        return "\(f.string(from: r.start))_\(words.isEmpty ? "workout" : words)_\(r.id.prefix(8).lowercased()).gpx"
    }

    /// Every stored point, not smoothed and not filtered. Times are UTC.
    public static func text(_ r: WorkoutRoute) -> String {
        let f = ISO8601DateFormatter(); f.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        func n(_ v: Double, _ places: Int) -> String { String(format: "%.\(places)f", locale: Locale(identifier: "en_US_POSIX"), v) }
        var s = """
        <?xml version="1.0" encoding="UTF-8"?>
        <gpx version="1.1" creator="Heat" xmlns="http://www.topografix.com/GPX/1/1" xmlns:heat="urn:heat:gpx:1">
        <metadata><time>\(f.string(from: r.start))</time></metadata>
        <trk><name>\(escape(r.title))</name><src>\(escape(r.source))</src>

        """
        for segment in r.segments {
            s += "<trkseg>\n"
            for p in segment {
                s += "<trkpt lat=\"\(n(p.lat, 8))\" lon=\"\(n(p.lon, 8))\">"
                if p.vAcc > 0 { s += "<ele>\(n(p.altitude, 2))</ele>" }
                s += "<time>\(f.string(from: Date(timeIntervalSince1970: p.t)))</time>"
                let more = [("hAcc", p.hAcc, 2), ("vAcc", p.vAcc > 0 ? p.vAcc : -1, 2), ("speed", p.speed, 3), ("course", p.course, 1)].filter { $0.1 >= 0 }
                if !more.isEmpty { s += "<extensions>" + more.map { "<heat:\($0.0)>\(n($0.1, $0.2))</heat:\($0.0)>" }.joined() + "</extensions>" }
                s += "</trkpt>\n"
            }
            s += "</trkseg>\n"
        }
        return s + "</trk>\n</gpx>\n"
    }

    /// One line for each workout, also for those with no path, so that the reader can see if a file is missing.
    public static func index(_ list: [WorkoutRoute], zone: TimeZone = .current) -> String {
        CSVExport.table(["file", "title", "start_time", "end_time", "minutes", "distance_km", "routes", "points", "source", "workout_id", "error"], list.map { r in
            [r.points > 0 ? fileName(r, zone: zone) : "", r.title, CSVExport.time(r.start, zone), CSVExport.time(r.end, zone), CSVExport.number(r.end.timeIntervalSince(r.start) / 60, 1),
             CSVExport.number(r.meters.map { $0 / 1000 }, 3), String(r.segments.count), String(r.points), r.source, r.id, r.error ?? ""]
        })
    }

    static func escape(_ s: String) -> String {
        s.replacingOccurrences(of: "&", with: "&amp;").replacingOccurrences(of: "<", with: "&lt;").replacingOccurrences(of: ">", with: "&gt;")
    }
}
