import XCTest
@testable import HeatCore

/// Strava plan B, tested with saved example answers in Strava's documented format.
/// These tests do not prove that the real service accepts the requests: no account or key was used.
final class StravaTests: XCTestCase {
    let config = StravaConfig(clientID: "12345", clientSecret: "s3cr&t/=", redirectURI: "heat://strava")

    func query(_ url: URL) -> [String: String] {
        Dictionary(uniqueKeysWithValues: (URLComponents(url: url, resolvingAgainstBaseURL: false)?.queryItems ?? [])
            .map { ($0.name, $0.value ?? "") })
    }

    func testConfigIsCompleteOnlyWithBothValues() {
        XCTAssertTrue(config.isComplete)
        XCTAssertFalse(StravaConfig(clientID: " ", clientSecret: "x").isComplete)
        XCTAssertFalse(StravaConfig(clientID: "1", clientSecret: "").isComplete)
    }

    func testAuthorizeURL() {
        let url = StravaAPI.authorizeURL(config, state: "abc")
        XCTAssertEqual(url.host, "www.strava.com")
        XCTAssertEqual(url.path, "/oauth/mobile/authorize")
        let q = query(url)
        XCTAssertEqual(q["client_id"], "12345")
        XCTAssertEqual(q["redirect_uri"], "heat://strava")
        XCTAssertEqual(q["response_type"], "code")
        XCTAssertEqual(q["scope"], "activity:read_all")
        XCTAssertEqual(q["state"], "abc")
        XCTAssertNil(q["client_secret"], "the secret must never be in the sign-in address")
    }

    func testCallbackGivesCode() throws {
        let r = try StravaAPI.code(fromCallback: URL(string: "heat://strava?state=abc&code=c0de&scope=read,activity:read_all")!,
                                   expectedState: "abc")
        XCTAssertEqual(r.code, "c0de")
        XCTAssertEqual(r.scope, "read,activity:read_all")
    }

    func testCallbackFaults() {
        XCTAssertThrowsError(try StravaAPI.code(fromCallback: URL(string: "heat://strava?state=abc&error=access_denied")!, expectedState: "abc")) {
            XCTAssertEqual($0 as? StravaError, .denied)
        }
        XCTAssertThrowsError(try StravaAPI.code(fromCallback: URL(string: "heat://strava?state=other&code=c")!, expectedState: "abc")) {
            XCTAssertEqual($0 as? StravaError, .stateMismatch)
        }
        XCTAssertThrowsError(try StravaAPI.code(fromCallback: URL(string: "heat://strava?state=abc")!, expectedState: "abc")) {
            XCTAssertEqual($0 as? StravaError, .noCode)
        }
    }

    func testTokenAndRefreshRequests() {
        let t = StravaAPI.tokenRequest(config, code: "c0de")
        XCTAssertEqual(t.httpMethod, "POST")
        XCTAssertEqual(t.url?.absoluteString, "https://www.strava.com/oauth/token")
        XCTAssertEqual(String(data: t.httpBody!, encoding: .utf8),
                       "client_id=12345&client_secret=s3cr%26t%2F%3D&code=c0de&grant_type=authorization_code")
        let r = StravaAPI.refreshRequest(config, refreshToken: "old")
        XCTAssertEqual(String(data: r.httpBody!, encoding: .utf8),
                       "client_id=12345&client_secret=s3cr%26t%2F%3D&grant_type=refresh_token&refresh_token=old")
    }

