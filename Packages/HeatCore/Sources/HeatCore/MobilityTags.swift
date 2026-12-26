import Foundation

/// What the app says at the GOATA moves.
public enum GoataNote {
    public static let text = "GOATA (Greatest Of All Time Actions) is a coaching style by Gary Scheffler, José Boesch and Ricky Stanzi. No study has tested it, so do not use it as injury prevention or treatment. Its own drill library is not public: most of these moves come from coaches who teach it. The steps or doses of the crawl, the hinge, the split squat and the heel-out sit come only from an anonymous forum guide. Heat uses forms that are easier for the knee."
    public static let sources = ["https://www.goatamovement.com/", "https://www.gomotionapp.com/canbyst/UserFiles/Image/QuickUpload/belleville-beast-dryland-foundations_086696.pdf",
        "https://www.melgaardtraining.com/post/goata-video-program-and-progression-from-child-rockers-to-standing", "https://mitchellholistichealth.com/move-pain-free-with-goata/",
        "https://arcapp.co/blog/how-to-walk-like-a-goata", "https://adityapomalapally.substack.com/p/goata-vs-woata-part-2-movement-actually"]
}

/// The movement or purpose of a mobility move, for the filters of the list.
public enum MoveTag: String, CaseIterable, Identifiable, Sendable {
    case shoulderInternal, shoulderExternal, traps
    case hipInternal, hipExternal, hipFlexor, hipStrength, adductor
    case ankleUp, ankleDown, ankleIn, ankleOut
    case kneeFirst, kneeLater
    case progressive, band, balance, spineTurn, warmUp, eleven, goata
    public var id: String { rawValue }
    public var title: String {
        switch self {
        case .shoulderInternal: return "Shoulder internal rotation"
        case .shoulderExternal: return "Shoulder external rotation"
        case .traps: return "Traps"
        case .hipInternal: return "Hip internal rotation"
        case .hipExternal: return "Hip external rotation"
        case .hipFlexor: return "Front of the hip"
        case .hipStrength: return "Hip strength"
        case .adductor: return "Inner thigh"
        case .ankleUp: return "Ankle: toes up (dorsiflexion)"
        case .ankleDown: return "Ankle: toes down (plantarflexion)"
        case .ankleIn: return "Ankle: sole in (inversion)"
        case .ankleOut: return "Ankle: sole out (eversion)"
        case .progressive: return "Can be made harder in steps"
        case .kneeFirst: return "Knee: first stage"
        case .kneeLater: return "Knee: later stage"
        case .spineTurn: return "Back rotation"
        case .balance: return "Balance"
        case .band: return "With a band"
        case .warmUp: return "Moving warm-up"
        case .eleven: return "FIFA 11+"
        case .goata: return "GOATA"
        }
    }
    /// The move ids. A test checks that each id exists.
    var ids: Set<String> {
        switch self {
        case .shoulderInternal: return Set(MobilityCatalog.shoulderInternal.map(\.id))
        case .shoulderExternal: return Set(MobilityCatalog.shoulderExternal.map(\.id))
        case .traps: return Set(MobilityCatalog.all.filter { $0.muscles.contains(.traps) }.map(\.id))
        case .hipInternal: return ["hip-90-90-switch", "hip-cars", "banded-seated-hip-internal-rotation", "prone-hip-internal-rotation", "hip-90-90-lift-off",
                                   "reverse-clamshell", "standing-banded-hip-internal-rotation", "hip-airplane"]
        case .hipExternal: return ["hip-90-90-switch", "hip-cars", "figure-4-stretch", "butterfly-stretch", "banded-seated-hip-external-rotation", "banded-clamshell",
                                   "prone-hip-external-rotation", "standing-banded-hip-external-rotation", "hip-airplane", "standing-figure-4-reach", "tree-pose"]
        case .hipFlexor: return ["half-kneeling-hip-flexor", "couch-stretch", "worlds-greatest-stretch", "leg-swing-front", "banded-hip-flexor-distraction", "spider-man-crawl", "knee-hug-lunge"]
        case .hipStrength: return ["banded-clamshell", "reverse-clamshell", "banded-lateral-walk", "side-lying-hip-abduction", "one-leg-hinge-reach", "hip-airplane"]
        case .adductor: return ["adductor-rock-back", "cossack-squat", "butterfly-stretch", "side-lunge-stretch", "standing-adductor-stretch", "leg-swing-side", "banded-hip-rock-back"]
        case .ankleUp: return ["knee-to-wall", "calf-stretch-straight", "calf-stretch-bent", "banded-ankle-mobilisation", "banded-ankle-dorsiflexion", "elevated-ankle-rock",
                               "heel-walk", "squat-ankle-rock", "deep-squat-hold"]
        case .ankleDown: return ["slow-heel-raise", "banded-ankle-plantarflexion", "bent-knee-heel-raise", "one-leg-heel-drop"]
        case .ankleIn: return ["ankle-circles", "banded-ankle-inversion"]
        case .ankleOut: return ["ankle-circles", "banded-ankle-eversion"]
        case .progressive: return Set(MobilityCatalog.all.filter { $0.loadKind != nil }.map(\.id))
        case .kneeFirst: return Set(MobilityCatalog.kneeA.map(\.id))
        case .kneeLater: return Set(MobilityCatalog.kneeB.map(\.id))
        case .spineTurn: return ["open-book", "thread-the-needle", "worlds-greatest-stretch", "walking-lunge-turn"]
        case .balance: return Set(MobilityCatalog.balance.map(\.id)).union(["banded-one-leg-balance", "eleven-single-leg-stance", "hip-airplane", "standing-figure-4-reach", "tree-pose", "kneeling-ball-catch"])
        case .band: return Set(MobilityCatalog.all.map(\.id).filter { $0.contains("band") }).union(["reverse-clamshell", "prone-hip-internal-rotation", "prone-hip-external-rotation", "spanish-squat"])
        case .warmUp: return Set(MobilityCatalog.warmUp.map(\.id)).union(MobilityCatalog.athletes.filter { $0.kind == .drill }.map(\.id))
        case .goata: return Set((MobilityCatalog.goataA + MobilityCatalog.goataB).map(\.id))
        case .eleven: return Set((MobilityCatalog.elevenRun + MobilityCatalog.elevenStrength).map(\.id))
        }
    }
}

