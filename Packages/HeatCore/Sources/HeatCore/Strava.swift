import Foundation

// Strava plan B. Plan A is Apple Health (Strava writes its runs there).
// This file has no network code: it builds the requests and reads the answers, so that all of it
// can be tested on the Mac with saved example answers. NOT TESTED WITH A REAL STRAVA ACCOUNT.
// Source of the formats: https://developers.strava.com/docs/authentication/ and
// https://developers.strava.com/docs/reference/ (read 23 Dec 2026).

/// The values of the user's own Strava API application (https://www.strava.com/settings/api).
public struct StravaConfig: Equatable, Sendable {
    public var clientID: String
    public var clientSecret: String
    /// Must be inside the "Authorization Callback Domain" of the Strava application.
    public var redirectURI: String

    public init(clientID: String, clientSecret: String, redirectURI: String = "heat://strava") {
        self.clientID = clientID
        self.clientSecret = clientSecret
        self.redirectURI = redirectURI
    }

    public var isComplete: Bool {
        !clientID.trimmingCharacters(in: .whitespaces).isEmpty && !clientSecret.trimmingCharacters(in: .whitespaces).isEmpty
    }
}

public struct StravaTokens: Codable, Equatable, Sendable {
    public var accessToken: String
    public var refreshToken: String
    public var expiresAt: Date
    /// Scopes that the athlete accepted. They can remove some on the sign-in page.
    public var scope: String?

    public init(accessToken: String, refreshToken: String, expiresAt: Date, scope: String? = nil) {
        self.accessToken = accessToken
        self.refreshToken = refreshToken
        self.expiresAt = expiresAt
        self.scope = scope
    }

    /// Access tokens are good for 6 hours. Renew a little early.
    public func needsRefresh(now: Date = Date(), margin: TimeInterval = 300) -> Bool {
        expiresAt.timeIntervalSince(now) < margin
    }

    /// The activity list needs `activity:read` or `activity:read_all`.
    public var canReadActivities: Bool {
        guard let scope else { return true }
        return scope.split(whereSeparator: { $0 == "," || $0 == " " }).contains { $0 == "activity:read" || $0 == "activity:read_all" }
    }
}

public enum StravaError: Error, Equatable {
    case denied                 // the athlete pressed Cancel on the Strava page
    case stateMismatch          // the answer does not belong to this sign-in
    case noCode
    case badAnswer(String)
    case http(Int, String)
    case rateLimited
}

public struct StravaActivity: Equatable, Identifiable, Sendable {
    public var id: Int64
    public var name: String
    public var sportType: String            // "Run", "TrailRun", "Walk", "Ride" ...
    public var start: Date
    public var distanceMeters: Double
    public var movingSeconds: Double
    public var elapsedSeconds: Double
    public var elevationGainMeters: Double
    public var averageHeartRate: Double?
    public var maxHeartRate: Double?
    public var summaryPolyline: String?

    public var end: Date { start.addingTimeInterval(elapsedSeconds) }

    public var kind: StravaKind { StravaKind(sportType: sportType) }

    /// Seconds for each kilometre while moving. Nil if there is no distance.
    public var paceSecondsPerKm: Double? {
        distanceMeters > 50 && movingSeconds > 0 ? movingSeconds / (distanceMeters / 1000) : nil
    }
}

public enum StravaKind: String, Sendable {
    case run, walk, hike, ride, swim, other

    public init(sportType: String) {
        switch sportType {
        case "Run", "TrailRun", "VirtualRun": self = .run
        case "Walk": self = .walk
        case "Hike": self = .hike
        case "Ride", "MountainBikeRide", "GravelRide", "EBikeRide", "EMountainBikeRide", "VirtualRide", "Velomobile", "Handcycle": self = .ride
        case "Swim": self = .swim
        default: self = .other
        }
    }
}

/// One sample of the detailed record of an activity.
public struct StravaSample: Equatable, Sendable {
    public var seconds: Double          // from the start of the activity
    public var latitude: Double
    public var longitude: Double
    public var altitude: Double?
    public var heartRate: Double?
}

public struct StravaRateLimit: Equatable, Sendable {
    public var limit15Min: Int
    public var limitDay: Int
    public var used15Min: Int
    public var usedDay: Int

    public var isClose: Bool { used15Min >= limit15Min - 5 || usedDay >= limitDay - 20 }
}

public enum StravaAPI {
    static let host = "https://www.strava.com"

    // MARK: Sign-in

    /// The page to show in ASWebAuthenticationSession. `state` is a random text that must come back unchanged.
    public static func authorizeURL(_ config: StravaConfig, state: String) -> URL {
        var c = URLComponents(string: host + "/oauth/mobile/authorize")!
        c.queryItems = [
            .init(name: "client_id", value: config.clientID),
            .init(name: "redirect_uri", value: config.redirectURI),
            .init(name: "response_type", value: "code"),
            .init(name: "approval_prompt", value: "auto"),
            .init(name: "scope", value: "activity:read_all"),
            .init(name: "state", value: state),
        ]
        return c.url!
    }

