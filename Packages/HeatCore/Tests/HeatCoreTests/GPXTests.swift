import XCTest
@testable import HeatCore

final class GPXTests: XCTestCase {
    let zone = TimeZone(identifier: "America/Los_Angeles")!
    let t0 = ISO8601DateFormatter().date(from: "2026-12-20T07:30:00Z")!     // 23:30 on 19 Dec in Los Angeles

    func route() -> WorkoutRoute {
        let t = t0.timeIntervalSince1970
        return WorkoutRoute(id: "3F2C93DC-0000", title: "Soccer · 5 < 11 & \"A\"", source: "Heat", start: t0, end: t0.addingTimeInterval(1200), meters: 1234.5, segments: [
            [RoutePoint(t: t + 60, lat: 50.5, lon: -30.5)], [],
            [RoutePoint(t: t + 1.25, lat: 50.12345678, lon: -29.87654321, altitude: 12.5, hAcc: 4, vAcc: 3, speed: 1.5, course: 0),
             RoutePoint(t: t, lat: -0.00000001, lon: 179.99999999, altitude: 99, hAcc: 5)]])
    }

    /// Reads the file back with an XML parser, as the other program will do.
    final class Reader: NSObject, XMLParserDelegate {
        var points: [[String: String]] = [], segments = 0, name = "", tag = ""
        func parser(_ p: XMLParser, didStartElement e: String, namespaceURI: String?, qualifiedName q: String?, attributes a: [String: String]) {
            tag = e
            if e == "trkpt" { points.append(a) } else if e == "trkseg" { segments += 1 }
        }
        func parser(_ p: XMLParser, didEndElement e: String, namespaceURI: String?, qualifiedName q: String?) { tag = "" }
        func parser(_ p: XMLParser, foundCharacters s: String) {
            if tag == "name" { name += s } else if !tag.isEmpty, !points.isEmpty { points[points.count - 1][tag, default: ""] += s }
        }
    }

    func testAFileReadsBackWithEachPoint() throws {
        let r = Reader(), p = XMLParser(data: Data(GPX.text(route()).utf8)); p.delegate = r
        XCTAssertTrue(p.parse(), "\(String(describing: p.parserError))")
        XCTAssertEqual(r.name, "Soccer · 5 < 11 & \"A\"")
        XCTAssertEqual(r.segments, 2, "an empty route makes no segment"); XCTAssertEqual(r.points.count, 3)
        XCTAssertEqual(r.points.map { $0["time"] }, ["2026-12-20T07:30:00.000Z", "2026-12-20T07:30:01.250Z", "2026-12-20T07:31:00.000Z"], "in the order of time")
        XCTAssertEqual(r.points[1]["lat"], "50.12345678"); XCTAssertEqual(r.points[1]["lon"], "-29.87654321")
        XCTAssertEqual(r.points[1]["ele"], "12.50"); XCTAssertEqual(r.points[1]["heat:hAcc"], "4.00")
        XCTAssertEqual(r.points[1]["heat:speed"], "1.500"); XCTAssertEqual(r.points[1]["heat:course"], "0.0", "north is a course")
        XCTAssertNil(r.points[0]["ele"], "an altitude with no accuracy is not valid"); XCTAssertNil(r.points[0]["heat:speed"])
    }

    func testTheIndexHasEachWorkout() {
        let indoor = WorkoutRoute(id: "B", title: "Strength", source: "Watch", start: t0, end: t0.addingTimeInterval(90), error: "Not readable")
        let lines = GPX.index([route(), indoor], zone: zone).split(separator: "\n").map(String.init)
        XCTAssertEqual(GPX.fileName(route(), zone: zone), "2026-12-19_2330_soccer-5-11-a_3f2c93dc.gpx")
        XCTAssertEqual(lines.count, 3)
        XCTAssertTrue(lines[1].hasPrefix("2026-12-19_2330_soccer-5-11-a_3f2c93dc.gpx,") && lines[1].contains(",20,1.234,2,3,Heat,3F2C93DC-0000,") || lines[1].contains(",20,1.235,2,3,Heat,"), lines[1])
        XCTAssertEqual(lines[2], ",Strength,2026-12-19T23:30:00-08:00,2026-12-19T23:31:30-08:00,1.5,,0,0,Watch,B,Not readable")
    }
}
