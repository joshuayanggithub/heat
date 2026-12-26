import HeatCore
import SceneKit
#if canImport(UIKit)
import UIKit
typealias FigureColor = UIColor
typealias FigureNumber = Float
#else
import AppKit                     // tools/figure-shot renders the same scene on the Mac, without a simulator
typealias FigureColor = NSColor
typealias FigureNumber = CGFloat
#endif

// The live 3D figure: real muscles and bones, moved by the poses that tools/motion makes in Blender.
// tools/motion/export_figure.py writes figure.bin (one time); export_motion.py writes one small .motion file for each movement.

enum FigureFiles {
    /// The Mac tool sets this; the app reads its own bundle.
    nonisolated(unsafe) static var folder: URL?
    static func url(_ name: String) -> URL? {
        if let folder { let u = folder.appendingPathComponent(name); return FileManager.default.fileExists(atPath: u.path) ? u : nil }
        return Bundle.main.url(forResource: name, withExtension: nil)
    }
}

/// A file with a JSON header and arrays after it.
struct PackedFile {
    let head: [String: Any], data: Data, base: Int
    init?(_ url: URL?, magic: String) {
        guard let url, let d = try? Data(contentsOf: url, options: .mappedIfSafe), d.count > 12,
              d.prefix(8) == Data(magic.utf8) else { return nil }
        let n = Int(d.subdata(in: 8..<12).withUnsafeBytes { $0.loadUnaligned(as: UInt32.self) })
        guard d.count >= 12 + n, let h = try? JSONSerialization.jsonObject(with: d.subdata(in: 12..<12 + n)) as? [String: Any] else { return nil }
        head = h; data = d; base = 12 + n
    }
    func array<T>(_ at: Int, _ count: Int, _ type: T.Type) -> [T] {
        let size = count * MemoryLayout<T>.stride
        guard at >= 0, count > 0, base + at + size <= data.count else { return [] }
        return [T](unsafeUninitializedCapacity: count) { buffer, made in
            data.withUnsafeBytes { raw in UnsafeMutableRawBufferPointer(buffer).copyMemory(from: UnsafeRawBufferPointer(rebasing: raw[(base + at)..<(base + at + size)])) }
            made = count
        }
    }
}

/// One pose: a place and a turn for each bone.
struct FigurePose { var place: [SIMD3<Float>], turn: [simd_quatf], length: [Float] = [] }

/// One movement: poses at a fixed rate, and the things that move with it (bar, bench).
struct FigureMotion {
    struct Thing { let name: String, geometry: SCNGeometry, alpha: Double }
    let fps: Double, frames: Int
    let things: [Thing]
    /// The part of the movement (0 to 1) that shows it best: the lowest point of a squat, the end of a stretch.
    let peak: Double
    /// The first camera turn, and the box around the body in all frames (Blender axes).
    let view: Double, center: SIMD3<Double>, size: SIMD3<Double>
    /// The way of the bar or of the joint that moves most.
    let paths: [[SIMD3<Float>]]
    private let bones: [Float16], thingPoses: [Float16], boneCount: Int
    var seconds: Double { Double(frames) / fps }

    static func exists(_ id: String) -> Bool { FigureFiles.url(id + ".motion") != nil }

    /// Only the first camera turn; reads the head of the file.
    static func view(of id: String) -> Double? { (PackedFile(FigureFiles.url(id + ".motion"), magic: "HEATMOT1")?.head["view"] as? NSNumber)?.doubleValue }