public extension MobilityMove {
    var tags: [MoveTag] { MoveTag.allCases.filter { $0.ids.contains(id) } }
    /// All muscles, the stretched ones first.
    var muscles: [Muscle] { stretched + worked.filter { !stretched.contains($0) } }
}

public extension MobilityCatalog {
    /// The moves that fit all chosen filters. The search text can be a name, a muscle, an area or a purpose.
    static func find(_ text: String = "", area: BodyArea? = nil, tag: MoveTag? = nil, muscle: Muscle? = nil) -> [MobilityMove] {
        all.filter { m in
            (area == nil || m.areas.contains(area!)) && (muscle == nil || m.muscles.contains(muscle!)) && (tag == nil || tag!.ids.contains(m.id))
                && matches(text, [m.name, m.id] + m.areas.map(\.title) + m.muscles.map(\.title) + m.tags.map(\.title))
        }
    }
}
public extension ExerciseCatalog {
    static func find(_ text: String = "", muscle: Muscle? = nil, equipment: Equipment? = nil) -> [Exercise] {
        all.filter { e in
            (muscle == nil || (e.primary + e.secondary).contains(muscle!)) && (equipment == nil || e.equipment == equipment!)
                && matches(text, [e.name, e.id, e.equipment.title, e.group.title] + (e.primary + e.secondary).map(\.title))
        }
        // The exercises that train the chosen muscle most come first.
        .enumerated().sorted { a, b in
            let x = muscle.map(a.element.primary.contains) ?? true, y = muscle.map(b.element.primary.contains) ?? true
            return x == y ? a.offset < b.offset : x
        }.map(\.element)
    }
}
/// Each word of the text must be in one of the fields. The id is a field because it has the short name of some moves ("hip-cars").
private func matches(_ text: String, _ fields: [String]) -> Bool {
    text.split(separator: " ").allSatisfy { w in fields.contains { $0.localizedCaseInsensitiveContains(w) } }
}