    func testTokensFromAnswer() throws {
        let first = """
        {"token_type":"Bearer","expires_at":1798070400,"expires_in":21600,"refresh_token":"r1","access_token":"a1",
         "athlete":{"id":1},"scope":"read,activity:read_all"}
        """.data(using: .utf8)!
        let t = try StravaAPI.tokens(from: first)
        XCTAssertEqual(t.accessToken, "a1")
        XCTAssertEqual(t.refreshToken, "r1")
        XCTAssertEqual(t.expiresAt, Date(timeIntervalSince1970: 1798070400))
        XCTAssertTrue(t.canReadActivities)

        // A renew answer has no scope and can have a new refresh token.
        let renew = #"{"token_type":"Bearer","access_token":"a2","expires_at":1798092000,"expires_in":21600,"refresh_token":"r2"}"#.data(using: .utf8)!
        let t2 = try StravaAPI.tokens(from: renew, scope: t.scope)
        XCTAssertEqual(t2.refreshToken, "r2")
        XCTAssertEqual(t2.scope, "read,activity:read_all")

        XCTAssertThrowsError(try StravaAPI.tokens(from: #"{"message":"Bad Request"}"#.data(using: .utf8)!))
    }

    func testNeedsRefreshAndScope() {
        let now = Date(timeIntervalSince1970: 1_000_000)
        let t = StravaTokens(accessToken: "a", refreshToken: "r", expiresAt: now.addingTimeInterval(3600), scope: "read")
        XCTAssertFalse(t.needsRefresh(now: now))
        XCTAssertTrue(t.needsRefresh(now: now.addingTimeInterval(3400)))
        XCTAssertTrue(t.needsRefresh(now: now.addingTimeInterval(4000)))
        XCTAssertFalse(t.canReadActivities, "the athlete removed the activity scope on the sign-in page")
    }

    func testActivitiesRequest() {
        let r = StravaAPI.activitiesRequest(accessToken: "a1", after: Date(timeIntervalSince1970: 1_700_000_000), page: 2, perPage: 500)
        XCTAssertEqual(r.value(forHTTPHeaderField: "Authorization"), "Bearer a1")
        XCTAssertEqual(r.url?.path, "/api/v3/athlete/activities")
        let q = query(r.url!)
        XCTAssertEqual(q["after"], "1700000000")
        XCTAssertEqual(q["page"], "2")
        XCTAssertEqual(q["per_page"], "200")
        XCTAssertNil(query(StravaAPI.activitiesRequest(accessToken: "a", after: nil).url!)["after"])
    }

    func testActivitiesFromAnswer() throws {
        let json = """
        [
          {"resource_state":2,"name":"Morning Run","distance":8046.7,"moving_time":2520,"elapsed_time":2700,
           "total_elevation_gain":42.0,"type":"Run","sport_type":"TrailRun","id":154504250376823,
           "start_date":"2026-12-20T15:02:11Z","start_date_local":"2026-12-20T07:02:11Z",
           "average_speed":3.19,"has_heartrate":true,"average_heartrate":140.3,"max_heartrate":178,
           "map":{"id":"a1","summary_polyline":"_p~iF~ps|U_ulLnnqC_mqNvxq`@","resource_state":2},"start_latlng":[38.5,-120.2]},
          {"name":"Indoor ride","distance":0,"moving_time":1800,"elapsed_time":1800,"total_elevation_gain":0,
           "type":"Ride","sport_type":"VirtualRide","id":2,"start_date":"2026-12-21T02:00:00Z",
           "has_heartrate":false,"map":{"id":"a2","summary_polyline":null}},
          {"name":"No date","id":3}
        ]
        """.data(using: .utf8)!
        let list = try StravaAPI.activities(from: json)
        XCTAssertEqual(list.count, 2, "an entry without a start date is ignored")
        let run = list[0]
        XCTAssertEqual(run.id, 154504250376823)
        XCTAssertEqual(run.kind, .run)
        XCTAssertEqual(run.distanceMeters, 8046.7, accuracy: 0.01)
        XCTAssertEqual(run.movingSeconds, 2520)
        XCTAssertEqual(run.averageHeartRate, 140.3)
        XCTAssertEqual(run.maxHeartRate, 178)
        XCTAssertEqual(run.start, ISO8601DateFormatter().date(from: "2026-12-20T15:02:11Z"))
        XCTAssertEqual(run.end.timeIntervalSince(run.start), 2700)
        XCTAssertEqual(run.paceSecondsPerKm!, 2520 / 8.0467, accuracy: 0.01)
        XCTAssertNotNil(run.summaryPolyline)
        let ride = list[1]
        XCTAssertEqual(ride.kind, .ride)
        XCTAssertNil(ride.averageHeartRate)
        XCTAssertNil(ride.summaryPolyline)
        XCTAssertNil(ride.paceSecondsPerKm)
        XCTAssertThrowsError(try StravaAPI.activities(from: #"{"message":"Authorization Error"}"#.data(using: .utf8)!))
    }

    func testKinds() {
        XCTAssertEqual(StravaKind(sportType: "Run"), .run)
        XCTAssertEqual(StravaKind(sportType: "VirtualRun"), .run)
        XCTAssertEqual(StravaKind(sportType: "Walk"), .walk)
        XCTAssertEqual(StravaKind(sportType: "Hike"), .hike)
        XCTAssertEqual(StravaKind(sportType: "GravelRide"), .ride)
        XCTAssertEqual(StravaKind(sportType: "Soccer"), .other)
    }

    func testPolylineDecode() {
        // The example of the encoded polyline format.
        let p = StravaAPI.decodePolyline("_p~iF~ps|U_ulLnnqC_mqNvxq`@")
        XCTAssertEqual(p.count, 3)
        XCTAssertEqual(p[0].latitude, 38.5, accuracy: 1e-6)
        XCTAssertEqual(p[0].longitude, -120.2, accuracy: 1e-6)
        XCTAssertEqual(p[1].latitude, 40.7, accuracy: 1e-6)
        XCTAssertEqual(p[1].longitude, -120.95, accuracy: 1e-6)
        XCTAssertEqual(p[2].latitude, 43.252, accuracy: 1e-6)
        XCTAssertEqual(p[2].longitude, -126.453, accuracy: 1e-6)
        XCTAssertTrue(StravaAPI.decodePolyline("").isEmpty)
        XCTAssertEqual(StravaAPI.decodePolyline("_p~iF~ps|U_ul").count, 1, "a cut line gives the full points only")
    }

    func testStreamsRequest() {
        let r = StravaAPI.streamsRequest(accessToken: "a1", activityID: 77)
        XCTAssertEqual(r.url?.path, "/api/v3/activities/77/streams")
        let q = query(r.url!)
        XCTAssertEqual(q["keys"], "latlng,time,heartrate,altitude")
        XCTAssertEqual(q["key_by_type"], "true")
        XCTAssertEqual(r.value(forHTTPHeaderField: "Authorization"), "Bearer a1")
    }

    func testSamplesFromBothAnswerShapes() throws {
        let list = """
        [{"type":"latlng","data":[[50.1,-30.1],[50.1001,-30.1002],[50.1002,-30.1004]],"series_type":"distance","original_size":3,"resolution":"high"},
         {"type":"time","data":[0,5,11]},
         {"type":"heartrate","data":[120,131]},
         {"type":"altitude","data":[10.5,10.9,11.2]}]
        """.data(using: .utf8)!
        let keyed = """
        {"latlng":{"data":[[50.1,-30.1],[50.1001,-30.1002],[50.1002,-30.1004]],"series_type":"distance"},
         "time":{"data":[0,5,11]},"heartrate":{"data":[120,131]},"altitude":{"data":[10.5,10.9,11.2]}}
        """.data(using: .utf8)!
        for data in [list, keyed] {
            let s = try StravaAPI.samples(from: data)
            XCTAssertEqual(s.count, 3)
            XCTAssertEqual(s[1], StravaSample(seconds: 5, latitude: 50.1001, longitude: -30.1002, altitude: 10.9, heartRate: 131))
            XCTAssertNil(s[2].heartRate, "a short heart rate list does not stop the import")
            XCTAssertEqual(s[2].seconds, 11)
        }
        XCTAssertTrue(try StravaAPI.samples(from: #"[{"type":"time","data":[0,1]}]"#.data(using: .utf8)!).isEmpty)
        XCTAssertThrowsError(try StravaAPI.samples(from: "not json".data(using: .utf8)!))
    }

    func testHTTPCheckAndRateLimit() {
        XCTAssertNoThrow(try StravaAPI.check(status: 200, body: Data()))
        XCTAssertThrowsError(try StravaAPI.check(status: 429, body: Data())) { XCTAssertEqual($0 as? StravaError, .rateLimited) }
        XCTAssertThrowsError(try StravaAPI.check(status: 401, body: "Authorization Error".data(using: .utf8)!)) {
            XCTAssertEqual($0 as? StravaError, .http(401, "Authorization Error"))
        }
        let r = StravaAPI.rateLimit(limit: "100,1000", usage: "97, 310")
        XCTAssertEqual(r, StravaRateLimit(limit15Min: 100, limitDay: 1000, used15Min: 97, usedDay: 310))
        XCTAssertTrue(r!.isClose)
        XCTAssertFalse(StravaAPI.rateLimit(limit: "100,1000", usage: "10,310")!.isClose)
        XCTAssertNil(StravaAPI.rateLimit(limit: nil, usage: "1,2"))
    }

    func testSameWorkoutIsShownOneTime() {
        let t0 = Date(timeIntervalSince1970: 1_800_000_000)
        func activity(_ id: Int64, start: TimeInterval, seconds: Double) -> StravaActivity {
            StravaActivity(id: id, name: "Run", sportType: "Run", start: t0.addingTimeInterval(start), distanceMeters: 5000,
                           movingSeconds: seconds, elapsedSeconds: seconds, elevationGainMeters: 0)
        }
        let a = activity(1, start: 0, seconds: 1800)
        XCTAssertTrue(StravaAPI.isSameWorkout(a, healthStart: t0.addingTimeInterval(20), healthEnd: t0.addingTimeInterval(1790)))
        XCTAssertFalse(StravaAPI.isSameWorkout(a, healthStart: t0.addingTimeInterval(1700), healthEnd: t0.addingTimeInterval(3500)),
                       "a workout that starts when the run ends is a different workout")
        XCTAssertFalse(StravaAPI.isSameWorkout(a, healthStart: t0.addingTimeInterval(7200), healthEnd: t0.addingTimeInterval(9000)))
        XCTAssertFalse(StravaAPI.isSameWorkout(a, healthStart: t0.addingTimeInterval(-40_000), healthEnd: t0.addingTimeInterval(55_000)),
                       "a game that was left running for a day does not hide a run")
        XCTAssertTrue(StravaAPI.isSameWorkout(a, healthStart: t0.addingTimeInterval(-2700), healthEnd: t0.addingTimeInterval(1800)),
                      "a 30 min Strava part of a 75 min watch workout is the same event")
        let later = activity(2, start: 86_400, seconds: 1200)
        let left = StravaAPI.notInHealth([a, later], health: [(start: t0, end: t0.addingTimeInterval(1800))])
        XCTAssertEqual(left.map(\.id), [2])
    }

    /// The example answer of the app's simulator test.
    func testExampleOfTheApp() throws {
        let start = ISO8601DateFormatter().string(from: Date().addingTimeInterval(-26 * 3600))
        let json = #"[{"id":1,"name":"Example run","sport_type":"Run","start_date":"\#(start)","distance":5020.5,"moving_time":1560,"elapsed_time":1600,"total_elevation_gain":31,"has_heartrate":true,"average_heartrate":152,"max_heartrate":171,"map":{"summary_polyline":"_p~iF~ps|U_ulLnnqC_mqNvxq`@"}}]"#
        XCTAssertEqual(try StravaAPI.activities(from: Data(json.utf8)).count, 1)
    }
}
