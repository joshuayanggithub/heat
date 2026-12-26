import HeatCore
import SceneKit
#if canImport(UIKit)
import UIKit
#else
import AppKit
#endif

// The realistic body of the Body tab. tools/motion/body_figure.py makes body.bin; BodyShape gives the numbers.

/// The shapes that are mixed. Read one time.
final class BodyModel {
    static let shared = BodyModel()
    let count: Int, stations: [String]
    private let low: SIMD3<Float>, high: SIMD3<Float>
    private let shapes: [String: [UInt16]], girths: [String: [Double]]
    private let relief: [Int8], reliefScale: Float
    private let station: [UInt8], stationWeight: [UInt8], middle: [Float], clothes: [UInt8]
    let index: [UInt32]
    var isLoaded: Bool { count > 0 }

    static func load() async { await Task.detached(priority: .userInitiated) { _ = BodyModel.shared }.value }

    private init() {
        guard let f = PackedFile(FigureFiles.url("body.bin"), magic: "HEATBOD1"), let n = f.head["vertices"] as? Int, let t = f.head["triangles"] as? Int,
              let lo = f.head["low"] as? [Double], let hi = f.head["high"] as? [Double], let at = f.head["shapes"] as? [String: Int],
              let g = f.head["girths"] as? [String: [Double]], let names = f.head["stations"] as? [String] else {
            count = 0; stations = []; low = .zero; high = .zero; shapes = [:]; girths = [:]; relief = []; reliefScale = 0
            station = []; stationWeight = []; middle = []; clothes = []; index = []; return
        }
        func at_(_ k: String) -> Int { f.head[k] as? Int ?? -1 }
        count = n; stations = names; girths = g
        low = SIMD3(Float(lo[0]), Float(lo[1]), Float(lo[2])); high = SIMD3(Float(hi[0]), Float(hi[1]), Float(hi[2]))
        shapes = at.mapValues { f.array($0, n * 3, UInt16.self) }
        relief = f.array(at_("relief"), n, Int8.self); reliefScale = (f.head["reliefScale"] as? NSNumber)?.floatValue ?? 0
        station = f.array(at_("station"), n * 3, UInt8.self); stationWeight = f.array(at_("stationWeight"), n * 3, UInt8.self)
        middle = f.array(at_("middle"), n * 3, Float.self); clothes = f.array(at_("clothes"), n * 2, UInt8.self)
        index = f.array(at_("index"), t * 3, UInt32.self)
    }

    private func raw(_ key: String, _ i: Int) -> SIMD3<Float> {
        let q = shapes[key]!; return low + SIMD3(Float(q[i * 3]), Float(q[i * 3 + 1]), Float(q[i * 3 + 2])) / 65535 * (high - low)
    }

    struct Skin {
        var points: [SIMD3<Float>], normals: [SIMD3<Float>], look: [SIMD2<Float>]
        /// The tape numbers of this body (cm), for a height of 1.75 m.
        var girths: [String: Double]
    }

    /// How much of each stored shape is in this body.
    static func parts(_ s: BodyShape) -> [(key: String, w: Double)] {
        let j = min(1, Int(s.fat)), t = s.fat - Double(j), m = s.muscle
        return [(0, j, (1 - m) * (1 - t)), (0, j + 1, (1 - m) * t), (1, j, m * (1 - t)), (1, j + 1, m * t)].filter { $0.2 > 0.0001 }
            .map { (key: "\(s.sex.rawValue)-\($0.0)-\($0.1)", w: $0.2) }
    }

    /// The tape numbers (cm) of the body that the muscles of the exercise figure come from. All are for a height of 1.75 m.
    var standardGirths: [String: Double] { Dictionary(uniqueKeysWithValues: zip(stations, girths["male-1-0"] ?? [])) }

