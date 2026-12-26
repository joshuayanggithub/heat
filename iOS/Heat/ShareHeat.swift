import HeatCore
import MapKit
import SwiftUI

/// Share the heatmap as an image: the satellite photo of the field with the heat on it, the field outline, and a
/// line with the key numbers. Made on the phone (MKMapSnapshotter); nothing is uploaded until the user shares it.
struct ShareHeatButton: View {
    let a: GameAnalysis
    let title: String
    @State private var image: Image?
    @State private var making = false

    var body: some View {
        Group {
            if let image {
                ShareLink(item: image, preview: SharePreview("\(title) heatmap", image: image)) {
                    Image(systemName: "square.and.arrow.up")
                }
                .accessibilityLabel("Share heatmap image")
            } else {
                Button { Task { await make() } } label: {
                    if making { ProgressView() } else { Image(systemName: "square.and.arrow.up") }
                }
                .accessibilityLabel("Make heatmap image to share")
            }
        }
        .accessibilityIdentifier("share-heat")
    }

    @MainActor func make() async {
        making = true
        defer { making = false }
        if let ui = try? await HeatImage.render(a, title: title) { image = Image(uiImage: ui) }
    }
}

enum HeatImage {
    /// 1080 × 1350 (4:5), satellite + heat + outline + caption.
    @MainActor static func render(_ a: GameAnalysis, title: String) async throws -> UIImage {
        let heat = HeatOverlay(analysis: a)
        var rect = heat.boundingMapRect
        for p in a.fieldMatch.outline.map({ MKMapPoint(coordinate(a.frame.unproject($0))) }) {
            rect = rect.union(MKMapRect(origin: p, size: MKMapSize(width: 0, height: 0)))
        }
        rect = rect.insetBy(dx: -rect.width * 0.08, dy: -rect.height * 0.08)
        let size = CGSize(width: 1080, height: 1350), mapH: CGFloat = 1170
        // match the map rect to the image's map area aspect
        let want = size.width / mapH
        if rect.width / rect.height < want {
            rect = rect.insetBy(dx: -(rect.height * want - rect.width) / 2, dy: 0)
        } else {
            rect = rect.insetBy(dx: 0, dy: -(rect.width / want - rect.height) / 2)
        }
        let opts = MKMapSnapshotter.Options()
        opts.preferredConfiguration = MKImageryMapConfiguration(elevationStyle: .flat)
        opts.region = MKCoordinateRegion(rect)
        opts.size = CGSize(width: size.width, height: mapH)
        opts.scale = 3
        opts.pointOfInterestFilter = .excludingAll
        let shot = try await MKMapSnapshotter(options: opts).start()
        let fmt = UIGraphicsImageRendererFormat(); fmt.scale = 1
        return UIGraphicsImageRenderer(size: size, format: fmt).image { ctx in
            let cg = ctx.cgContext
            UIColor.black.setFill(); cg.fill(CGRect(origin: .zero, size: size))
            // The snapshotter may not zoom in as far as asked (satellite has a zoom limit): crop the wanted area
            // out of what came back and scale it to fill the image.
            let q0 = shot.point(for: MKMapPoint(x: rect.minX, y: rect.minY).coordinate)
            let q1 = shot.point(for: MKMapPoint(x: rect.maxX, y: rect.maxY).coordinate)
            let sx = size.width / max(1, q1.x - q0.x), sy = mapH / max(1, q1.y - q0.y)
            func at(_ p: CGPoint) -> CGPoint { CGPoint(x: (p.x - q0.x) * sx, y: (p.y - q0.y) * sy) }
            cg.saveGState()
            cg.clip(to: CGRect(x: 0, y: 0, width: size.width, height: mapH))
            cg.interpolationQuality = .high
            shot.image.draw(in: CGRect(x: -q0.x * sx, y: -q0.y * sy,
                                       width: shot.image.size.width * sx, height: shot.image.size.height * sy))
            // heat
            if let img = heat.image {
                let o = heat.boundingMapRect
                let p0 = at(shot.point(for: MKMapPoint(x: o.minX, y: o.minY).coordinate))
                let p1 = at(shot.point(for: MKMapPoint(x: o.maxX, y: o.maxY).coordinate))
                cg.saveGState()
                cg.interpolationQuality = .high
                cg.translateBy(x: p0.x, y: p1.y); cg.scaleBy(x: 1, y: -1)
                cg.draw(img, in: CGRect(x: 0, y: 0, width: p1.x - p0.x, height: p1.y - p0.y))
                cg.restoreGState()
            }
            // field outline
            // the fields played on: both when the player moved fields, else the matched (or GPS, dashed) outline
            let gpsOnly: Bool = { if case .gps = a.fieldMatch.source { return true }; return false }()
            let outlines = gpsOnly && a.fieldsUsed.count >= 2 ? a.fieldsUsed.map(\.outline) : [a.fieldMatch.outline]
            cg.setStrokeColor(UIColor.white.withAlphaComponent(0.9).cgColor); cg.setLineWidth(4)
            if gpsOnly && a.fieldsUsed.count < 2 { cg.setLineDash(phase: 0, lengths: [14, 10]) }
            for o in outlines {
                let pts = o.map { at(shot.point(for: coordinate(a.frame.unproject($0)))) }
                if pts.count >= 3 { cg.addLines(between: pts + [pts[0]]); cg.strokePath() }
            }
            cg.restoreGState()
            // map attribution stays on the image
            let credit = NSAttributedString(string: "Imagery: Apple Maps", attributes: [
                .font: UIFont.systemFont(ofSize: 20, weight: .medium), .foregroundColor: UIColor.white.withAlphaComponent(0.8),
                .shadow: { let sh = NSShadow(); sh.shadowBlurRadius = 3; sh.shadowColor = UIColor.black; return sh }()])
            credit.draw(at: CGPoint(x: 20, y: mapH - 36))
            // caption
            let km = String(format: "%.2f km", a.distance / 1000)
            let mins = "\(Int(a.duration / 60)) min"
            let line1 = NSAttributedString(string: title, attributes: [
                .font: UIFont.systemFont(ofSize: 52, weight: .bold), .foregroundColor: UIColor.white])
            let line2 = NSAttributedString(string: "\(mins)  ·  \(km)  ·  top \(kmh(a.topSpeed))", attributes: [
                .font: UIFont.monospacedDigitSystemFont(ofSize: 34, weight: .medium),
                .foregroundColor: UIColor.white.withAlphaComponent(0.75)])
            line1.draw(at: CGPoint(x: 48, y: mapH + 22))
            line2.draw(at: CGPoint(x: 48, y: mapH + 92))
            let mark = NSAttributedString(string: "Heat", attributes: [
                .font: UIFont.systemFont(ofSize: 34, weight: .heavy), .foregroundColor: UIColor(Palette.flame)])
            mark.draw(at: CGPoint(x: size.width - 48 - mark.size().width, y: mapH + 30))
        }
    }
}
