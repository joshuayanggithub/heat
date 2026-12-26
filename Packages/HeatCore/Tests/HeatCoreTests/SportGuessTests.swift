import XCTest
@testable import HeatCore

/// Plain "Start" games: the sport is guessed from the size of the area covered.
final class SportGuessTests: XCTestCase {
    let lat0 = 50.0, lon0 = -30.0

    /// Random walk inside a w × h box (field coordinates), 1 Hz, with GPS noise of `noise` m.
    func box(_ w: Double, _ h: Double, minutes: Double = 20, speed: Double = 2.5, noise: Double = 2.5,
             angle: Double = 0.6, accuracy: Double = 4, seed: UInt64 = 7) -> [Fix] {
        var g = SeededRNG(seed)
        let frame = LocalFrame(lat0: lat0, lon0: lon0)
        let field = Field(center: XY(0, 0), angle: angle, length: 1, width: 1)
        var p = XY(0, 0), target = XY(0, 0), out: [Fix] = []
        for t in 0..<Int(minutes * 60) {
            if hypot(target.x - p.x, target.y - p.y) < speed {
                target = XY(Double.random(in: -w / 2...w / 2, using: &g), Double.random(in: -h / 2...h / 2, using: &g))
            }
            let d = hypot(target.x - p.x, target.y - p.y)
            if d > 0 { p = XY(p.x + (target.x - p.x) / d * speed, p.y + (target.y - p.y) / d * speed) }
            let q = field.fromField(XY(p.x + Double.random(in: -noise...noise, using: &g),
                                       p.y + Double.random(in: -noise...noise, using: &g)))
            let ll = frame.unproject(q)
            out.append(Fix(t: Double(t), lat: ll.lat, lon: ll.lon, accuracy: accuracy, speed: speed))
        }
        return out
    }

    func testPickleballHalfCourt() {
        // one side of the net plus behind the baseline: 7 × 9 m
        let g = SportGuess.guess(box(9, 7, speed: 1.5))
        XCTAssertEqual(g.sport, .pickleball, g.reason)
    }

    func testBasketballHalfCourt() {
        XCTAssertEqual(SportGuess.guess(box(15, 14, speed: 3)).sport, .basketball)
    }

    func testBasketballFullCourt() {
        XCTAssertEqual(SportGuess.guess(box(28, 15, speed: 3.5)).sport, .basketball)
    }

    func testSoccerSmallSided() {
        XCTAssertEqual(SportGuess.guess(box(50, 30, speed: 3.5)).sport, .soccer)
    }

    func testSoccerFullField() {
        XCTAssertEqual(SportGuess.guess(box(100, 64, speed: 4)).sport, .soccer)
    }

    func testRunLoop() {
        XCTAssertEqual(SportGuess.guess(box(400, 200, speed: 3.5)).sport, .run)
    }

    func testIndoorsNoGuess() {
        // indoors: every fix is worse than the 20 m gate
        let g = SportGuess.guess(box(28, 15, accuracy: 40))
        XCTAssertNil(g.sport)
        XCTAssertEqual(g.basis, .noGPS)
        XCTAssertNil(SportGuess.guess([]).sport)
    }

    func testStableOverSeeds() {
        for seed in 1...8 as ClosedRange<UInt64> {
            XCTAssertEqual(SportGuess.guess(box(9, 7, speed: 1.5, seed: seed)).sport, .pickleball, "seed \(seed)")
            XCTAssertEqual(SportGuess.guess(box(15, 14, speed: 3, seed: seed)).sport, .basketball, "seed \(seed)")
        }
    }
}

struct SeededRNG: RandomNumberGenerator {
    var s: UInt64
    init(_ seed: UInt64) { s = seed &* 0x9E3779B97F4A7C15 | 1 }
    mutating func next() -> UInt64 { s ^= s << 13; s ^= s >> 7; s ^= s << 17; return s }
}

extension SportGuessTests {
    func testPickleballBothHalves() {
        // a side change: the whole 14 × 7 m court
        XCTAssertEqual(SportGuess.guess(box(14, 7, speed: 1.5)).sport, .pickleball)
    }
}
