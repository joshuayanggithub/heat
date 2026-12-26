import HeatCore
import SceneKit
import SwiftUI

/// Tells when its size changes, so that the camera can show the full figure.
final class SizedSceneView: SCNView {
    var sized: (() -> Void)?
    private var old = CGSize.zero
    override func layoutSubviews() { super.layoutSubviews(); if bounds.size != old { old = bounds.size; sized?() } }
}

/// Shows one body. Drag turns it, a pinch zooms, a double tap shows the front again.
struct BodyFigureView: UIViewRepresentable {
    let shape: BodyShape
    @Binding var turn: Double

    func makeUIView(context: Context) -> SCNView {
        let v = SizedSceneView(), s = BodyScene(shape), c = context.coordinator
        s.ready = { [weak c] in c?.place() }; c.scene = s; c.canvas = v; c.shown = shape
        v.sized = { [weak c] in c?.place() }
        v.scene = s.scene; v.pointOfView = s.camera; v.antialiasingMode = .multisampling4X
        v.rendersContinuously = false; v.backgroundColor = .clear
        let pan = UIPanGestureRecognizer(target: c, action: #selector(Coordinator.pan)); pan.delegate = c; v.addGestureRecognizer(pan)
        v.addGestureRecognizer(UIPinchGestureRecognizer(target: c, action: #selector(Coordinator.pinch)))
        let tap = UITapGestureRecognizer(target: c, action: #selector(Coordinator.reset)); tap.numberOfTapsRequired = 2; v.addGestureRecognizer(tap)
        v.isAccessibilityElement = true; v.accessibilityIdentifier = "body-figure"; v.accessibilityLabel = "3D figure of the body"
        c.place(); return v
    }
    func updateUIView(_ v: SCNView, context: Context) {
        let c = context.coordinator; c.view = self
        if c.shown != shape { c.shown = shape; c.scene?.show(shape) }
        c.place()
    }
    func makeCoordinator() -> Coordinator { Coordinator(self) }

    @MainActor final class Coordinator: NSObject, UIGestureRecognizerDelegate {
        var view: BodyFigureView, scene: BodyScene?, shown: BodyShape?
        weak var canvas: SCNView?
        private var zoom = 1.0, startZoom = 1.0, startTurn = 0.0
        init(_ v: BodyFigureView) { view = v }
        func place() {
            let s = canvas?.bounds.size ?? .zero
            scene?.look(turn: view.turn, zoom: zoom, aspect: s.height > 0 ? s.width / s.height : 0.7)
        }
        @objc func pan(_ g: UIPanGestureRecognizer) {
            if g.state == .began { startTurn = view.turn }
            view.turn = startTurn - Double(g.translation(in: g.view).x) * 0.6; place()
        }
        @objc func pinch(_ g: UIPinchGestureRecognizer) {
            if g.state == .began { startZoom = zoom }
            zoom = min(3, max(1, startZoom * Double(g.scale))); place()
        }
        @objc func reset() { zoom = 1; view.turn = 0; place() }
        /// An up or down movement scrolls the page.
        func gestureRecognizerShouldBegin(_ g: UIGestureRecognizer) -> Bool {
            guard let p = g as? UIPanGestureRecognizer else { return true }
            let v = p.velocity(in: p.view); return abs(v.x) > abs(v.y)
        }
    }
}

/// The figure of the Body tab: now, the goal, or both; and a slider through the measured days.
struct BodyFigurePanel: View {
    enum Mode: String, CaseIterable, Identifiable { case now = "Body", dates = "Dates", goal = "Goal", both = "Both"; var id: String { rawValue } }
    let log: BodyLog
    @State private var ready = false
    @State private var turn = 0.0
    @State private var mode = Mode.now
    /// Position in `log.entries`; nil = the newest.
    @State private var day: Double?

    var last: Double { Double(max(0, log.entries.count - 1)) }
    var state: BodyEntry {
        guard let day, log.entries.indices.contains(Int(day.rounded())) else { return log.state() }
        return log.state(at: log.entries[Int(day.rounded())].date)
    }
    var now: BodyShape { BodyShape(state, sex: log.sex, heightCm: log.heightCm) }
    var goal: BodyShape? { log.goal.map { BodyShape.goal($0, now: log.state(), sex: log.sex, heightCm: log.heightCm) } }

    var modes: [Mode] { Mode.allCases.filter { $0 == .now || ($0 == .dates ? log.entries.count > 1 : log.goal != nil) } }

    var body: some View {
        let shown = modes.contains(mode) ? mode : .now
        VStack(spacing: 10) {
            HStack(spacing: 0) {
                if !ready { ProgressView().tint(.white).frame(maxWidth: .infinity) } else {
                    if shown != .goal { figure(now, shown == .both || shown == .dates ? state.date.formatted(date: .abbreviated, time: .omitted) : nil).id("now") }
                    if shown == .dates {
                        figure(BodyShape(log.state(), sex: log.sex, heightCm: log.heightCm), "Newest: " + log.state().date.formatted(date: .abbreviated, time: .omitted)).id("newest")
                    }
                    if shown == .goal || shown == .both, let goal { figure(goal, shown == .both ? "Goal" : nil).id("goal") }
                }
            }
            .frame(height: 400).background(Color(red: 0.10, green: 0.11, blue: 0.135))
            VStack(spacing: 8) {
                if modes.count > 1 {
                    Picker("Figure", selection: $mode) { ForEach(modes) { Text($0.rawValue).tag($0) } }
                        .pickerStyle(.segmented).accessibilityIdentifier("body-figure-mode")
                        .onChange(of: mode) { _, m in day = m == .dates ? 0 : nil }        // Dates starts with the oldest day; the others with the newest
                }
                if log.entries.count > 1, shown != .goal {
                    HStack {
                        Text(state.date.formatted(date: .abbreviated, time: .omitted)).font(.caption.monospacedDigit()).frame(width: 92, alignment: .leading)
                        Slider(value: Binding(get: { min(day ?? last, last) }, set: { day = $0 == last ? nil : $0 }), in: 0...last, step: 1)
                            .accessibilityLabel("Measured day").accessibilityIdentifier("body-day")
                    }
                }
                Text(note).font(.caption).foregroundStyle(.secondary).frame(maxWidth: .infinity, alignment: .leading).accessibilityIdentifier("body-figure-note")
            }
            .padding(.horizontal).padding(.bottom, 10)
        }
        .task { await BodyModel.load(); ready = true }
    }

    func figure(_ s: BodyShape, _ title: String?) -> some View {
        BodyFigureView(shape: s, turn: $turn)
            .overlay(alignment: .top) { if let title { Text(title).font(.caption.weight(.semibold)).foregroundStyle(.white).padding(.top, 8) } }
    }
    var note: String {
        let s = now, missing = [s.guessedHeight ? "height" : nil, s.guessedMuscle && !s.guessedHeight ? "weight" : nil, s.guessedFat ? "body fat" : nil].compactMap { $0 }
        let base = "Estimated from your numbers, not a picture of you."
        guard log.ownShape != nil else { return base + " Add your height and weight, and the animations use your body too." }
        return base + " The animations use it too." + (missing.isEmpty ? "" : " Add \(missing.formatted(.list(type: .and))) to make it better.")
    }
}