    /// The points of the body in metres, z up.
    func skin(_ s: BodyShape) -> Skin {
        // 1. mix the shapes
        let parts = Self.parts(s)
        var p = [SIMD3<Float>](repeating: .zero, count: count), girth = [Double](repeating: 0, count: stations.count)
        let size = (high - low) / 65535
        for (key, w) in parts {
            let q = shapes[key]!, k = Float(w)
            q.withUnsafeBufferPointer { q in for i in 0..<count { p[i] += k * (low + SIMD3(Float(q[i * 3]), Float(q[i * 3 + 1]), Float(q[i * 3 + 2])) * size) } }
            for (n, g) in girths[key]!.enumerated() { girth[n] += w * g }
        }
        // 2. scale each part to its tape number, out from the middle of the part. Relief does not change the tape much.
        let scale = Float(s.heightCm / 175)
        // Without a tape number the weight decides: a heavier body is wider, mostly at the trunk.
        var wide = 1.0
        if let l = s.litres {
            let h = s.heightCm / 175, k = (l / (volume(p) * 1000 * h * h * h)).squareRoot()
            wide = min(1.3, max(0.85, k))
        }
        let ratio: [Float] = stations.enumerated().map { n, name in
            guard let v = BodyMetric(rawValue: name).flatMap({ s.tape[$0] }) else {
                let trunk = ["waist", "hips", "chest"].contains(name)
                return Float((wide - 1) * (wide > 1 ? (name == "waist" ? 1.5 : trunk ? 1.1 : name == "neck" ? 0.4 : 0.8) : 1))
            }
            return Float(min(1.45, max(0.72, v / (girth[n] * s.heightCm / 175)))) - 1
        }
        // the middle of each part moves with the shape
        var shift = [SIMD3<Float>](repeating: .zero, count: stations.count), sum = [Float](repeating: 0, count: stations.count)
        for i in 0..<count { for c in 0..<3 {
            let k = Int(station[i * 3 + c]), w = Float(stationWeight[i * 3 + c])
            if w > 40 { shift[k] += w * (p[i] - reference(i)); sum[k] += w }
        } }
        for k in shift.indices where sum[k] > 0 { shift[k] /= sum[k] }
        for i in 0..<count {
            var grow: Float = 0, move = SIMD3<Float>.zero, all: Float = 0
            for c in 0..<3 {
                let k = Int(station[i * 3 + c]), w = Float(stationWeight[i * 3 + c]) / 255
                grow += w * ratio[k]; move += w * shift[k]; all += w
            }
            if all > 0.001, grow != 0 {
                var mid = SIMD3(middle[i * 3], middle[i * 3 + 1], middle[i * 3 + 2]) + move / all
                if station[i * 3] < 5 { mid.z = p[i].z }              // the trunk grows only to the sides
                p[i] += (p[i] - mid) * grow
            }
        }
        // 3. the muscles stand out on a lean body
        let flat = normals(p), strength = Float(s.definition * (0.55 + 0.45 * s.muscle))
        var look = [SIMD2<Float>](repeating: .zero, count: count)
        for i in 0..<count {
            let r = Float(relief[i]) / 127
            let cloth = Float(max(clothes[i * 2], s.sex == .female ? clothes[i * 2 + 1] : 0)) / 255
            p[i] = (p[i] + flat[i] * (r * reliefScale * strength * (1 - 0.7 * min(1, max(0, cloth * 2 - 0.6))))) * scale
            p[i] += flat[i] * (0.003 * min(1, max(0, cloth * 2 - 0.6)))
            look[i] = SIMD2(cloth, min(1, max(0, 0.70 + 0.9 * r * strength)))
        }
        return Skin(points: p, normals: normals(p), look: look,
                    girths: Dictionary(uniqueKeysWithValues: stations.enumerated().map { ($1, girth[$0] * Double(1 + ratio[$0])) }))
    }

    private func volume(_ p: [SIMD3<Float>]) -> Double {
        var v = 0.0, k = 0
        while k + 2 < index.count { v += Double(simd_dot(p[Int(index[k])], simd_cross(p[Int(index[k + 1])], p[Int(index[k + 2])]))); k += 3 }
        return abs(v) / 6
    }

    private func reference(_ i: Int) -> SIMD3<Float> { raw("male-1-0", i) }

    private func normals(_ p: [SIMD3<Float>]) -> [SIMD3<Float>] {
        var n = [SIMD3<Float>](repeating: .zero, count: p.count)
        index.withUnsafeBufferPointer { x in
            var k = 0
            while k + 2 < x.count {
                let a = Int(x[k]), b = Int(x[k + 1]), c = Int(x[k + 2]), f = simd_cross(p[b] - p[a], p[c] - p[a])
                n[a] += f; n[b] += f; n[c] += f; k += 3
            }
        }
        for i in n.indices { let l = simd_length(n[i]); n[i] = l > 0 ? n[i] / l : SIMD3(0, 0, 1) }
        return n
    }
}

@MainActor
final class BodyScene {
    let scene = SCNScene(), camera = SCNNode()
    private let body = SCNNode()
    private(set) var tall = 1.75
    private var wish = 0
    /// Called when a new shape is on the screen (its height can be different).
    var ready: (() -> Void)?

    init(_ shape: BodyShape) {
        scene.background.contents = FigureColor(red: 0.10, green: 0.11, blue: 0.135, alpha: 1)
        let world = SCNNode(); world.eulerAngles.x = -.pi / 2; scene.rootNode.addChildNode(world); world.addChildNode(body)
        camera.camera = SCNCamera(); camera.camera?.fieldOfView = 24; camera.camera?.zNear = 0.1; scene.rootNode.addChildNode(camera)
        light(); show(shape)
    }

    /// The points are worked out away from the main thread; only the newest wish is shown.
    func show(_ shape: BodyShape) {
        wish += 1; let mine = wish
        #if canImport(UIKit)
        Task.detached(priority: .userInitiated) { [weak self] in
            let g = Self.geometry(shape)
            await MainActor.run { if let self, self.wish == mine { self.put(g, shape) } }
        }
        #else
        put(Self.geometry(shape), shape)                              // the Mac tool draws at once
        #endif
    }

