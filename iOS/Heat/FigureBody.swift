import HeatCore
import SceneKit

// The user's body in the exercise animations. Two parts: the muscles get the user's thickness, and the skin of the Body tab goes
// around them as thin glass. The bones, and so the hands on the bar and the feet on the floor, do not change.
// tools/motion/body_figure.py writes bodyskin.bin: which bones each point of the skin follows.

final class FigureBody: @unchecked Sendable {
    let shape: BodyShape
    /// Muscle thickness for each part of the body; 1 = the standard figure.
    let thickness: [BodyMetric: Float]
    private let geometry: SCNGeometry, weights: SCNGeometrySource, indices: SCNGeometrySource, inverse: [simd_float4x4]

    /// Works out one body away from the main thread. The newest one is kept, because all pages show the same body.
    static func load(_ shape: BodyShape) async -> FigureBody? {
        await Task.detached(priority: .userInitiated) {
            if let old = lock.withLock({ newest }), old.shape == shape { return old }
            let made = FigureBody(shape)
            lock.withLock { newest = made }
            return made
        }.value
    }
    private static let lock = NSLock()
    nonisolated(unsafe) private static var newest: FigureBody?

    init?(_ shape: BodyShape) {
        let body = BodyModel.shared, figure = FigureModel.shared
        guard body.isLoaded, figure.isLoaded, let f = PackedFile(FigureFiles.url("bodyskin.bin"), magic: "HEATSKN1"), let names = f.head["bones"] as? [String],
              names == figure.boneNames, f.head["vertices"] as? Int == body.count, let at = f.head["inverse"] as? [String: Int], let w = f.head["weight"] as? Int else { return nil }
        self.shape = shape
        let skin = body.skin(shape), n = body.count, standard = body.standardGirths
        var thick: [BodyMetric: Float] = [:]
        for (name, girth) in skin.girths {
            guard let m = BodyMetric(rawValue: name), let normal = standard[name] else { continue }
            let k = BodyShape.muscleGirth(girth, m, bodyFat: shape.bodyFat) / BodyShape.muscleGirth(normal, m, bodyFat: 8)
            let trunk = [.neck, .shoulders, .chest, .waist, .hips].contains(m)      // thinner trunk muscles would go into the ribs
            thick[m] = Float(min(trunk ? 1.25 : 1.35, max(trunk ? 0.94 : 0.78, k)))
        }
        thickness = thick

        // the skin: all bodies are 1.75 m here, as the figure is; the matrices bring it from its own pose to the pose of the figure
        let scale = Float(175 / shape.heightCm), points = skin.points.map { $0 * scale }
        var sum = [simd_float4x4](repeating: simd_float4x4(0), count: names.count)
        for part in BodyModel.parts(shape) {
            guard let a = at[part.key] else { return nil }
            let v = f.array(a, names.count * 16, Float.self), k = Float(part.w)
            for b in names.indices {
                func row(_ r: Int) -> SIMD4<Float> { SIMD4(v[b * 16 + r * 4], v[b * 16 + r * 4 + 1], v[b * 16 + r * 4 + 2], v[b * 16 + r * 4 + 3]) * k }
                sum[b] += simd_float4x4(rows: [row(0), row(1), row(2), row(3)])
            }
        }
        inverse = names.indices.map { figure.bind[$0].inverse * sum[$0] }

        // no skin on the hands: there it would hide the grip
        let bones = f.array(0, n * 4, UInt8.self), weight = f.array(w, n * 4, UInt8.self).map { Float($0) / 255 }
        let hand = names.map { $0.hasPrefix("finger") || $0.hasPrefix("metacarpal") || $0.hasPrefix("wrist") }
        let onHand: [Bool] = (0..<n).map { i in
            var h: Float = 0
            for c in 0..<4 where hand[Int(bones[i * 4 + c])] { h += weight[i * 4 + c] }
            return h > 0.5
        }
        var index: [UInt32] = []; index.reserveCapacity(body.index.count)
        for k in stride(from: 0, to: body.index.count, by: 3) where !(onHand[Int(body.index[k])] || onHand[Int(body.index[k + 1])] || onHand[Int(body.index[k + 2])]) {
            index += body.index[k..<k + 3]
        }
        func source<T>(_ a: [T], _ s: SCNGeometrySource.Semantic, _ c: Int) -> SCNGeometrySource {
            SCNGeometrySource(data: a.withUnsafeBytes { Data($0) }, semantic: s, vectorCount: n, usesFloatComponents: true,
                              componentsPerVector: c, bytesPerComponent: 4, dataOffset: 0, dataStride: MemoryLayout<T>.stride * a.count / n)
        }
        geometry = SCNGeometry(sources: [source(points, .vertex, 3), source(skin.normals, .normal, 3)],
                               elements: [SCNGeometryElement(indices: index, primitiveType: .triangles)])
        geometry.materials = [Self.glass]
        weights = source(weight, .boneWeights, 4)
        indices = SCNGeometrySource(data: Data(bones), semantic: .boneIndices, vectorCount: n, usesFloatComponents: false,
                                    componentsPerVector: 4, bytesPerComponent: 1, dataOffset: 0, dataStride: 4)
    }