    init?(_ id: String, boneCount: Int) {
        guard let f = PackedFile(FigureFiles.url(id + ".motion"), magic: "HEATMOT1"),
              let fps = f.head["fps"] as? Double, let frames = f.head["frames"] as? Int, let at = f.head["bones"] as? Int,
              let things = f.head["things"] as? [[String: Any]] else { return nil }
        self.fps = fps; self.frames = frames; self.boneCount = boneCount
        bones = f.array(at, frames * boneCount * 7, Float16.self)
        peak = f.head["peak"] as? Double ?? 0.45; view = (f.head["view"] as? NSNumber)?.doubleValue ?? 30
        func three(_ k: String, _ d: SIMD3<Double>) -> SIMD3<Double> { (f.head[k] as? [Double]).flatMap { $0.count == 3 ? SIMD3($0[0], $0[1], $0[2]) : nil } ?? d }
        center = three("center", SIMD3(0, 0, 0.86)); size = three("size", SIMD3(0.8, 0.8, 1.72))
        paths = ((f.head["paths"] as? [[[Double]]]) ?? []).map { $0.compactMap { $0.count == 3 ? SIMD3(Float($0[0]), Float($0[1]), Float($0[2])) : nil } }
        thingPoses = f.array(f.head["thingPoses"] as? Int ?? 0, frames * things.count * 8, Float16.self)
        guard bones.count == frames * boneCount * 7, thingPoses.count == frames * things.count * 8 else { return nil }
        self.things = things.compactMap { t in
            guard let n = t["corners"] as? Int, let p = t["positions"] as? Int, let m = t["normals"] as? Int else { return nil }
            let c = (t["color"] as? [Double]) ?? [0.6, 0.6, 0.6]
            func source(_ at: Int, _ s: SCNGeometrySource.Semantic) -> SCNGeometrySource {
                let a = f.array(at, n * 3, Float.self)
                return SCNGeometrySource(data: a.withUnsafeBytes { Data($0) }, semantic: s, vectorCount: n, usesFloatComponents: true,
                                         componentsPerVector: 3, bytesPerComponent: 4, dataOffset: 0, dataStride: 12)
            }
            let g = SCNGeometry(sources: [source(p, .vertex), source(m, .normal)],
                                elements: [SCNGeometryElement(indices: (0..<Int32(n)).map { $0 }, primitiveType: .triangles)])
            let mat = SCNMaterial()
            mat.lightingModel = .physicallyBased
            mat.diffuse.contents = FigureColor(red: linear(c[0]), green: linear(c[1]), blue: linear(c[2]), alpha: 1)
            mat.roughness.contents = (t["name"] as? String)?.hasPrefix("mat") == true ? 0.95 : 0.55; mat.metalness.contents = 0.0
            g.materials = [mat]
            return Thing(name: t["name"] as? String ?? "", geometry: g, alpha: (t["alpha"] as? NSNumber)?.doubleValue ?? 1)
        }
    }

    private func pose(_ a: [Float16], _ n: Int, _ w: Int, at seconds: Double) -> FigurePose {
        let x = min(max(0, seconds * fps), Double(frames - 1)), i = Int(x), j = min(i + 1, frames - 1), t = Float(x - Double(i))
        var p = FigurePose(place: [], turn: [])
        for k in 0..<n {
            func v(_ f: Int, _ c: Int) -> Float { Float(a[(f * n + k) * w + c]) }
            p.place.append(simd_mix(SIMD3(v(i, 0), v(i, 1), v(i, 2)), SIMD3(v(j, 0), v(j, 1), v(j, 2)), SIMD3(repeating: t)))
            let q = SIMD4(v(i, 3), v(i, 4), v(i, 5), v(i, 6)) * (1 - t) + SIMD4(v(j, 3), v(j, 4), v(j, 5), v(j, 6)) * t
            p.turn.append(simd_quatf(vector: simd_normalize(q)))
            if w == 8 { p.length.append(v(i, 7) * (1 - t) + v(j, 7) * t) }
        }
        return p
    }
    func bonePose(at s: Double) -> FigurePose { pose(bones, boneCount, 7, at: s) }
    func thingPose(at s: Double) -> FigurePose { pose(thingPoses, things.count, 8, at: s) }
}

/// Blender's linear colour to the screen's sRGB.
private func linear(_ x: Double) -> CGFloat { x <= 0.0031308 ? 12.92 * x : 1.055 * pow(x, 1 / 2.4) - 0.055 }

