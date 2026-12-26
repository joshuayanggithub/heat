import HeatCore
import SceneKit
import SwiftUI
import UIKit

/// The figure on a page: it plays the movement; a drag turns it, a pinch zooms, a double tap goes back to the first view.
struct FigureView: UIViewRepresentable {
    let motionID: String?
    let primary: [Muscle], secondary: [Muscle]
    var mirrored = false
    /// Colour only the side that stretches or works.
    var oneSide = false
    /// The user's body; nil = the standard figure. Give the view a new id when it changes.
    var figureBody: FigureBody?
    /// Degrees; the page sets it with its Front, Side and Back buttons. nil: the best view of this movement.
    @Binding var turn: Double?
    /// nil: plays by itself. A value: shows this part of the movement (0 to 1).
    var hold: Double?
    var speed = 1.0
    /// Tells the page which part of the movement (0 to 1) shows now.
    var moved: ((Double) -> Void)?

    func makeCoordinator() -> Coordinator { Coordinator(self) }

    func makeUIView(context: Context) -> SCNView {
        let v = SCNView()
        let s = FigureScene(motionID: motionID, primary: primary, secondary: secondary, mirrored: mirrored, oneSide: oneSide, body: figureBody)
        context.coordinator.figure = s; context.coordinator.canvas = v
        v.scene = s.scene; v.pointOfView = s.camera
        v.antialiasingMode = .multisampling4X
        v.backgroundColor = .clear
        v.isAccessibilityElement = true
        v.accessibilityIdentifier = "figure"
        v.addGestureRecognizer({ let g = UIPanGestureRecognizer(target: context.coordinator, action: #selector(Coordinator.pan)); g.delegate = context.coordinator; return g }())
        v.addGestureRecognizer(UIPinchGestureRecognizer(target: context.coordinator, action: #selector(Coordinator.pinch)))
        v.addGestureRecognizer({ let g = UITapGestureRecognizer(target: context.coordinator, action: #selector(Coordinator.reset)); g.numberOfTapsRequired = 2; return g }())
        context.coordinator.start()
        context.coordinator.place()
        return v
    }

    func updateUIView(_ v: SCNView, context: Context) {
        context.coordinator.view = self
        context.coordinator.place()
        v.accessibilityLabel = "Moving figure" + (primary.isEmpty ? "" : ". Main muscles: " + primary.map(\.title).joined(separator: ", "))
    }

    static func dismantleUIView(_ v: SCNView, coordinator: Coordinator) { coordinator.stop() }

    @MainActor
    final class Coordinator: NSObject, UIGestureRecognizerDelegate {
        var view: FigureView
        var figure: FigureScene?
        weak var canvas: UIView?
        private var link: CADisplayLink?, lastSize = CGSize.zero, told = 0.0
        private var time = 0.0, last = 0.0, height = 8.0, zoom = 1.0, startTurn = 0.0, startHeight = 0.0, startZoom = 0.0
        init(_ v: FigureView) { view = v }

        var turnNow: Double {
            if let t = view.turn { return t }
            let t = figure?.motion?.view ?? 30; return view.mirrored ? -t : t
        }
        func start() {
            link = CADisplayLink(target: self, selector: #selector(step))
            link?.preferredFrameRateRange = CAFrameRateRange(minimum: 24, maximum: 60, preferred: 30)
            link?.add(to: .main, forMode: .common)
        }
        func stop() { link?.invalidate(); link = nil }

        @objc func step(_ l: CADisplayLink) {
            defer { last = l.timestamp }
            guard canvas?.window != nil else { return }           // not on the screen
            if let b = canvas?.bounds.size, b != lastSize { lastSize = b; place() }
            guard let m = figure?.motion else { return }
            if let h = view.hold { time = h * (m.seconds - 1 / m.fps) } else if last > 0 { time = (time + (l.timestamp - last) * view.speed).truncatingRemainder(dividingBy: m.seconds) }
            figure?.show(at: time)
            if view.hold == nil, let moved = view.moved, abs(l.timestamp - told) > 0.1 { told = l.timestamp; moved(time / m.seconds) }
        }
        func place() {
            guard let figure else { return }
            let size = canvas?.bounds.size ?? .zero, f = figure.fit(aspect: size.height > 0 ? size.width / size.height : 0.75)
            figure.look(turn: turnNow, height: height, distance: f.distance / zoom, target: f.target)
        }

        /// Up and down scrolls the page; only a sideways drag turns the figure.
        func gestureRecognizerShouldBegin(_ g: UIGestureRecognizer) -> Bool {
            guard let p = g as? UIPanGestureRecognizer else { return true }
            let v = p.velocity(in: p.view); return abs(v.x) > abs(v.y)
        }
        @objc func pan(_ g: UIPanGestureRecognizer) {
            if g.state == .began { startTurn = turnNow; startHeight = height }
            let t = g.translation(in: g.view)
            height = min(60, max(-10, startHeight + t.y * 0.25)); view.turn = startTurn - t.x * 0.5
            place()
        }
        @objc func pinch(_ g: UIPinchGestureRecognizer) {
            if g.state == .began { startZoom = zoom }
            zoom = min(4, max(0.7, startZoom * Double(g.scale))); place()
        }
        @objc func reset() { height = 8; zoom = 1; view.turn = nil; place() }
    }
}

private struct FigureSize: ViewModifier {
    let compact: Bool
    func body(content: Content) -> some View {
        if compact { content.frame(maxWidth: .infinity).frame(height: 270) } else { content.aspectRatio(0.86, contentMode: .fit) }
    }
}

/// Loads the user's body for the animations; nil while it loads, without measurements, or when the user wants the standard figure.
struct OwnFigure<Content: View>: View {
    @EnvironmentObject private var bodyLog: BodyStore
    @AppStorage("figureMyBody") private var mine = true
    var mirrored = false
    @ViewBuilder let content: (FigureBody?) -> Content
    @State private var made: FigureBody?
    @State private var ready = false

    var body: some View {
        let own = mine ? bodyLog.log.ownShape : nil, wanted = mirrored ? own?.mirrored : own
        ZStack {
            if ready { content(made).id(made.map(ObjectIdentifier.init)) } else { ProgressView().tint(.white).frame(maxWidth: .infinity, maxHeight: .infinity) }
        }
        .task(id: wanted) {
            await FigureModel.load()
            if let wanted { await BodyModel.load(); let b = await FigureBody.load(wanted); if !Task.isCancelled { made = b } } else { made = nil }
            ready = true
        }
    }
}

/// The figure with its controls: views, slow, and a slider to go through the movement by hand.
struct FigurePanel: View {
    let id: String, name: String
    let primary: [Muscle], secondary: [Muscle]
    var mirrored = false
    /// Colour only the side that stretches or works.
    var oneSide = false
    var compact = false
    @EnvironmentObject private var bodyLog: BodyStore
    @AppStorage("figureMyBody") private var mine = true
    @State private var turn: Double?
    @State private var slow = false
    @State private var playing = true
    @State private var part = 0.0

    static func has(_ id: String) -> Bool { FigureMotion.exists(id) }

    var body: some View {
        VStack(spacing: 8) {
            ZStack {
                Color(red: 0.10, green: 0.11, blue: 0.135)
                OwnFigure(mirrored: mirrored) { own in
                    FigureView(motionID: id, primary: primary, secondary: secondary, mirrored: mirrored, oneSide: oneSide, figureBody: own, turn: $turn,
                               hold: playing ? nil : part, speed: slow ? 0.4 : 1, moved: { part = $0 })
                }
            }
            .modifier(FigureSize(compact: compact))
            .accessibilityElement(children: .contain)
            .accessibilityLabel("Animation of \(name)")
            if !compact {
                HStack(spacing: 8) {
                    Button { playing.toggle() } label: { Image(systemName: playing ? "pause.fill" : "play.fill").frame(width: 44, height: 44).contentShape(Rectangle()) }
                        .accessibilityLabel(playing ? "Pause" : "Play").accessibilityIdentifier("figure-play")
                    Slider(value: Binding(get: { part }, set: { part = $0; playing = false }), in: 0...1)
                        .accessibilityLabel("Part of the movement").accessibilityIdentifier("figure-slider")
                    Toggle("Slow", isOn: $slow).toggleStyle(.button).accessibilityIdentifier("figure-slow")
                }
                .padding(.horizontal)
                HStack(spacing: 4) {
                    view("Best", nil); view("Front", 0); view("Side", 90); view("Back", 180)
                    Spacer()
                    if bodyLog.log.ownShape != nil {
                        Toggle("My body", isOn: $mine).toggleStyle(.button).font(.subheadline).accessibilityIdentifier("figure-my-body")
                            .accessibilityHint("Shows the figure with your measurements from the Body tab")
                    } else { Text("Drag to turn").font(.caption).foregroundStyle(.secondary) }
                }
                .padding(.horizontal).padding(.bottom, 10)
            }
        }
        .buttonStyle(.borderless)
        .onAppear { if !compact, UIAccessibility.isReduceMotionEnabled { playing = false } }      // the play button and the slider still work
    }

    func view(_ title: String, _ to: Double?) -> some View {
        Button { turn = to } label: { Text(title).font(.subheadline.weight(turn == to ? .semibold : .regular)).frame(minWidth: 40, minHeight: 44).contentShape(Rectangle()) }
            .foregroundStyle(turn == to ? Palette.accent : .secondary).accessibilityAddTraits(turn == to ? .isSelected : []).accessibilityIdentifier("figure-\(title.lowercased())")
    }
}

#if DEBUG
/// `-figure squat [-figure-at 0.44]`: three views of one moment, for a picture that is compared with the Blender still.
/// `-figure squat -figure-play`: one large view that moves, for the GIFs of the README.
struct FigureCheck: View {
    static var requested: String? { value("-figure") }
    static func value(_ key: String) -> String? {
        let a = ProcessInfo.processInfo.arguments
        guard let i = a.firstIndex(of: key), i + 1 < a.count else { return nil }
        return a[i + 1]
    }
    let id: String
    var body: some View {
        let e = ExerciseCatalog.exercise(id), m = MobilityCatalog.move(id)
        let main = e?.primary ?? m?.stretched ?? [], help = e?.secondary ?? m?.worked ?? []
        if ProcessInfo.processInfo.arguments.contains("-figure-play") {
            FigureView(motionID: id, primary: main, secondary: help, oneSide: m?.perSide ?? false, turn: .constant(nil))
                .aspectRatio(1 / 1.3, contentMode: .fit).frame(maxWidth: .infinity, maxHeight: .infinity)
                .background(Color(red: 0.10, green: 0.11, blue: 0.135)).ignoresSafeArea()
        } else {
            VStack(spacing: 2) {
                ForEach([30.0, 90, 206], id: \.self) { t in
                    FigureView(motionID: id, primary: main, secondary: help,
                               turn: .constant(t), hold: Double(Self.value("-figure-at") ?? "0") ?? 0)
                }
            }
            .ignoresSafeArea()
        }
    }
}
#endif