    /// The muscles grow away from the middle of their part, and not along it.
    func muscleInverse(_ figure: FigureModel) -> [NSValue] {
        zip(figure.boneNames, figure.bind).map { name, bind in
            let part = Self.part(name), k = part.map { p in p.metrics.map { thickness[$0] ?? 1 }.reduce(0, +) / Float(p.metrics.count) } ?? 1
            guard let part, k != 1 else { return NSValue(scnMatrix4: SCNMatrix4(bind.inverse)) }
            let place = SIMD3(bind.columns.3.x, bind.columns.3.y, bind.columns.3.z)
            let axis = part.trunk ? SIMD3<Float>(0, 0, 1) : simd_normalize(SIMD3(bind.columns.1.x, bind.columns.1.y, bind.columns.1.z))
            let middle = part.trunk ? SIMD3<Float>(0, 0.01, place.z) : place
            var m = simd_float4x4(1)
            for c in 0..<3 {
                var e = SIMD3<Float>.zero; e[c] = 1
                let v = e * k + axis * (axis[c] * (1 - k)); m[c] = SIMD4(v, 0)
            }
            let still = SIMD3(m[0].x, m[0].y, m[0].z) * middle.x + SIMD3(m[1].x, m[1].y, m[1].z) * middle.y + SIMD3(m[2].x, m[2].y, m[2].z) * middle.z
            m[3] = SIMD4(middle - still, 1)
            return NSValue(scnMatrix4: SCNMatrix4(bind.inverse * m))
        }
    }

    /// Which tape numbers decide the thickness at a bone. nil: hands, feet and head stay as they are.
    static func part(_ bone: String) -> (metrics: [BodyMetric], trunk: Bool)? {
        let left = bone.hasSuffix(".L"), name = bone.split(separator: ".").first.map(String.init) ?? bone
        let arm: BodyMetric = left ? .leftArm : .rightArm, forearm: BodyMetric = left ? .leftForearm : .rightForearm
        let thigh: BodyMetric = left ? .leftThigh : .rightThigh, calf: BodyMetric = left ? .leftCalf : .rightCalf
        switch name {
        case "root": return ([.hips], true)
        case "spine05", "spine04": return ([.waist], true)
        case "spine03": return ([.waist, .chest], true)
        case "spine02", "spine01", "clavicle": return ([.chest], true)
        case "neck01", "neck02": return ([.neck], true)
        case "shoulder01", "half_shoulder": return ([arm, .shoulders], false)
        case "upperarm01", "upperarm02": return ([arm], false)
        case "half_elbow": return ([arm, forearm], false)
        case "lowerarm01", "lowerarm02": return ([forearm], false)
        case "half_hip": return ([thigh, .hips], false)
        case "upperleg01", "upperleg02": return ([thigh], false)
        case "half_knee": return ([thigh, calf], false)
        case "lowerleg01", "lowerleg02": return ([calf], false)
        default: return nil
        }
    }

    func shell(bones: [SCNNode], root: SCNNode) -> SCNNode? {
        let node = SCNNode(geometry: geometry)
        let skin = SCNSkinner(baseGeometry: geometry, bones: bones, boneInverseBindTransforms: inverse.map { NSValue(scnMatrix4: SCNMatrix4($0)) },
                              boneWeights: weights, boneIndices: indices)
        skin.skeleton = root; node.skinner = skin
        node.renderingOrder = 3; node.castsShadow = false
        return node
    }

    /// Nearly clear where it looks at you, more solid at the edges: it shows the outline of the body and not a second surface.
    private static let glass: SCNMaterial = {
        let m = SCNMaterial(); m.lightingModel = .physicallyBased; m.isDoubleSided = false
        m.diffuse.contents = FigureColor(red: 0.86, green: 0.70, blue: 0.60, alpha: 1); m.roughness.contents = 0.6; m.metalness.contents = 0.0
        m.blendMode = .alpha; m.transparency = 0.99; m.writesToDepthBuffer = false
        // The skin goes 3 cm toward the camera, along the line of sight: the outline stays the same, but no muscle comes through it.
        m.shaderModifiers = [.geometry: """
        float3 eye = (scn_node.inverseModelViewTransform * float4(0.0, 0.0, 0.0, 1.0)).xyz;
        _geometry.position.xyz += normalize(eye - _geometry.position.xyz) * 0.03;
        """, .fragment: """
        float edge = 1.0 - abs(dot(normalize(_surface.normal), normalize(_surface.view)));
        _output.color *= mix(0.10, 0.90, edge * edge);
        """]
        return m
    }()
}
