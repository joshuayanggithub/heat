import HeatCore
import MapKit
import SwiftUI

enum MapMode: String, CaseIterable, Identifiable {
    case heat = "Heat", runs = "Runs", replay = "Replay", path = "Path"
    var id: String { rawValue }
}

/// The game on Apple's satellite imagery. Everything is drawn at its real place on the ground, from the GPS points:
/// heat (time spent), runs (coloured by speed), a replay of the game, or the raw path. The field outline is the
/// mapped field when one was found, dashed when it comes only from the GPS rectangle.
struct SatelliteHeatMap: UIViewRepresentable {
    let analysis: GameAnalysis
    var mode: MapMode = .heat
    /// Replay: game time (seconds from the first sample) to show.
    var replayTime: Double = 0

    func makeCoordinator() -> Coordinator { Coordinator() }

    func makeUIView(context: Context) -> MKMapView {
        let map = MKMapView()
        map.delegate = context.coordinator
        map.preferredConfiguration = MKImageryMapConfiguration(elevationStyle: .flat)
        map.isPitchEnabled = false
        map.showsCompass = true
        map.pointOfInterestFilter = .excludingAll
        apply(to: map, context.coordinator)
        return map
    }

    /// Changes when the analysis does (a field found after a lookup): then heat, outline and framing are redone.
    var analysisKey: String { "\(analysis.fieldMatch.source)|\(analysis.samples.count)|\(analysis.mapHeatmap.cols)x\(analysis.mapHeatmap.rows)" }

    private func frame(_ map: MKMapView, heat: HeatOverlay) {
        var rect = heat.boundingMapRect
        let outline = analysis.fieldMatch.outline.map { MKMapPoint(coordinate(analysis.frame.unproject($0))) }
        for p in outline { rect = rect.union(MKMapRect(origin: p, size: MKMapSize(width: 0, height: 0))) }
        map.setVisibleMapRect(rect, edgePadding: UIEdgeInsets(top: 28, left: 20, bottom: 28, right: 20), animated: false)
    }

    func updateUIView(_ map: MKMapView, context: Context) { apply(to: map, context.coordinator) }

    private func apply(to map: MKMapView, _ c: Coordinator) {
        if c.analysisKey != analysisKey {
            c.analysisKey = analysisKey
            let heat = HeatOverlay(analysis: analysis)
            c.heat = heat
            c.shownMode = nil                   // redraw all overlays
            frame(map, heat: heat)
        }
        if c.shownMode != mode {
            c.shownMode = mode
            map.removeOverlays(map.overlays)
            c.trail = nil
            let outline = analysis.fieldMatch.outline.map { coordinate(analysis.frame.unproject($0)) }
            let gpsOnly: Bool = { if case .gps = analysis.fieldMatch.source { return true }; return false }()
            // moved fields: draw each field played on, not the box around them
            let used = analysis.fieldsUsed
            if gpsOnly && used.count >= 2 {
                for u in used {
                    let pts = u.outline.map { coordinate(analysis.frame.unproject($0)) }
                    let poly = FieldOutline(coordinates: pts + [pts[0]], count: pts.count + 1)
                    map.addOverlay(poly, level: .aboveLabels)
                }
            } else if outline.count >= 3 && !(gpsOnly && analysis.sport == .run) {
                let poly = FieldOutline(coordinates: outline + [outline[0]], count: outline.count + 1)
                poly.mapped = { if case .mapped = analysis.fieldMatch.source { return true }; return false }()
                map.addOverlay(poly, level: .aboveLabels)
            }
            switch mode {
            case .heat:
                if let heat = c.heat { map.addOverlay(heat, level: .aboveLabels) }
            case .runs:
                // faint path for context, then each run coloured by its top speed, long runs thicker
                map.addOverlay(pathLine(faint: true), level: .aboveLabels)
                for r in analysis.runs {
                    let pts = analysis.samples.filter { $0.t >= r.start && $0.t <= r.end }
                        .map { coordinate(analysis.frame.unproject($0.p)) }
                    guard pts.count >= 2 else { continue }
                    let line = RunLine(coordinates: pts, count: pts.count)
                    line.topSpeed = r.topSpeed; line.isLong = r.isLong || r.courtLength
                    map.addOverlay(line, level: .aboveLabels)
                }
            case .replay:
                map.addOverlay(pathLine(faint: true), level: .aboveLabels)
            case .path:
                map.addOverlay(pathLine(faint: false), level: .aboveLabels)
            }
        }
        if mode == .replay { showReplay(on: map, c) } else if let dot = c.dot { map.removeAnnotation(dot); c.dot = nil }
    }