/// The geometry of the figure. It is read one time and shared by all pages. `load()` reads it away from the main thread.
final class FigureModel {
    static let shared = FigureModel()
    struct Mesh { let geometry: SCNGeometry, groups: [String], weights: SCNGeometrySource, indices: SCNGeometrySource }
    let boneNames: [String]
    let bind: [simd_float4x4]
    let meshes: [Mesh]
    var isLoaded: Bool { !meshes.isEmpty }

    static func load() async { await Task.detached(priority: .userInitiated) { _ = FigureModel.shared }.value }

    private init() {
        guard let f = PackedFile(FigureFiles.url("figure.bin"), magic: "HEATFIG1"),
              let names = f.head["bones"] as? [String], let bind = f.head["bind"] as? [[Double]],
              let list = f.head["meshes"] as? [[String: Any]] else { boneNames = []; self.bind = []; meshes = []; return }
        boneNames = names
        self.bind = bind.map { m in
            let v: [Float] = m.map { Float($0) }
            func row(_ r: Int) -> SIMD4<Float> { SIMD4<Float>(v[r * 4], v[r * 4 + 1], v[r * 4 + 2], v[r * 4 + 3]) }
            return simd_float4x4(rows: [row(0), row(1), row(2), row(3)])
        }
        meshes = list.map { Self.mesh($0, f) }
    }

    private static func mesh(_ m: [String: Any], _ f: PackedFile) -> Mesh {
            let n = m["vertices"] as! Int
            let lo = (m["low"] as! [Double]).map(Float.init), hi = (m["high"] as! [Double]).map(Float.init)
            let q = f.array(m["positions"] as! Int, n * 3, UInt16.self)
            var p = [Float](repeating: 0, count: n * 3)
            for i in 0..<(n * 3) {
                let k = i % 3, part: Float = Float(q[i]) / 65535
                p[i] = lo[k] + part * (hi[k] - lo[k])
            }
            let nn: [Float] = f.array(m["normals"] as! Int, n * 3, Int8.self).map { Float($0) / 127 }
            let uv: [Float] = f.array(m["uv"] as! Int, n * 2, UInt8.self).map { Float($0) / 255 }
            let w: [Float] = f.array(m["weights"] as! Int, n * 4, UInt8.self).map { Float($0) / 255 }
            let b = f.array(m["bones"] as! Int, n * 4, UInt8.self)
            func floats(_ a: [Float], _ s: SCNGeometrySource.Semantic, _ c: Int) -> SCNGeometrySource {
                SCNGeometrySource(data: a.withUnsafeBytes { Data($0) }, semantic: s, vectorCount: n, usesFloatComponents: true,
                                  componentsPerVector: c, bytesPerComponent: 4, dataOffset: 0, dataStride: c * 4)
            }
            let parts = m["parts"] as! [[String: Any]]
            // Each muscle group is cut into its left and its right half, so that a move can colour one side.
            var names: [String] = [], elements: [SCNGeometryElement] = []
            for e in parts {
                let t = e["triangles"] as! Int, group = e["group"] as! String, all = f.array(e["at"] as! Int, t * 3, UInt32.self)
                func add(_ name: String, _ i: [UInt32]) {
                    if !i.isEmpty { names.append(name); elements.append(SCNGeometryElement(indices: i, primitiveType: .triangles)) }
                }
                if group == "bone" || group == "other" { add(group, all); continue }
                var left: [UInt32] = [], right: [UInt32] = []
                left.reserveCapacity(t * 2); right.reserveCapacity(t * 2)
                for k in stride(from: 0, to: all.count, by: 3) {
                    if p[Int(all[k]) * 3] >= 0 { left += [all[k], all[k + 1], all[k + 2]] } else { right += [all[k], all[k + 1], all[k + 2]] }
                }
                add(group + "|L", left); add(group + "|R", right)
            }
            let g = SCNGeometry(sources: [floats(p, .vertex, 3), floats(nn, .normal, 3), floats(uv, .texcoord, 2)], elements: elements)
            return Mesh(geometry: g, groups: names, weights: floats(w, .boneWeights, 4),
                        indices: SCNGeometrySource(data: Data(b), semantic: .boneIndices, vectorCount: n, usesFloatComponents: false,
                                                   componentsPerVector: 4, bytesPerComponent: 1, dataOffset: 0, dataStride: 4))
    }

