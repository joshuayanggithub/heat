import Foundation
import HeatCore
import WatchConnectivity

/// The iPhone side of the exchange with the watch (see WatchExchange.swift in HeatCore).
final class PhoneLink: NSObject, WCSessionDelegate {
    static let shared = PhoneLink()
    @MainActor weak var store: StrengthStore?
    @MainActor private weak var mobility: MobilityStore?
    @MainActor private weak var plans: PlanStore?
    @MainActor private var waiting: Task<Void, Never>?

    @MainActor func activate(_ store: StrengthStore, _ mobility: MobilityStore, _ plans: PlanStore) {
        guard WCSession.isSupported(), self.store == nil else { return }
        #if DEBUG
        if !Set(["-strength-test", "-mobility-test", "-plan-test"]).isDisjoint(with: ProcessInfo.processInfo.arguments) { return }       // made-up data stays on the phone
        #endif
        self.store = store; self.mobility = mobility; self.plans = plans
        WCSession.default.delegate = self
        WCSession.default.activate()
    }

    /// Sends the state one second after the last change (typing a set makes several changes).
    @MainActor func send() {
        waiting?.cancel()
        waiting = Task { @MainActor in
            try? await Task.sleep(for: .seconds(1))
            guard !Task.isCancelled, let store, WCSession.isSupported(),
                  WCSession.default.activationState == .activated, WCSession.default.isWatchAppInstalled else { return }
            let e = JSONEncoder(); e.dateEncodingStrategy = .iso8601; e.outputFormatting = .sortedKeys
            guard let data = try? e.encode(store.log.forWatch()) else { return }
            var message = ["log": data]
            if let mobility, let plans {
                message["training"] = try? e.encode(WatchTraining(mobility: mobility.log, plans: plans.log, strength: store.log))
            }
            do { try WCSession.default.updateApplicationContext(message) } catch { print("LINK phone: \(error)") }
        }
    }

    /// A tap on the wrist. It works only while Heat is open on the watch; else the iPhone's own vibration is the signal.
    @MainActor func tapWatch() {
        guard WCSession.isSupported(), WCSession.default.activationState == .activated, WCSession.default.isReachable else { return }
        WCSession.default.sendMessage(["tap": true], replyHandler: nil, errorHandler: nil)
    }

    private func take(_ context: [String: Any]) {
        guard let data = context["sessions"] as? Data else { return }
        let d = JSONDecoder(); d.dateDecodingStrategy = .iso8601
        guard let list = try? d.decode([StrengthSession].self, from: data) else { return }
        let open = (context["open"] as? Data).flatMap { try? d.decode(StrengthSession.self, from: $0) }
        let moves = (context["mobility"] as? Data).flatMap { try? d.decode([MobilitySession].self, from: $0) } ?? []
        let begin = (context["begin"] as? Data).flatMap { try? d.decode(WatchBegin.self, from: $0) }
        Task { @MainActor in
            guard let store = self.store else { return }
            if let begin { self.plans?.change { $0.take(begin) } }          // first the start of the plan day, then its session
            if !moves.isEmpty { await self.mobility?.take(moves) }
            if !list.isEmpty || open != nil || store.log.other != nil { await store.take(list, open: open) }
            if let mobility = self.mobility { self.plans?.check(store.log, mobility.log) }
        }
    }

    func session(_ s: WCSession, activationDidCompleteWith state: WCSessionActivationState, error: Error?) {
        take(s.receivedApplicationContext)
        Task { @MainActor in self.send() }
    }
    func session(_ s: WCSession, didReceiveApplicationContext context: [String: Any]) { take(context) }
    func sessionWatchStateDidChange(_ s: WCSession) { Task { @MainActor in self.send() } }
    func sessionDidBecomeInactive(_ s: WCSession) {}
    func sessionDidDeactivate(_ s: WCSession) { WCSession.default.activate() }
}
