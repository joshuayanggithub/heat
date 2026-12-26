import Foundation
import HeatCore

/// Finds mapped playing areas (OpenStreetMap `leisure=pitch`) near a game. This is the only network use in Heat,
/// and it runs only when the user taps the button for a game: the request contains the game's place (a point and a 400 m radius),
/// nothing else. Answers are cached on the phone per place, so a field is asked for once.
enum FieldFinder {
    /// Cache key: the place rounded to about 100 m.
    static func key(_ lat: Double, _ lon: Double) -> String { String(format: "%.3f,%.3f", lat, lon) }

    static var cacheDir: URL {
        let d = FileManager.default.urls(for: .cachesDirectory, in: .userDomainMask)[0].appendingPathComponent("pitches")
        try? FileManager.default.createDirectory(at: d, withIntermediateDirectories: true)
        return d
    }

    static func cached(_ lat: Double, _ lon: Double) -> [Pitch]? {
        guard let data = try? Data(contentsOf: cacheDir.appendingPathComponent(key(lat, lon) + ".json")) else { return nil }
        return try? parse(data)
    }

    /// Public Overpass servers, tried in order. The main one is often at capacity (it answers 429 or 502 then).
    /// A server that answers 200 with an HTML error (database down) also moves on to the next one.
    static let servers = ["https://overpass-api.de/api/interpreter", "https://overpass.kumi.systems/api/interpreter",
                          "https://overpass.private.coffee/api/interpreter"]

    enum LookupError: LocalizedError {
        case busy, offline
        var errorDescription: String? {
            switch self {
            case .busy: "The OpenStreetMap servers are busy. Try again in a minute."
            case .offline: "No internet connection. Try again when online."
            }
        }
    }

    static func find(lat: Double, lon: Double) async throws -> [Pitch] {
        if let c = cached(lat, lon) { return c }
        #if DEBUG
        if DemoFields.useLocal {
            let near = DemoFields.pitches.filter { p in
                p.outline.contains { hypot(($0.lat - lat) * 111_000, ($0.lon - lon) * 85_000) < 400 } }
            let json = try JSONSerialization.data(withJSONObject: ["elements": near.map { p in
                ["id": Int(p.id) ?? 0, "tags": ["leisure": "pitch", "sport": p.sports.joined(separator: ";")],
                 "geometry": p.outline.map { ["lat": $0.lat, "lon": $0.lon] }] }])
            try? json.write(to: cacheDir.appendingPathComponent(key(lat, lon) + ".json"))
            return try parse(json)
        }
        #endif
        let query = "[out:json][timeout:12];way[\"leisure\"=\"pitch\"](around:400,\(lat),\(lon));out geom tags;"
        let body = "data=\(query.addingPercentEncoding(withAllowedCharacters: .alphanumerics) ?? "")".data(using: .utf8)
        // Overpass gets 20 s in all (one try at most 10 s); then the main OpenStreetMap API
        let deadline = Date().addingTimeInterval(20)
        // the main server gets 3 tries (waits 1, 2 s, as Overpass asks); the others 1 each
        overpass: for (n, server) in servers.enumerated() {
            for attempt in 0..<(n == 0 ? 3 : 1) {
                if attempt > 0 { try await Task.sleep(for: .seconds(Double(1 << (attempt - 1)))) }
                guard Date() < deadline else { break overpass }
                var req = URLRequest(url: URL(string: server)!)
                req.httpMethod = "POST"
                req.setValue("Heat/0.1 (personal sports app)", forHTTPHeaderField: "User-Agent")
                req.setValue("application/x-www-form-urlencoded", forHTTPHeaderField: "Content-Type")
                req.httpBody = body
                req.timeoutInterval = min(10, max(1, deadline.timeIntervalSinceNow))
                let data: Data, resp: URLResponse
                do { (data, resp) = try await URLSession.shared.data(for: req) }
                catch let e as URLError where e.code == .notConnectedToInternet { throw LookupError.offline }
                catch { if (error as? URLError)?.code == .notConnectedToInternet { throw LookupError.offline }; continue }
                let code = (resp as? HTTPURLResponse)?.statusCode ?? 0
                if code == 200, let pitches = try? parse(data) {
                    try? data.write(to: cacheDir.appendingPathComponent(key(lat, lon) + ".json"))
                    return pitches
                }
                if code != 429 && code < 500 { break }          // a real refusal: next server
            }
        }
        // last: the main OpenStreetMap API (all map data in a ~800 m box; one request, light use)
        if let pitches = try? await osmMap(lat: lat, lon: lon) {
            return pitches
        }
        throw LookupError.busy
    }