    /// A small picture that holds all shades of one colour: across = from muscle to tendon, down = from dark groove to open surface.
    static func shades(_ color: FigureColor, tendon: FigureColor) -> CGImage {
        let n = 32
        func rgb(_ x: FigureColor) -> [CGFloat] {
            var r: CGFloat = 0, g: CGFloat = 0, b: CGFloat = 0, a: CGFloat = 0
            x.getRed(&r, green: &g, blue: &b, alpha: &a); return [r, g, b]
        }
        let c = rgb(color), t = rgb(tendon)
        var px = [UInt8](repeating: 255, count: n * n * 4)
        for y in 0..<n { for x in 0..<n {
            let u = CGFloat(x) / CGFloat(n - 1), light = 0.16 + 0.84 * pow(min(1, CGFloat(y) / CGFloat(n - 1) * 1.35), 0.8)
            for k in 0..<3 { px[(y * n + x) * 4 + k] = UInt8(max(0, min(255, (c[k] + (t[k] - c[k]) * u) * light * 255))) }
        } }
        let provider = CGDataProvider(data: Data(px) as CFData)!
        let image = CGImage(width: n, height: n, bitsPerComponent: 8, bitsPerPixel: 32, bytesPerRow: n * 4, space: CGColorSpace(name: CGColorSpace.sRGB)!,
                            bitmapInfo: CGBitmapInfo(rawValue: CGImageAlphaInfo.noneSkipLast.rawValue), provider: provider, decode: nil, shouldInterpolate: true, intent: .defaultIntent)!
        return image
    }
}

/// One scene with the figure in it.
@MainActor
final class FigureScene {
    let scene = SCNScene()
    let camera = SCNNode()
    let world = SCNNode()                 // Blender axes: z up
    private(set) var motion: FigureMotion?
    private var bones: [SCNNode] = [], things: [SCNNode] = []
    private var shell: SCNNode?

    static let red = FigureColor(red: 0.86, green: 0.13, blue: 0.10, alpha: 1), amber = FigureColor(red: 1.0, green: 0.62, blue: 0.13, alpha: 1)
    static let rest = FigureColor(red: 0.50, green: 0.54, blue: 0.60, alpha: 1), tendon = FigureColor(red: 0.90, green: 0.88, blue: 0.84, alpha: 1)
    static let bone = FigureColor(red: 0.93, green: 0.90, blue: 0.83, alpha: 1)