    private func put(_ g: SCNGeometry?, _ shape: BodyShape) {
        guard let g else { return }
        tall = shape.heightCm / 100; g.materials = [Self.skin]
        SCNTransaction.begin(); SCNTransaction.disableActions = true; body.geometry = g; SCNTransaction.commit()
        ready?()
    }

    nonisolated private static func geometry(_ shape: BodyShape) -> SCNGeometry? {
        let model = BodyModel.shared
        guard model.isLoaded else { return nil }
        let s = model.skin(shape)
        func source<T>(_ a: [T], _ k: SCNGeometrySource.Semantic, _ c: Int) -> SCNGeometrySource {
            SCNGeometrySource(data: a.withUnsafeBytes { Data($0) }, semantic: k, vectorCount: a.count, usesFloatComponents: true,
                              componentsPerVector: c, bytesPerComponent: 4, dataOffset: 0, dataStride: MemoryLayout<T>.stride)
        }
        return SCNGeometry(sources: [source(s.points, .vertex, 3), source(s.normals, .normal, 3), source(s.look, .texcoord, 2)],
                           elements: [SCNGeometryElement(indices: model.index, primitiveType: .triangles)])
    }

    private static let skin: SCNMaterial = {
        let m = SCNMaterial(); m.lightingModel = .physicallyBased
        let n = 64; var px = [UInt8](repeating: 255, count: n * n * 4)
        for y in 0..<n { for x in 0..<n {
            let cloth = x > n / 2, v = Double(y) / Double(n - 1)                        // v = groove (dark, more red) to open surface
            let c: [Double] = cloth ? [0.13, 0.15, 0.19] : [0.60 + 0.20 * v, 0.40 + 0.22 * v, 0.31 + 0.21 * v]
            for k in 0..<3 { px[(y * n + x) * 4 + k] = UInt8(max(0, min(255, c[k] * 255))) }
        } }
        m.diffuse.contents = CGImage(width: n, height: n, bitsPerComponent: 8, bitsPerPixel: 32, bytesPerRow: n * 4, space: CGColorSpace(name: CGColorSpace.sRGB)!,
                                     bitmapInfo: CGBitmapInfo(rawValue: CGImageAlphaInfo.noneSkipLast.rawValue), provider: CGDataProvider(data: Data(px) as CFData)!,
                                     decode: nil, shouldInterpolate: true, intent: .defaultIntent)!
        m.diffuse.wrapS = .clamp; m.diffuse.wrapT = .clamp; m.diffuse.mipFilter = .none
        m.roughness.contents = 0.58; m.metalness.contents = 0.0
        return m
    }()

    /// Turn 0 = front, 90 = the figure's left side, 180 = back (degrees).
    func look(turn: Double, zoom: Double = 1, aspect: Double) {
        let wide = 0.98 * tall / 1.75, high = tall * 1.12
        let d = max(high, wide / max(0.2, aspect)) * 0.5 / tan(12 * .pi / 180) / zoom + 0.2, a = turn * .pi / 180, h = 4 * Double.pi / 180
        let y = zoom > 1 ? tall * (0.5 + 0.16 * min(1, zoom - 1)) : tall * 0.5
        camera.position = SCNVector3(d * cos(h) * sin(a), y + d * sin(h), d * cos(h) * cos(a)); camera.look(at: SCNVector3(0, y, 0))
    }

    private func light() {
        func add(_ power: CGFloat, _ from: SCNVector3, on: SCNNode, shadow: Bool = false) {
            let n = SCNNode(); n.light = SCNLight(); n.light!.type = .directional; n.light!.intensity = power; n.position = from; on.addChildNode(n)
            n.look(at: on === camera ? SCNVector3(0, 0, -4) : SCNVector3(0, 0.9, 0))
            if shadow {
                n.light!.castsShadow = true; n.light!.shadowMapSize = CGSize(width: 2048, height: 2048); n.light!.shadowRadius = 5
                n.light!.shadowSampleCount = 8; n.light!.orthographicScale = 2.4; n.light!.shadowColor = FigureColor(white: 0, alpha: 0.6)
            }
        }
        let a = SCNNode(); a.light = SCNLight(); a.light!.type = .ambient; a.light!.intensity = 130; scene.rootNode.addChildNode(a)
        // The main light comes from above and from the side and turns with the camera: grooves between muscles stay visible.
        add(1150, SCNVector3(2.6, 3.4, -2.6), on: camera); add(260, SCNVector3(-3, 0.4, -1.5), on: camera); add(420, SCNVector3(-2.5, 2.8, -3.2), on: scene.rootNode)
        let floor = SCNNode(geometry: SCNCylinder(radius: 0.75, height: 0.01)); floor.position.y = -0.006
        let m = SCNMaterial(); m.lightingModel = .physicallyBased; m.diffuse.contents = FigureColor(white: 0.23, alpha: 1); m.roughness.contents = 0.95
        floor.geometry!.materials = [m]; scene.rootNode.addChildNode(floor)
    }
}