    /// Pitches from api.openstreetmap.org/api/0.6/map: closed ways tagged leisure=pitch, within 400 m.
    static func osmMap(lat: Double, lon: Double) async throws -> [Pitch] {
        let dLat = 400 / 111_000.0, dLon = 400 / (111_000.0 * cos(lat * .pi / 180))
        let bbox = String(format: "%.5f,%.5f,%.5f,%.5f", lon - dLon, lat - dLat, lon + dLon, lat + dLat)
        var req = URLRequest(url: URL(string: "https://api.openstreetmap.org/api/0.6/map?bbox=\(bbox)")!)
        req.setValue("Heat/0.1 (personal sports app)", forHTTPHeaderField: "User-Agent")
        req.timeoutInterval = 20
        let (data, resp) = try await URLSession.shared.data(for: req)
        guard (resp as? HTTPURLResponse)?.statusCode == 200 else { throw LookupError.busy }
        let reader = OSMXMLPitches()
        let parser = XMLParser(data: data)
        parser.delegate = reader
        guard parser.parse() else { throw LookupError.busy }
        // store in the Overpass JSON form, so the cache reads one format
        let json = try JSONSerialization.data(withJSONObject: ["elements": reader.pitches.map { p in
            ["id": Int(p.id) ?? 0, "tags": ["leisure": "pitch", "sport": p.sports.joined(separator: ";"),
                                           "name": p.name ?? ""].filter { !$0.value.isEmpty },
             "geometry": p.outline.map { ["lat": $0.lat, "lon": $0.lon] }] }])
        try? json.write(to: cacheDir.appendingPathComponent(key(lat, lon) + ".json"))
        return try parse(json)
    }

    static func parse(_ data: Data) throws -> [Pitch] {
        guard let root = try JSONSerialization.jsonObject(with: data) as? [String: Any],
              let els = root["elements"] as? [[String: Any]] else { return [] }
        return els.compactMap { e in
            guard let geom = e["geometry"] as? [[String: Double]], geom.count >= 3 else { return nil }
            let tags = e["tags"] as? [String: String] ?? [:]
            return Pitch(id: "\(e["id"] ?? "")",
                         sports: (tags["sport"] ?? "").split(separator: ";").map { String($0) },
                         name: tags["name"],
                         outline: geom.compactMap { g in g["lat"].flatMap { la in g["lon"].map { (la, $0) } } })
        }
    }
}

/// Reads OSM XML: nodes, then ways with their node references and tags; keeps closed leisure=pitch ways.
final class OSMXMLPitches: NSObject, XMLParserDelegate {
    private var nodes: [String: (lat: Double, lon: Double)] = [:]
    private var wayId: String?
    private var refs: [String] = []
    private var tags: [String: String] = [:]
    private(set) var pitches: [Pitch] = []

    func parser(_ parser: XMLParser, didStartElement name: String, namespaceURI: String?, qualifiedName: String?,
                attributes a: [String: String] = [:]) {
        switch name {
        case "node":
            if let id = a["id"], let la = a["lat"].flatMap(Double.init), let lo = a["lon"].flatMap(Double.init) { nodes[id] = (la, lo) }
        case "way": wayId = a["id"]; refs = []; tags = [:]
        case "nd": if wayId != nil, let r = a["ref"] { refs.append(r) }
        case "tag": if wayId != nil, let k = a["k"], let v = a["v"] { tags[k] = v }
        default: break
        }
    }

    func parser(_ parser: XMLParser, didEndElement name: String, namespaceURI: String?, qualifiedName: String?) {
        guard name == "way", let id = wayId else { return }
        defer { wayId = nil }
        guard tags["leisure"] == "pitch", refs.count >= 4, refs.first == refs.last else { return }
        let outline = refs.dropLast().compactMap { nodes[$0] }
        guard outline.count >= 3 else { return }
        pitches.append(Pitch(id: id, sports: (tags["sport"] ?? "").split(separator: ";").map(String.init),
                             name: tags["name"], outline: outline))
    }
}
