import Foundation

/// The sports Heat records. Each has a playing area, a heatmap cell size and a sprint speed.
public enum Sport: String, CaseIterable, Codable, Sendable, Identifiable {
    case pickleball, basketball, soccer, run

    public var id: String { rawValue }

    public var title: String {
        switch self {
        case .pickleball: return "Pickleball"
        case .basketball: return "Basketball"
        case .soccer: return "Soccer"
        case .run: return "Run"
        }
    }

    public var symbol: String {
        switch self {
        case .pickleball: return "figure.pickleball"
        case .basketball: return "figure.basketball"
        case .soccer: return "figure.indoor.soccer"
        case .run: return "figure.run"
        }
    }

    /// Lines of the playing area (length along the long axis, width across), metres.
    /// Soccer has no fixed size here: pickup fields differ, so `Field.fit` sizes it from the data.
    public var templateSize: (length: Double, width: Double)? {
        switch self {
        case .pickleball: return (13.41, 6.10)
        case .basketball: return (28.0, 15.0)       // FIBA; NBA is 28.65 × 15.24
        case .soccer, .run: return nil
        }
    }

    /// Smallest soccer field drawn (small-sided games), metres.
    static let soccerMinimum = (length: 40.0, width: 25.0)

    /// Heatmap cell, metres. GPS error is 3–5 m, so cells smaller than about 1 m only look sharper.
    public var cellSize: Double {
        switch self {
        case .pickleball: return 0.75
        case .basketball: return 1.0
        case .soccer, .run: return 2.0
        }
    }

    /// Heat blur radius in cells: at least 2.5 m, because watch GPS is off by 3–8 m. On a small court a
    /// sharper blur would draw hot spots more exact than the data (and outside the lines).
    public var blurCells: Double { max(1.5, 2.5 / cellSize) }

    /// A sprint is at least this fast, m/s. Small courts have short bursts, not sprints.
    public var sprintSpeed: Double {
        switch self {
        case .pickleball: return 3.5
        case .basketball: return 4.5
        case .soccer: return 5.5      // about 20 km/h
        case .run: return 6.0
        }
    }

    /// A "run" (not a sprint) is sustained movement at or above this speed, m/s; nil = no runs for this sport.
    public var runSpeed: Double? {
        switch self {
        case .pickleball: return nil
        case .basketball: return 3.5
        case .soccer: return 3.5
        case .run: return nil          // the whole session is running; laps matter instead
        }
    }

    /// A run counts as a "long run" from this distance, metres.
    public var longRunDistance: Double {
        switch self {
        case .basketball: return 15
        default: return 30
        }
    }

    /// Speed zone limits (walk < a ≤ jog < b ≤ run < c ≤ sprint), m/s.
    public var zoneLimits: (Double, Double, Double) {
        switch self {
        case .pickleball: return (1.0, 2.0, 3.5)
        case .basketball: return (1.5, 3.0, 4.5)
        case .soccer: return (2.0, 4.0, 5.5)
        case .run: return (2.0, 3.0, 4.5)
        }
    }
}

/// How the game was played, chosen on the watch at the start (optional). Saved in the workout's metadata.
public enum GameFormat: String, CaseIterable, Codable, Sendable, Identifiable {
    case singles, doubles, fullCourt, halfCourt, fullField, smallSided

    public static let metadataKey = "HeatFormat"
    public var id: String { rawValue }

    public var title: String {
        switch self {
        case .singles: return "Singles"
        case .doubles: return "Doubles"
        case .fullCourt: return "Full court"
        case .halfCourt: return "Half court"
        case .fullField: return "Full field"
        case .smallSided: return "Small-sided"
        }
    }

    /// The choices for a sport; the first is the default. A run has none.
    public static func options(for sport: Sport) -> [GameFormat] {
        switch sport {
        case .pickleball: return [.doubles, .singles]
        case .basketball: return [.fullCourt, .halfCourt]
        case .soccer: return [.fullField, .smallSided]
        case .run: return []
        }
    }
}