    /// Reads the address that Strava sends the athlete back to. Returns the one-time code and the accepted scopes.
    public static func code(fromCallback url: URL, expectedState: String) throws -> (code: String, scope: String?) {
        let items = URLComponents(url: url, resolvingAgainstBaseURL: false)?.queryItems ?? []
        func value(_ name: String) -> String? { items.first { $0.name == name }?.value }
        if value("error") != nil { throw StravaError.denied }
        guard value("state") == expectedState else { throw StravaError.stateMismatch }
        guard let code = value("code"), !code.isEmpty else { throw StravaError.noCode }
        return (code, value("scope"))
    }

    public static func tokenRequest(_ config: StravaConfig, code: String) -> URLRequest {
        form(host + "/oauth/token", [
            "client_id": config.clientID, "client_secret": config.clientSecret,
            "code": code, "grant_type": "authorization_code",
        ])
    }

    public static func refreshRequest(_ config: StravaConfig, refreshToken: String) -> URLRequest {
        form(host + "/oauth/token", [
            "client_id": config.clientID, "client_secret": config.clientSecret,
            "refresh_token": refreshToken, "grant_type": "refresh_token",
        ])
    }

    /// Reads the answer of a token or renew request. A renew can give a NEW refresh token; the old one
    /// stops immediately, so always save what this returns. `scope` is kept from before if the answer has none.
    public static func tokens(from data: Data, scope: String? = nil) throws -> StravaTokens {
        guard let o = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
              let access = o["access_token"] as? String, let refresh = o["refresh_token"] as? String,
              let expires = number(o["expires_at"]) else {
            throw StravaError.badAnswer("token")
        }
        return StravaTokens(accessToken: access, refreshToken: refresh,
                            expiresAt: Date(timeIntervalSince1970: expires),
                            scope: (o["scope"] as? String) ?? scope)
    }

    // MARK: Activities

    /// One page of the athlete's activities that started after `after`, oldest first.
    public static func activitiesRequest(accessToken: String, after: Date?, page: Int = 1, perPage: Int = 100) -> URLRequest {
        var c = URLComponents(string: host + "/api/v3/athlete/activities")!
        var q: [URLQueryItem] = [.init(name: "page", value: String(max(1, page))),
                                 .init(name: "per_page", value: String(min(200, max(1, perPage))))]
        if let after { q.append(.init(name: "after", value: String(Int(after.timeIntervalSince1970)))) }
        c.queryItems = q
        return bearer(c.url!, accessToken)
    }

    public static func activities(from data: Data) throws -> [StravaActivity] {
        guard let list = try? JSONSerialization.jsonObject(with: data) as? [[String: Any]] else {
            throw StravaError.badAnswer("activities")
        }
        return list.compactMap { o in
            guard let id = number(o["id"]), let startText = o["start_date"] as? String,
                  let start = date(startText) else { return nil }
            let map = o["map"] as? [String: Any]
            let line = map?["summary_polyline"] as? String
            let hasHR = (o["has_heartrate"] as? Bool) ?? (o["average_heartrate"] != nil)
            return StravaActivity(
                id: Int64(id), name: (o["name"] as? String) ?? "Activity",
                sportType: (o["sport_type"] as? String) ?? (o["type"] as? String) ?? "Workout",
                start: start,
                distanceMeters: number(o["distance"]) ?? 0,
                movingSeconds: number(o["moving_time"]) ?? 0,
                elapsedSeconds: number(o["elapsed_time"]) ?? number(o["moving_time"]) ?? 0,
                elevationGainMeters: number(o["total_elevation_gain"]) ?? 0,
                averageHeartRate: hasHR ? number(o["average_heartrate"]) : nil,
                maxHeartRate: hasHR ? number(o["max_heartrate"]) : nil,
                summaryPolyline: (line?.isEmpty ?? true) ? nil : line)
        }
    }

    /// The detailed record of one activity (position, time, heart rate, height).
    public static func streamsRequest(accessToken: String, activityID: Int64) -> URLRequest {
        var c = URLComponents(string: host + "/api/v3/activities/\(activityID)/streams")!
        c.queryItems = [.init(name: "keys", value: "latlng,time,heartrate,altitude"),
                        .init(name: "key_by_type", value: "true")]
        return bearer(c.url!, accessToken)
    }

    /// Reads a streams answer. Strava's page shows a list of `{type, data}` objects; the service is also
    /// known to answer with one object that has the types as keys. Both shapes are read.
    public static func samples(from data: Data) throws -> [StravaSample] {
        let json = try? JSONSerialization.jsonObject(with: data)
        var byType: [String: [Any]] = [:]
        if let list = json as? [[String: Any]] {
            for s in list { if let t = s["type"] as? String, let d = s["data"] as? [Any] { byType[t] = d } }
        } else if let o = json as? [String: Any] {
            for (t, v) in o { if let d = (v as? [String: Any])?["data"] as? [Any] { byType[t] = d } }
        } else {
            throw StravaError.badAnswer("streams")
        }
        guard let positions = byType["latlng"] else { return [] }      // an activity without GPS
        let time = byType["time"], hr = byType["heartrate"], alt = byType["altitude"]
        var out: [StravaSample] = []
        out.reserveCapacity(positions.count)
        for (i, p) in positions.enumerated() {
            guard let pair = p as? [Any], pair.count == 2, let lat = number(pair[0]), let lon = number(pair[1]),
                  abs(lat) <= 90, abs(lon) <= 180 else { continue }
            func at(_ a: [Any]?) -> Double? { a.flatMap { i < $0.count ? number($0[i]) : nil } }
            out.append(StravaSample(seconds: at(time) ?? Double(i), latitude: lat, longitude: lon,
                                    altitude: at(alt), heartRate: at(hr)))
        }
        return out
    }