    /// `mirrored`: the movements with a left and a right side are made for the left side. `body`: the user's body; nil = the standard figure.
    init(motionID: String?, primary: [Muscle], secondary: [Muscle], mirrored: Bool = false, oneSide: Bool = false, body: FigureBody? = nil) {
        let model = FigureModel.shared
        scene.background.contents = FigureColor(red: 0.10, green: 0.11, blue: 0.135, alpha: 1)
        world.eulerAngles.x = -.pi / 2
        if mirrored { world.scale = SCNVector3(-1, 1, 1) }
        scene.rootNode.addChildNode(world)
        let root = SCNNode(); world.addChildNode(root)
        bones = model.boneNames.map { let b = SCNNode(); b.name = $0; root.addChildNode(b); return b }
        for (b, m) in zip(bones, model.bind) { b.simdTransform = m }
        let inverse = model.bind.map { NSValue(scnMatrix4: SCNMatrix4($0.inverse)) }
        // The user's muscles are thicker or thinner; the bones and the movement stay the same.
        let muscleInverse = body?.muscleInverse(model) ?? inverse
        var made: [String: SCNMaterial] = [:]
        // A one-sided move is made for the left side; the muscles of the trunk always have both halves in colour.
        let trunk: Set<String> = ["abs", "lowerBack", "upperBack"], bothSides: Set<String> = ["worlds-greatest-stretch", "walking-lunge-turn"]
        // In these the left leg bends, but the stretched muscle is on the other side.
        let stretchedSide: Substring = ["cossack-squat", "side-lunge-stretch", "standing-side-stretch"].contains(motionID ?? "") ? "R" : "L"
        let half = oneSide && !bothSides.contains(motionID ?? "")
        func material(_ part: String) -> SCNMaterial {
            let name = part.split(separator: "|"), group = String(name[0])
            let key: String, color: FigureColor
            let main = primary.contains { $0.rawValue == group }
            if half, name.count > 1, name[1] != (main ? stretchedSide : "L"), !trunk.contains(group) { key = "r"; color = Self.rest }
            else if group == "bone" { key = "bone"; color = Self.bone }
            else if primary.contains(where: { $0.rawValue == group }) { key = "p"; color = Self.red }
            else if secondary.contains(where: { $0.rawValue == group }) { key = "s"; color = Self.amber }
            else { key = "r"; color = Self.rest }
            if let m = made[key] { return m }
            let m = SCNMaterial()
            m.lightingModel = .physicallyBased
            m.diffuse.contents = FigureModel.shades(color, tendon: Self.tendon)
            m.diffuse.wrapS = .clamp; m.diffuse.wrapT = .clamp; m.diffuse.mipFilter = .none
            m.roughness.contents = key == "bone" ? 0.6 : 0.42; m.metalness.contents = 0.0
            m.isDoubleSided = true
            made[key] = m
            return m
        }
        func add(_ mesh: FigureModel.Mesh, _ parts: [Int], _ look: (String) -> SCNMaterial) -> SCNNode {
            // Shares the arrays; only the chosen parts and the colours are its own.
            let g = SCNGeometry(sources: mesh.geometry.sources, elements: parts.map { mesh.geometry.elements[$0] })
            g.materials = parts.map { look(mesh.groups[$0]) }
            let node = SCNNode(geometry: g)
            let skin = SCNSkinner(baseGeometry: g, bones: bones, boneInverseBindTransforms: mesh.groups == ["bone"] ? inverse : muscleInverse, boneWeights: mesh.weights, boneIndices: mesh.indices)
            skin.skeleton = root
            node.skinner = skin
            world.addChildNode(node)
            return node
        }
        // The muscles that do not work are translucent: the working muscles stay visible from each angle. The neighbours of the
        // working muscles are more solid, so that you can see which muscle of the leg (or arm, or trunk) works.
        let regions: [Set<String>] = [["glutes", "quads", "hamstrings", "adductors", "abductors", "calves", "shins"],
                                      ["abs", "obliques", "lowerBack", "glutes"], ["chest", "lats", "upperBack", "traps", "rotatorCuff", "subscapularis", "frontDelts", "sideDelts", "rearDelts"],
                                      ["frontDelts", "sideDelts", "rearDelts", "rotatorCuff", "biceps", "triceps", "forearms"]]
        let working = Set((primary.isEmpty ? secondary : primary).map(\.rawValue))
        let near = regions.filter { !$0.isDisjoint(with: working) }.reduce(into: Set<String>()) { $0.formUnion($1) }
        let glass = !(primary.isEmpty && secondary.isEmpty)
        for mesh in model.meshes {
            let resting = mesh.groups.map { glass && $0 != "bone" && material($0) === made["r"] }
            let solid = resting.indices.filter { !resting[$0] }, clear = resting.indices.filter { resting[$0] }
            if !solid.isEmpty { _ = add(mesh, solid, material) }
            // The rotator cuff lies between the shoulder blade, the ribs and the deltoid: when it works, it also shines through them.
            let deep = solid.filter { ["rotatorCuff", "subscapularis"].contains(mesh.groups[$0].split(separator: "|")[0]) }
            if !deep.isEmpty {
                let main = primary.contains(.rotatorCuff) || primary.contains(.subscapularis)
                let glow = add(mesh, deep) { _ in Self.through(main ? Self.red : Self.amber) }
                glow.renderingOrder = 3; glow.castsShadow = false
            }
            if !clear.isEmpty {
                // First only the depth, then the colour: so only the nearest layer shows, and not a mix of all muscles behind it.
                let depth = add(mesh, clear) { _ in Self.depthOnly }, skin = add(mesh, clear) { near.contains(String($0.split(separator: "|")[0])) ? Self.nearGlass : Self.farGlass }
                depth.renderingOrder = 1; skin.renderingOrder = 2
                depth.castsShadow = false; skin.castsShadow = false
            }
        }
        if let body, let node = body.shell(bones: bones, root: root) { world.addChildNode(node); shell = node }
        if let motionID, let m = FigureMotion(motionID, boneCount: bones.count) {
            motion = m
            things = m.things.map { t in
                let n = SCNNode(geometry: t.geometry); n.name = t.name
                n.opacity = t.alpha                                  // plates are see-through: they must not hide the body
                world.addChildNode(n); return n
            }
            for way in m.paths { for (a, b) in zip(way, way.dropFirst()) { line(a, b) } }
            show(at: 0)
        }
        light()
        camera.camera = SCNCamera()
        camera.camera?.fieldOfView = 28; camera.camera?.zNear = 0.1; camera.camera?.wantsHDR = false
        scene.rootNode.addChildNode(camera)
    }

