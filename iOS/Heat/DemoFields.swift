#if DEBUG
import Foundation
import HeatCore

/// Real field outlines (OpenStreetMap contributors, ODbL) for the Debug-only demo games:
/// Hackney Marshes in London, and public courts in Chicago.
enum DemoFields {
    static let pitches: [Pitch] = [
        Pitch(id: "294260274", sports: ["soccer"], name: nil, outline: [(51.5543662, -0.0278926), (51.5537527, -0.0277653), (51.5538794, -0.0261855), (51.5544929, -0.0263128), (51.5543662, -0.0278926)]),
        Pitch(id: "97433562", sports: ["soccer"], name: nil, outline: [(51.5537238, -0.0271242), (51.5527577, -0.0269151), (51.5528421, -0.0259061), (51.5538082, -0.0261151), (51.5537238, -0.0271242)]),
        Pitch(id: "294260268", sports: ["soccer"], name: nil, outline: [(51.5552012, -0.0266174), (51.5554996, -0.027244), (51.5548238, -0.0280766), (51.5545254, -0.02745), (51.5552012, -0.0266174)]),
        Pitch(id: "97432058", sports: ["soccer"], name: nil, outline: [(51.5551644, -0.0287794), (51.5548641, -0.0281496), (51.5555422, -0.0273135), (51.5558424, -0.0279433), (51.5551644, -0.0287794)]),
        Pitch(id: "1204807770", sports: ["basketball"], name: nil, outline: [(41.9022454, -87.6384078), (41.9022488, -87.6382243), (41.9024791, -87.638233), (41.9024766, -87.6384159), (41.9022454, -87.6384078)]),
        Pitch(id: "1204807769", sports: ["basketball"], name: nil, outline: [(41.9022427, -87.6386214), (41.9022461, -87.638438), (41.9024764, -87.6384467), (41.9024739, -87.6386295), (41.9022427, -87.6386214)]),
        Pitch(id: "1204807771", sports: ["basketball"], name: nil, outline: [(41.9022484, -87.6381941), (41.9022518, -87.6380107), (41.9024821, -87.6380194), (41.9024796, -87.6382022), (41.9022484, -87.6381941)]),
        Pitch(id: "1490354744", sports: ["pickleball"], name: nil, outline: [(41.8715027, -87.6212307), (41.8713836, -87.621228), (41.8713827, -87.6212998), (41.8715018, -87.6213026), (41.8715027, -87.6212307)]),
        Pitch(id: "1490354743", sports: ["pickleball"], name: nil, outline: [(41.8715027, -87.6210859), (41.8713836, -87.6210832), (41.8713827, -87.6211551), (41.8715018, -87.6211578), (41.8715027, -87.6210859)]),
        Pitch(id: "1490354745", sports: ["pickleball"], name: nil, outline: [(41.8715001, -87.6213498), (41.871381, -87.621347), (41.8713801, -87.6214189), (41.8714992, -87.6214217), (41.8715001, -87.6213498)]),
    ]
    static func pitch(_ id: String) -> Pitch { pitches.first { $0.id == id }! }

    /// `-osm-local`: the field lookup answers from these outlines instead of the network (UI tests).
    static var useLocal: Bool { ProcessInfo.processInfo.arguments.contains("-osm-local") }
}
#endif
