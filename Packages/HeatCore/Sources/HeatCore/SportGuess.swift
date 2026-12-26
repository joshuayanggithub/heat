import Foundation

/// The sport of a game started with plain "Start" (no sport chosen), guessed from the GPS track alone.
/// Places the user confirmed before win over this guess (that memory lives in the iPhone app).
public struct SportGuess: Equatable, Sendable {
    /// Workout metadata (Bool true) on games started with plain Start; their Health type is "Other".
    public static let metadataKey = "HeatAutoSport"
    public enum Basis: String, Equatable, Sendable {
        /// The area covered fits one sport's court or field.
        case areaSize
        /// Too few good fixes: indoors, or GPS was off. Nothing to guess from.
        case noGPS
    }
    /// nil when there is no GPS to guess from (indoors).
    public var sport: Sport?
    public var basis: Basis
    /// Size of the area covered (central 96% of moving time), metres.
    public var length: Double
    public var width: Double
    /// Short reason for the game page, e.g. "you covered about 12 × 8 m".
    public var reason: String {
        switch basis {
        case .noGPS: return "no usable GPS (indoors?)"
        case .areaSize: return "you covered about \(Int(length.rounded())) × \(Int(width.rounded())) m"
        }
    }

    // Limits are on the measured rectangle (central 96% of moving time). It is smaller than the court, because
    // players seldom reach the lines: in simulation a 9 × 7 m half pickleball court measures about 7 × 7 m,
    // a 15 × 14 m half basketball court about 11 × 11 m, a full basketball court about 21 × 12 m.
    /// Pickleball: one half court, or both halves after a side change (about 11 × 7 m measured).
    public static let pickleballMaxLength = 14.0
    public static let pickleballMaxArea = 90.0
    /// Soccer: even small-sided games measure 32 m or more; a full basketball court measures about 21 m.
    public static let soccerMinLength = 32.0
    /// Longer than any field: a run.
    public static let runMinLength = 140.0

    public static func guess(_ fixes: [Fix]) -> SportGuess {
        guard let first = fixes.min(by: { $0.t < $1.t }) else { return SportGuess(sport: nil, basis: .noGPS, length: 0, width: 0) }
        let frame = LocalFrame(lat0: first.lat, lon0: first.lon)
        let cleaned = Track.clean(fixes, frame: frame)
        guard cleaned.count >= 30 else { return SportGuess(sport: nil, basis: .noGPS, length: 0, width: 0) }
        let rect = FieldDetect.playRect(Track.smooth(cleaned))
        let sport: Sport
        if rect.length >= runMinLength { sport = .run }
        else if rect.length >= soccerMinLength { sport = .soccer }
        else if rect.length <= pickleballMaxLength && rect.area <= pickleballMaxArea { sport = .pickleball }
        else { sport = .basketball }
        return SportGuess(sport: sport, basis: .areaSize, length: rect.length, width: rect.width)
    }
}