    private static func through(_ color: FigureColor) -> SCNMaterial {
        let m = SCNMaterial(); m.lightingModel = .constant; m.diffuse.contents = color; m.transparency = 0.45
        m.readsFromDepthBuffer = false; m.writesToDepthBuffer = false; m.isDoubleSided = false
        return m
    }
    private static let depthOnly: SCNMaterial = {
        let m = SCNMaterial(); m.lightingModel = .constant; m.colorBufferWriteMask = []; m.isDoubleSided = true
        // A little inside the surface: else the two passes have nearly the same depth and the surface gets holes.
        m.shaderModifiers = [.geometry: "_geometry.position.xyz -= normalize(_geometry.normal) * 0.0025;"]
        return m
    }()
    private static let nearGlass = glass(0.62, 0.88), farGlass = glass(0.34, 0.68)
    /// `face`: how solid the surface is where it looks at you; `edge`: at its edges.
    private static func glass(_ face: Double, _ edge: Double) -> SCNMaterial {
        let m = SCNMaterial(); m.lightingModel = .physicallyBased; m.isDoubleSided = true
        m.diffuse.contents = FigureModel.shades(rest, tendon: tendon)
        m.diffuse.wrapS = .clamp; m.diffuse.wrapT = .clamp; m.diffuse.mipFilter = .none
        m.roughness.contents = 0.5; m.metalness.contents = 0.0
        m.blendMode = .alpha; m.transparency = 0.99; m.writesToDepthBuffer = false
        m.shaderModifiers = [.fragment: """
        float edge = 1.0 - abs(dot(normalize(_surface.normal), normalize(_surface.view)));
        _output.color *= mix(\(face), \(edge), edge * edge);
        """]
        return m
    }

    private static let pathColor: SCNMaterial = {
        let m = SCNMaterial(); m.lightingModel = .constant; m.diffuse.contents = FigureColor(red: 0.25, green: 0.85, blue: 0.95, alpha: 1); return m
    }()
    private func line(_ a: SIMD3<Float>, _ b: SIMD3<Float>) {
        let d = simd_distance(a, b)
        guard d > 0.0005 else { return }
        let c = SCNCapsule(capRadius: 0.0045, height: CGFloat(d) + 0.009); c.radialSegmentCount = 8; c.capSegmentCount = 4; c.materials = [Self.pathColor]
        let n = SCNNode(geometry: c); n.simdPosition = (a + b) / 2; n.simdOrientation = simd_quatf(from: SIMD3(0, 1, 0), to: (b - a) / d)
        n.opacity = 0.75; n.castsShadow = false; world.addChildNode(n)
    }

