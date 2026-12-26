import CoreLocation
import Foundation
import HeatCore

/// How Heat knows a game's sport.
enum SportBasis: String, Codable {
    /// Chosen on the watch at the start.
    case chosen
    /// The user changed it on the iPhone.
    case corrected
    /// Plain Start at a place where the user confirmed a sport before.
    case place
    /// Plain Start, guessed from the size of the area covered.
    case guessed
    /// Plain Start with no usable GPS (indoors): the user must choose.
    case unknown
}

/// The phone's memory of sports: corrections per game, the guess per game, and places with a confirmed sport.
/// Kept in UserDefaults on the phone only.
enum SportMemory {
    private static let d = UserDefaults.standard
    private static let perGameKey = "sport.perGame"     // [workout UUID: "sport|basis|reason"]
    private static let placesKey = "sport.places"       // [[lat, lon, sport]]
    /// A game whose first good fix is within this many metres of a confirmed place gets that place's sport.
    static let placeRadius = 120.0

    /// Debug: forget all answers and guesses (UI tests start clean).
    static func reset() { d.removeObject(forKey: perGameKey); d.removeObject(forKey: placesKey) }

    struct Entry { var sport: Sport?; var basis: SportBasis; var reason: String? }

    static func entry(_ id: UUID) -> Entry? {
        guard let raw = (d.dictionary(forKey: perGameKey) as? [String: String])?[id.uuidString] else { return nil }
        let parts = raw.split(separator: "|", maxSplits: 2, omittingEmptySubsequences: false).map(String.init)
        guard parts.count >= 2, let basis = SportBasis(rawValue: parts[1]) else { return nil }
        return Entry(sport: Sport(rawValue: parts[0]), basis: basis, reason: parts.count > 2 && !parts[2].isEmpty ? parts[2] : nil)
    }

    static func set(_ id: UUID, _ e: Entry) {
        var all = (d.dictionary(forKey: perGameKey) as? [String: String]) ?? [:]
        all[id.uuidString] = "\(e.sport?.rawValue ?? "")|\(e.basis.rawValue)|\(e.reason ?? "")"
        d.set(all, forKey: perGameKey)
    }

    /// The user set the sport: keep it for this game and remember the place (when there is GPS).
    static func correct(_ id: UUID, sport: Sport, at place: (lat: Double, lon: Double)?) {
        set(id, Entry(sport: sport, basis: .corrected, reason: place == nil ? nil : "place"))
        guard let place else { return }
        var places = (d.array(forKey: placesKey) as? [[String]]) ?? []
        // one sport per place: a new answer replaces the old one nearby
        places.removeAll { p in
            guard p.count == 3, let la = Double(p[0]), let lo = Double(p[1]) else { return true }
            return distance(la, lo, place.lat, place.lon) <= placeRadius
        }
        places.append([String(place.lat), String(place.lon), sport.rawValue])
        d.set(places, forKey: placesKey)
    }

    /// The sport confirmed at a place near this point, if any.
    static func sport(near lat: Double, _ lon: Double) -> Sport? {
        let places = (d.array(forKey: placesKey) as? [[String]]) ?? []
        return places.compactMap { p -> (Double, Sport)? in
            guard p.count == 3, let la = Double(p[0]), let lo = Double(p[1]), let s = Sport(rawValue: p[2]) else { return nil }
            return (distance(la, lo, lat, lon), s)
        }
        .filter { $0.0 <= placeRadius }.min { $0.0 < $1.0 }?.1
    }

    /// Resolve a plain-Start game from its GPS fixes: a confirmed place first, else the size guess.
    static func resolve(_ id: UUID, fixes: [Fix]) -> Entry {
        if let e = entry(id), e.basis == .corrected { return e }
        let good = fixes.filter { $0.accuracy >= 0 && $0.accuracy <= Track.maxAccuracy }
        let g = SportGuess.guess(fixes)
        if g.sport != nil, let c = center(good), let s = sport(near: c.lat, c.lon) {
            let e = Entry(sport: s, basis: .place, reason: "you played \(s.title.lowercased()) here before")
            set(id, e); return e
        }
        let e = Entry(sport: g.sport, basis: g.sport == nil ? .unknown : .guessed, reason: g.reason)
        set(id, e); return e
    }

    /// Middle of the good fixes (median latitude and longitude, so a walk to the car does not move it much).
    static func center(_ fixes: [Fix]) -> (lat: Double, lon: Double)? {
        guard !fixes.isEmpty else { return nil }
        let la = fixes.map(\.lat).sorted(), lo = fixes.map(\.lon).sorted()
        return (la[la.count / 2], lo[lo.count / 2])
    }

    static func distance(_ a: Double, _ b: Double, _ c: Double, _ e: Double) -> Double {
        CLLocation(latitude: a, longitude: b).distance(from: CLLocation(latitude: c, longitude: e))
    }
}