    private func pathLine(faint: Bool) -> PathLine {
        let coords = analysis.samples.map { coordinate(analysis.frame.unproject($0.p)) }
        let l = PathLine(coordinates: coords, count: coords.count)
        l.faint = faint
        return l
    }

    /// The player at `replayTime` and the last 20 s behind them.
    private func showReplay(on map: MKMapView, _ c: Coordinator) {
        let s = analysis.samples
        guard let t0 = s.first?.t else { return }
        let t = t0 + replayTime
        let i = s.lastIndex { $0.t <= t } ?? 0
        let here = coordinate(analysis.frame.unproject(s[i].p))
        if c.dot == nil { let d = MKPointAnnotation(); c.dot = d; map.addAnnotation(d) }
        c.dot?.coordinate = here
        if let old = c.trail { map.removeOverlay(old) }
        let tail = s[max(0, i - 20)...i].map { coordinate(analysis.frame.unproject($0.p)) }
        if tail.count >= 2 {
            let trail = TrailLine(coordinates: tail, count: tail.count)
            c.trail = trail
            map.addOverlay(trail, level: .aboveLabels)
        }
    }

    final class Coordinator: NSObject, MKMapViewDelegate {
        var heat: HeatOverlay?
        var shownMode: MapMode?
        var analysisKey: String?
        var dot: MKPointAnnotation?
        var trail: TrailLine?

        func mapView(_ mapView: MKMapView, rendererFor overlay: MKOverlay) -> MKOverlayRenderer {
            switch overlay {
            case let h as HeatOverlay: return HeatRenderer(overlay: h)
            case let f as FieldOutline:
                let r = MKPolylineRenderer(polyline: f)
                r.strokeColor = UIColor.white.withAlphaComponent(0.9); r.lineWidth = 2
                if !f.mapped { r.lineDashPattern = [6, 5] }
                return r
            case let l as RunLine:
                let r = MKPolylineRenderer(polyline: l)
                r.strokeColor = Palette.speedColor(l.topSpeed)
                r.lineWidth = l.isLong ? 5 : 3; r.lineCap = .round; r.lineJoin = .round
                return r
            case let l as TrailLine:
                let r = MKPolylineRenderer(polyline: l)
                r.strokeColor = UIColor(Palette.flame); r.lineWidth = 4; r.lineCap = .round
                return r
            case let l as PathLine:
                let r = MKPolylineRenderer(polyline: l)
                r.strokeColor = UIColor.white.withAlphaComponent(l.faint ? 0.28 : 0.75)
                r.lineWidth = l.faint ? 1 : 1.5
                return r
            default: return MKOverlayRenderer(overlay: overlay)
            }
        }

        func mapView(_ mapView: MKMapView, viewFor annotation: MKAnnotation) -> MKAnnotationView? {
            let v = mapView.dequeueReusableAnnotationView(withIdentifier: "dot")
                ?? MKAnnotationView(annotation: annotation, reuseIdentifier: "dot")
            v.annotation = annotation
            let size: CGFloat = 16
            v.frame = CGRect(x: 0, y: 0, width: size, height: size)
            v.backgroundColor = UIColor(Palette.flame)
            v.layer.cornerRadius = size / 2
            v.layer.borderColor = UIColor.white.cgColor
            v.layer.borderWidth = 2.5
            return v
        }
    }
}

final class PathLine: MKPolyline { var faint = false }
final class RunLine: MKPolyline { var topSpeed = 0.0; var isLong = false }
final class TrailLine: MKPolyline {}
final class FieldOutline: MKPolyline { var mapped = true }

func coordinate(_ ll: (lat: Double, lon: Double)) -> CLLocationCoordinate2D {
    CLLocationCoordinate2D(latitude: ll.lat, longitude: ll.lon)
}

/// The heatmap grid as an image covering its real-world rectangle.
final class HeatOverlay: NSObject, MKOverlay {
    let image: CGImage?
    let boundingMapRect: MKMapRect
    var coordinate: CLLocationCoordinate2D { MKMapPoint(x: boundingMapRect.midX, y: boundingMapRect.midY).coordinate }