    func show(at seconds: Double) {
        guard let motion else { return }
        SCNTransaction.begin(); SCNTransaction.disableActions = true
        let p = motion.bonePose(at: seconds)
        for (k, b) in bones.enumerated() { b.simdPosition = p.place[k]; b.simdOrientation = p.turn[k] }
        let q = motion.thingPose(at: seconds)
        for (k, t) in things.enumerated() { t.simdPosition = q.place[k]; t.simdOrientation = q.turn[k]; t.simdScale = SIMD3(1, 1, q.length[k]) }
        SCNTransaction.commit()
    }

    /// The camera distance and target that show the whole movement in a picture with this width / height.
    func fit(aspect: Double) -> (distance: Double, target: SCNVector3) {
        let c = motion?.center ?? SIMD3(0, 0, 0.86), s = motion?.size ?? SIMD3(0.8, 0.8, 1.72)
        let wide = max(s.x, s.y, 0.75 * (s.x + s.y)) / max(0.3, min(1, aspect)), tall = s.z + 0.36
        let x = world.scale.x < 0 ? -c.x : c.x
        return (max(1.9, max(wide, tall) * 0.5 / tan(14 * .pi / 180) + 0.35 * max(s.x, s.y)), SCNVector3(x, c.z + 0.04, -c.y))
    }

    /// Turn 0 = front, 90 = the figure's left side, 180 = back (degrees).
    func look(turn: Double, height: Double, distance: Double, target: SCNVector3 = SCNVector3(0, 0.86, 0)) {
        let a = FigureNumber(turn * .pi / 180), h = FigureNumber(height * .pi / 180), d = FigureNumber(distance)
        camera.position = SCNVector3(target.x + d * cos(h) * sin(a), target.y + d * sin(h), target.z + d * cos(h) * cos(a))
        camera.look(at: target)
    }

    private func light() {
        func add(_ type: SCNLight.LightType, _ power: CGFloat, _ from: SCNVector3?, shadow: Bool = false) {
            let n = SCNNode(); n.light = SCNLight(); n.light!.type = type; n.light!.intensity = power
            if let from { n.position = from; n.look(at: SCNVector3(0, 0.8, 0)) }
            if shadow {
                n.light!.castsShadow = true; n.light!.shadowMapSize = CGSize(width: 2048, height: 2048); n.light!.shadowRadius = 4
                n.light!.shadowSampleCount = 8; n.light!.orthographicScale = 2.4; n.light!.shadowColor = FigureColor(white: 0, alpha: 0.6)
            }
            camera.name = "camera"
            (type == .ambient || shadow ? scene.rootNode : camera).addChildNode(n)     // the fill lights turn with the camera
        }
        add(.ambient, 260, nil)
        add(.directional, 1050, SCNVector3(2.2, 3.4, 3.0), shadow: true)
        let fill = SCNNode(); fill.light = SCNLight(); fill.light!.type = .directional; fill.light!.intensity = 420
        fill.eulerAngles = SCNVector3(-0.35, 0.55, 0); camera.addChildNode(fill)
        let rim = SCNNode(); rim.light = SCNLight(); rim.light!.type = .directional; rim.light!.intensity = 520
        rim.position = SCNVector3(-2.5, 2.8, -3.2); rim.look(at: SCNVector3(0, 0.9, 0)); scene.rootNode.addChildNode(rim)
        let floor = SCNNode(geometry: SCNCylinder(radius: 1.1, height: 0.01)); floor.position.y = -0.006
        let m = SCNMaterial(); m.lightingModel = .physicallyBased; m.diffuse.contents = FigureColor(white: 0.23, alpha: 1); m.roughness.contents = 0.95
        floor.geometry!.materials = [m]; scene.rootNode.addChildNode(floor)
    }
}