    // MARK: Answers in general

    /// Call this for each HTTP answer before the body is read.
    public static func check(status: Int, body: Data) throws {
        if status == 429 { throw StravaError.rateLimited }
        guard (200..<300).contains(status) else {
            throw StravaError.http(status, String(decoding: body.prefix(200), as: UTF8.self))
        }
    }

    /// From the answer headers `X-RateLimit-Limit` and `X-RateLimit-Usage` ("15 minutes,day").
    public static func rateLimit(limit: String?, usage: String?) -> StravaRateLimit? {
        func pair(_ s: String?) -> (Int, Int)? {
            let p = (s ?? "").split(separator: ",").compactMap { Int($0.trimmingCharacters(in: .whitespaces)) }
            return p.count == 2 ? (p[0], p[1]) : nil
        }
        guard let l = pair(limit), let u = pair(usage) else { return nil }
        return StravaRateLimit(limit15Min: l.0, limitDay: l.1, used15Min: u.0, usedDay: u.1)
    }

    // MARK: Route line

    /// Decodes the short route line of the activity list (Google "encoded polyline", 5 decimals).
    public static func decodePolyline(_ text: String) -> [(latitude: Double, longitude: Double)] {
        var out: [(Double, Double)] = []
        var lat = 0, lon = 0
        let bytes = Array(text.utf8)
        var i = 0
        func next() -> Int? {
            var result = 0, shift = 0
            while i < bytes.count {
                let b = Int(bytes[i]) - 63
                i += 1
                guard b >= 0 else { return nil }
                result |= (b & 0x1F) << shift
                shift += 5
                if b < 0x20 { return (result & 1) != 0 ? ~(result >> 1) : (result >> 1) }
            }
            return nil
        }
        while i < bytes.count {
            guard let dLat = next(), let dLon = next() else { break }
            lat += dLat
            lon += dLon
            out.append((Double(lat) / 1e5, Double(lon) / 1e5))
        }
        return out.map { (latitude: $0.0, longitude: $0.1) }
    }

    // MARK: One workout, one row

    /// True if a Strava activity and a workout from Apple Health are the same event: the times overlap for
    /// more than half of the shorter one (one recorder is often started late). Used so that an activity that is in both places shows one time only.
    /// A game that was left running for a day (more than 4 times as long) does not hide a run on that day.
    public static func isSameWorkout(_ activity: StravaActivity, healthStart: Date, healthEnd: Date) -> Bool {
        let overlap = min(activity.end, healthEnd).timeIntervalSince(max(activity.start, healthStart))
        return sameLength(activity.elapsedSeconds, healthEnd.timeIntervalSince(healthStart), overlap: overlap)
    }

    static func sameLength(_ a: Double, _ b: Double, overlap: Double) -> Bool {
        let shorter = min(a, b)
        return shorter > 0 && overlap > shorter * 0.5 && max(a, b) <= shorter * 4
    }

    /// The Strava activities that are not already in Apple Health.
    public static func notInHealth(_ activities: [StravaActivity], health: [(start: Date, end: Date)]) -> [StravaActivity] {
        activities.filter { a in !health.contains { isSameWorkout(a, healthStart: $0.start, healthEnd: $0.end) } }
    }

    // MARK: Helpers

    private static func form(_ url: String, _ fields: [String: String]) -> URLRequest {
        var r = URLRequest(url: URL(string: url)!)
        r.httpMethod = "POST"
        r.setValue("application/x-www-form-urlencoded", forHTTPHeaderField: "Content-Type")
        var allowed = CharacterSet.alphanumerics
        allowed.insert(charactersIn: "-._~")
        r.httpBody = fields.sorted { $0.key < $1.key }
            .map { "\($0.key)=\($0.value.addingPercentEncoding(withAllowedCharacters: allowed) ?? "")" }
            .joined(separator: "&").data(using: .utf8)
        return r
    }

    private static func bearer(_ url: URL, _ token: String) -> URLRequest {
        var r = URLRequest(url: url)
        r.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")
        return r
    }

    private static func number(_ v: Any?) -> Double? {
        // `v is Bool` is also true for the numbers 0 and 1, so ask for the real type.
        if let n = v as? NSNumber { return CFGetTypeID(n) == CFBooleanGetTypeID() ? nil : n.doubleValue }
        if let s = v as? String { return Double(s) }
        return nil
    }

    private static func date(_ text: String) -> Date? {
        let f = ISO8601DateFormatter()
        if let d = f.date(from: text) { return d }
        f.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        return f.date(from: text)
    }
}
