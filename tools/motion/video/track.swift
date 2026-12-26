// Finds the joints of the person in each picture of a video with Apple Vision (free, on this Mac, no network).
// Usage: track <video> <out.json> [start seconds] [end seconds] [flat]        Build: see follow.sh
// flat = only the fast 2D points. The 3D points need about 0.4 s for each picture.
// out: {fps, width, height, frames: [{t, p2: {joint: [x, y, confidence]}, p3: {joint: [x, y, z]}, i3: {joint: [x, y]}, tall: metres}]}
// p2 and i3 (the 3D joints in the picture) in pixels from the top left; p3 in metres, relative to the camera (not to the pelvis).
import AVFoundation
import Vision

let a = CommandLine.arguments
let asset = AVURLAsset(url: URL(fileURLWithPath: a[1])), from = a.count > 3 ? Double(a[3])! : 0, to = a.count > 4 ? Double(a[4]) ?? 1e9 : 1e9
let track = try await asset.loadTracks(withMediaType: .video)[0], fps = try await track.load(.nominalFrameRate)
let flatOnly = a.last == "flat"
let reader = try AVAssetReader(asset: asset), output = AVAssetReaderTrackOutput(track: track, outputSettings: [kCVPixelBufferPixelFormatTypeKey as String: kCVPixelFormatType_32BGRA])
reader.add(output); reader.startReading()
var frames: [[String: Any]] = [], width = 0, height = 0
while let s = output.copyNextSampleBuffer() {
    let t = CMSampleBufferGetPresentationTimeStamp(s).seconds
    guard t >= from, t <= to, let image = CMSampleBufferGetImageBuffer(s) else { continue }
    width = CVPixelBufferGetWidth(image); height = CVPixelBufferGetHeight(image)
    let flat = VNDetectHumanBodyPoseRequest(), deep = VNDetectHumanBodyPose3DRequest()
    try VNImageRequestHandler(cvPixelBuffer: image).perform(flatOnly ? [flat] : [flat, deep])
    var p2: [String: [Double]] = [:], p3: [String: [Double]] = [:]
    // the largest person
    let people = (flat.results ?? []).map { o in (o, (try? o.recognizedPoints(.all)) ?? [:]) }
    if let best = people.max(by: { size($0.1) < size($1.1) })?.1 {
        for (k, p) in best where p.confidence > 0.05 { p2[k.rawValue.rawValue] = [p.location.x * Double(width), (1 - p.location.y) * Double(height), Double(p.confidence)] }
    }
    var i3: [String: [Double]] = [:], tall = 0.0
    if !flatOnly, let o = deep.results?.first {
        tall = Double(o.bodyHeight)
        for k in o.availableJointNames {
            if let m = try? o.cameraRelativePosition(k) { p3[k.rawValue.rawValue] = [Double(m.columns.3.x), Double(m.columns.3.y), Double(m.columns.3.z)] }
            if let q = try? o.pointInImage(k) { i3[k.rawValue.rawValue] = [q.x * Double(width), (1 - q.y) * Double(height)] }
        }
    }
    frames.append(["t": t, "p2": p2, "p3": p3, "i3": i3, "tall": tall])
}
func size(_ p: [VNHumanBodyPoseObservation.JointName: VNRecognizedPoint]) -> Double {
    let y = p.values.filter { $0.confidence > 0.2 }.map(\.location.y); return (y.max() ?? 0) - (y.min() ?? 0)
}
try JSONSerialization.data(withJSONObject: ["fps": fps, "width": width, "height": height, "frames": frames], options: .sortedKeys).write(to: URL(fileURLWithPath: a[2]))
print("TRACK \(frames.count) pictures at \(fps) per second, \(width) x \(height), joints in the first: \((frames.first?["p2"] as? [String: Any])?.count ?? 0) flat, \((frames.first?["p3"] as? [String: Any])?.count ?? 0) deep")
