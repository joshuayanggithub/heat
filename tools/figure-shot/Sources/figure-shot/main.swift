// Renders the app's live 3D figure on the Mac, without a simulator and without a window:
//   swift run -c release figure-shot <figure folder> <exercise id> <parts, for example 0,peak> <out.png> [turn,turn,...] [height px]
import AppKit
import HeatCore
import SceneKit

let a = CommandLine.arguments
/// "male,height,weight,fat[,waist=80,leftArm=36]"
func bodyShape(_ text: String) -> BodyShape {
    let v = text.split(separator: ",").map(String.init); var e = BodyEntry(date: Date()); e[.weight] = Double(v[2]); e[.bodyFat] = Double(v[3])
    for x in v.dropFirst(4) { let y = x.split(separator: "="); e[BodyMetric(rawValue: String(y[0]))!] = Double(y[1]) }
    return BodyShape(e, sex: BodySex(rawValue: v[0])!, heightCm: Double(v[1]))
}
// Bodies: figure-shot body <figure folder> <out.png> <turns> "male,height,weight,fat[,waist=80,leftArm=36]" ["female,..."] ...
if a.count > 5, a[1] == "body" {
    MainActor.assumeIsolated {
        FigureFiles.folder = URL(fileURLWithPath: a[2])
        let turns = a[4].split(separator: ",").compactMap { Double($0) }, h = 620, w = 380, list = a[5...]
        let sheet = NSImage(size: NSSize(width: w * turns.count * list.count, height: h)); sheet.lockFocus()
        for (k, text) in list.enumerated() {
            let shape = bodyShape(text), t0 = Date(), f = BodyScene(shape)
            print("BODY \(text): muscle \(shape.muscle) fat \(shape.fat) definition \(shape.definition), \(Int(Date().timeIntervalSince(t0) * 1000)) ms")
            let r = SCNRenderer(device: MTLCreateSystemDefaultDevice(), options: nil); r.scene = f.scene; r.pointOfView = f.camera
            for (i, t) in turns.enumerated() {
                f.look(turn: t, zoom: Double(ProcessInfo.processInfo.environment["ZOOM"] ?? "1")!, aspect: Double(w) / Double(h))
                r.snapshot(atTime: 0, with: CGSize(width: w * 2, height: h * 2), antialiasingMode: .multisampling4X).draw(in: NSRect(x: w * (k * turns.count + i), y: 0, width: w, height: h))
            }
        }
        sheet.unlockFocus()
        try! NSBitmapImageRep(data: sheet.tiffRepresentation!)!.representation(using: .png, properties: [:])!.write(to: URL(fileURLWithPath: a[3])); exit(0)
    }
}
// Clips: figure-shot movie <folder> <motion id> <id of the exercise for the colours> <out folder> <turn, or fit.json for the camera of the video> <width> <height> <pictures per second> <count>
if a.count > 10, a[1] == "movie" {
    MainActor.assumeIsolated {
        FigureFiles.folder = URL(fileURLWithPath: a[2])
        let e = ExerciseCatalog.exercise(a[4]), m = MobilityCatalog.move(a[4]), w = Double(a[7])!, h = Double(a[8])!, fps = Double(a[9])!
        let f = FigureScene(motionID: a[3], primary: e?.primary ?? m?.stretched ?? [], secondary: e?.secondary ?? m?.worked ?? [], mirrored: false, oneSide: false, body: nil)
        guard let motion = f.motion else { print("NO MOTION \(a[3])"); exit(1) }
        let r = SCNRenderer(device: MTLCreateSystemDefaultDevice(), options: nil); r.scene = f.scene; r.pointOfView = f.camera
        if let turn = Double(a[6]) { let fit = f.fit(aspect: w / h); f.look(turn: turn, height: 8, distance: fit.distance, target: fit.target) }
        else {
            let j = try! JSONSerialization.jsonObject(with: Data(contentsOf: URL(fileURLWithPath: a[6]))) as! [String: Any], c = j["camera"] as! [String: Double], mid = j["centre"] as! [Double]
            let W = j["width"] as! Double, H = j["height"] as! Double, y = c["yaw"]!, d = c["dist"]!
            f.camera.position = SCNVector3(d * sin(y), c["high"]!, d * cos(y))
            f.camera.simdOrientation = simd_quatf(angle: Float(y + c["pan"]!), axis: SIMD3(0, 1, 0)) * simd_quatf(angle: Float(c["tilt"]!), axis: SIMD3(1, 0, 0))
            var p = f.camera.camera!.projectionTransform
            p.m11 = 2 * c["f"]! / W; p.m22 = 2 * c["f"]! / H; p.m31 = 1 - 2 * mid[0] / W; p.m32 = 2 * mid[1] / H - 1; f.camera.camera!.projectionTransform = p
            f.scene.background.contents = NSColor.clear
            f.scene.rootNode.childNodes.filter { ($0.geometry as? SCNCylinder)?.radius == 1.1 }.forEach { $0.isHidden = true }
        }
        for k in 0..<Int(a[10])! {
            f.show(at: (Double(k) / fps).truncatingRemainder(dividingBy: motion.seconds))
            let s = r.snapshot(atTime: 0, with: CGSize(width: w, height: h), antialiasingMode: .multisampling4X)
            try! NSBitmapImageRep(data: s.tiffRepresentation!)!.representation(using: .png, properties: [:])!.write(to: URL(fileURLWithPath: a[5] + String(format: "/%04d.png", k)))
        }
        print("MOVIE \(a[10]) pictures, the movement has \(motion.frames) at \(motion.fps) per second"); exit(0)
    }
}
guard a.count >= 5 else { print("usage: figure-shot <folder> <id> <part> <out.png> [turns] [px]"); exit(2) }
MainActor.assumeIsolated {
    FigureFiles.folder = URL(fileURLWithPath: a[1])
    let e = ExerciseCatalog.exercise(a[2].split(separator: "~").first.map(String.init) ?? ""), m = MobilityCatalog.move(a[2])
    let px = a.count > 6 ? Int(a[6])! : 900, w = px * 3 / 4
    let t0 = Date(), body = ProcessInfo.processInfo.environment["BODY"].flatMap { FigureBody(bodyShape($0)) }      // BODY="male,178,75,15": the user's body
    if let body { print("BODY", body.thickness.map { "\($0.key.rawValue) \(($0.value * 100).rounded() / 100)" }.sorted().joined(separator: ", "), "\(Int(Date().timeIntervalSince(t0) * 1000)) ms") }
    let f = FigureScene(motionID: a[2], primary: e?.primary ?? m?.stretched ?? [], secondary: e?.secondary ?? m?.worked ?? [],
                        mirrored: ProcessInfo.processInfo.environment["MIRROR"] != nil, oneSide: m?.perSide ?? ExerciseCatalog.oneSideFigure.contains(e?.id ?? ""), body: body)
    guard let motion = f.motion else { print("NO MOTION \(a[2])"); exit(1) }
    print("LOADED in \(String(format: "%.2f", Date().timeIntervalSince(t0))) s, \(motion.frames) frames")
    let turns = (a.count > 5 ? a[5] : "view,90,200").split(separator: ",").compactMap { $0 == "view" ? (ProcessInfo.processInfo.environment["MIRROR"] != nil ? -motion.view : motion.view) : Double($0) }
    let parts = a[3].split(separator: ",").compactMap { $0 == "peak" ? motion.peak : Double($0) }
    let r = SCNRenderer(device: MTLCreateSystemDefaultDevice(), options: nil)
    r.scene = f.scene; r.pointOfView = f.camera
    let sheet = NSImage(size: NSSize(width: w * turns.count, height: px * parts.count))
    sheet.lockFocus()
    let fit = f.fit(aspect: 0.75)
    for (row, part) in parts.enumerated() { f.show(at: part * (motion.seconds - 1 / motion.fps)); for (k, t) in turns.enumerated() {
        f.look(turn: t, height: 8, distance: fit.distance, target: fit.target)
        r.snapshot(atTime: 0, with: CGSize(width: w * 2, height: px * 2), antialiasingMode: .multisampling4X)
            .draw(in: NSRect(x: w * k, y: px * (parts.count - 1 - row), width: w, height: px))
    } }
    sheet.unlockFocus()
    let rep = NSBitmapImageRep(data: sheet.tiffRepresentation!)!
    try! rep.representation(using: .png, properties: [:])!.write(to: URL(fileURLWithPath: a[4]))
    print("SAVED \(a[4])")
}