    init(analysis a: GameAnalysis) {
        let h = a.mapHeatmap, area = a.mapArea
        let sw = a.frame.unproject(XY(area.center.x + h.origin.x, area.center.y + h.origin.y))
        let ne = a.frame.unproject(XY(area.center.x + h.origin.x + Double(h.cols) * h.cell,
                                      area.center.y + h.origin.y + Double(h.rows) * h.cell))
        let nw = MKMapPoint(CLLocationCoordinate2D(latitude: ne.lat, longitude: sw.lon))
        let se = MKMapPoint(CLLocationCoordinate2D(latitude: sw.lat, longitude: ne.lon))
        boundingMapRect = MKMapRect(x: nw.x, y: nw.y, width: se.x - nw.x, height: se.y - nw.y)
        image = Self.render(h)
    }

    /// A smooth gradient image: each grid cell is up-sampled to many pixels with bicubic (Catmull-Rom)
    /// interpolation, so there are no visible squares. Image row 0 is the north edge. Low values fade
    /// smoothly to clear so the ground shows through (no hard edge).
    static func render(_ h: Heatmap) -> CGImage? {
        let maxV = max(h.maxValue, 1e-9)
        let scale = max(1, min(12, 1536 / max(h.cols, h.rows)))
        let W = h.cols * scale, H = h.rows * scale
        func cell(_ c: Int, _ r: Int) -> Double {
            h.value(col: min(max(c, 0), h.cols - 1), row: min(max(r, 0), h.rows - 1)) / maxV
        }
        func cubic(_ p0: Double, _ p1: Double, _ p2: Double, _ p3: Double, _ t: Double) -> Double {
            p1 + 0.5 * t * (p2 - p0 + t * (2 * p0 - 5 * p1 + 4 * p2 - p3 + t * (3 * (p1 - p2) + p3 - p0)))
        }
        func smoothstep(_ a: Double, _ b: Double, _ x: Double) -> Double {
            let k = max(0, min(1, (x - a) / (b - a))); return k * k * (3 - 2 * k)
        }
        // pass 1: along x, for each grid row → rows × W
        var xs = [Double](repeating: 0, count: h.rows * W)
        for r in 0..<h.rows {
            for x in 0..<W {
                let gx = (Double(x) + 0.5) / Double(scale) - 0.5
                let c = Int(gx.rounded(.down)), tx = gx - Double(c)
                xs[r * W + x] = cubic(cell(c - 1, r), cell(c, r), cell(c + 1, r), cell(c + 2, r), tx)
            }
        }
        func xrow(_ r: Int, _ x: Int) -> Double { xs[min(max(r, 0), h.rows - 1) * W + x] }
        // pass 2: along y, then colour
        var px = [UInt8](repeating: 0, count: W * H * 4)
        for y in 0..<H {
            // pixel centre in grid units; grid row 0 is south, image row 0 is north
            let gy = (Double(H - 1 - y) + 0.5) / Double(scale) - 0.5
            let r = Int(gy.rounded(.down)), ty = gy - Double(r)
            for x in 0..<W {
                let v = max(0, min(1, cubic(xrow(r - 1, x), xrow(r, x), xrow(r + 1, x), xrow(r + 2, x), ty)))
                let alpha = 0.85 * smoothstep(0.015, 0.3, v)
                guard alpha > 0.004 else { continue }
                let (red, green, blue) = Palette.heat(v)
                let i = (y * W + x) * 4
                px[i] = UInt8(red * alpha * 255); px[i + 1] = UInt8(green * alpha * 255)
                px[i + 2] = UInt8(blue * alpha * 255); px[i + 3] = UInt8(alpha * 255)
            }
        }
        guard let provider = CGDataProvider(data: Data(px) as CFData) else { return nil }
        return CGImage(width: W, height: H, bitsPerComponent: 8, bitsPerPixel: 32, bytesPerRow: W * 4,
                       space: CGColorSpaceCreateDeviceRGB(),
                       bitmapInfo: CGBitmapInfo(rawValue: CGImageAlphaInfo.premultipliedLast.rawValue),
                       provider: provider, decode: nil, shouldInterpolate: true, intent: .defaultIntent)
    }
}

final class HeatRenderer: MKOverlayRenderer {
    override func draw(_ mapRect: MKMapRect, zoomScale: MKZoomScale, in context: CGContext) {
        guard let o = overlay as? HeatOverlay, let image = o.image else { return }
        let r = rect(for: o.boundingMapRect)
        context.saveGState()
        context.interpolationQuality = .high                       // smooth between cells
        context.translateBy(x: r.minX, y: r.maxY)
        context.scaleBy(x: 1, y: -1)                               // CG draws images y-up; the map is y-down
        context.draw(image, in: CGRect(x: 0, y: 0, width: r.width, height: r.height))
        context.restoreGState()
    }
}
