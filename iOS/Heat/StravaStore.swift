import AuthenticationServices
import Foundation
import HeatCore
import Security
import SwiftUI

/// Strava plan B. The rules and formats are in HeatCore (Strava.swift); this class does the network, the sign-in page
/// and the Keychain. NOT TESTED WITH A REAL STRAVA ACCOUNT: there is no API key.
/// Nothing is sent before the user enters a client ID and secret and taps Connect.
@MainActor
final class StravaStore: NSObject, ObservableObject, ASWebAuthenticationPresentationContextProviding {
    @Published var clientID = Keychain.get("strava.id") ?? ""
    @Published var clientSecret = Keychain.get("strava.secret") ?? ""
    @Published private(set) var activities: [StravaActivity] = []
    @Published private(set) var connected = false
    @Published private(set) var busy = false
    @Published var message: String?
    private var session: ASWebAuthenticationSession?

    var config: StravaConfig {
        StravaConfig(clientID: clientID.trimmingCharacters(in: .whitespaces), clientSecret: clientSecret.trimmingCharacters(in: .whitespaces))
    }
    private var tokens: StravaTokens? {
        get { Keychain.get("strava.tokens").flatMap { try? JSONDecoder().decode(StravaTokens.self, from: Data($0.utf8)) } }
        set {
            Keychain.set("strava.tokens", newValue.flatMap { try? JSONEncoder().encode($0) }.map { String(decoding: $0, as: UTF8.self) })
            connected = newValue != nil
        }
    }

    override init() {
        super.init()
        connected = tokens != nil
        #if DEBUG
        // `-strava-example`: one example answer in the Strava format, for the simulator test. No network.
        if ProcessInfo.processInfo.arguments.contains("-strava-example") {
            let start = ISO8601DateFormatter().string(from: Date().addingTimeInterval(-26 * 3600))
            let json = #"[{"id":1,"name":"Example run","sport_type":"Run","start_date":"\#(start)","distance":5020.5,"moving_time":1560,"elapsed_time":1600,"total_elevation_gain":31,"has_heartrate":true,"average_heartrate":152,"max_heartrate":171,"map":{"summary_polyline":"_p~iF~ps|U_ulLnnqC_mqNvxq`@"}}]"#
            activities = (try? StravaAPI.activities(from: Data(json.utf8))) ?? []
        }
        #endif
    }

    nonisolated func presentationAnchor(for session: ASWebAuthenticationSession) -> ASPresentationAnchor {
        MainActor.assumeIsolated {
            UIApplication.shared.connectedScenes.compactMap { ($0 as? UIWindowScene)?.keyWindow }.first ?? ASPresentationAnchor()
        }
    }

    func connect() {
        guard config.isComplete else { return }
        Keychain.set("strava.id", config.clientID); Keychain.set("strava.secret", config.clientSecret)
        let state = UUID().uuidString, config = self.config
        let s = ASWebAuthenticationSession(url: StravaAPI.authorizeURL(config, state: state), callbackURLScheme: "heat") { url, error in
            Task { @MainActor in
                guard let url else {
                    self.message = (error as? ASWebAuthenticationSessionError)?.code == .canceledLogin ? nil : error?.localizedDescription
                    return
                }
                await self.run {
                    let answer = try StravaAPI.code(fromCallback: url, expectedState: state)
                    let data = try await self.send(StravaAPI.tokenRequest(config, code: answer.code))
                    let t = try StravaAPI.tokens(from: data, scope: answer.scope)
                    guard t.canReadActivities else {
                        self.message = "Strava did not give Heat permission to read activities. Connect again and keep that box selected."; return
                    }
                    self.tokens = t
                    try await self.fetch()
                }
            }
        }
        s.presentationContextProvider = self
        session = s
        s.start()
    }

    func disconnect() { tokens = nil; activities = []; message = nil; Keychain.set("strava.secret", nil); clientSecret = "" }

    func refresh() async { if connected { await run { try await self.fetch() } } }

    private func fetch() async throws {
        guard var t = tokens else { return }
        if t.needsRefresh() {
            t = try StravaAPI.tokens(from: try await send(StravaAPI.refreshRequest(config, refreshToken: t.refreshToken)), scope: t.scope)
            tokens = t                     // the old refresh token stops immediately
        }
        var all: [StravaActivity] = []
        let after = Date().addingTimeInterval(-180 * 86_400)
        for page in 1...10 {
            let part = try StravaAPI.activities(from: try await send(StravaAPI.activitiesRequest(accessToken: t.accessToken, after: after, page: page)))
            all += part
            if part.count < 100 { break }
        }
        activities = all.sorted { $0.start > $1.start }
        message = "\(plural(all.count, "activity", "activities")) from the last 6 months."
    }

    private func send(_ r: URLRequest) async throws -> Data {
        let (data, answer) = try await URLSession.shared.data(for: r)
        try StravaAPI.check(status: (answer as? HTTPURLResponse)?.statusCode ?? 0, body: data)
        return data
    }

    private func run(_ body: () async throws -> Void) async {
        guard !busy else { return }
        busy = true; defer { busy = false }
        do { try await body() } catch let e as StravaError {
            switch e {
            case .denied: message = "The sign-in was stopped on the Strava page."
            case .stateMismatch, .noCode: message = "The answer from Strava was not valid. Try again."
            case .badAnswer: message = "Heat could not read the answer from Strava."
            case .http(401, _), .http(400, _): message = "Strava did not accept the client ID, the secret or the sign-in. Check them and connect again."
            case .http(let code, _): message = "Strava answered with error \(code)."
            case .rateLimited: message = "Strava's limit for requests is reached. Try again in 15 minutes."
            }
        } catch { message = error.localizedDescription }
    }
}

struct StravaSettings: View {
    @EnvironmentObject var strava: StravaStore
    var body: some View {
        Section {
            if strava.connected {
                LabeledContent("Strava", value: "Connected")
                Button("Get activities now") { Task { await strava.refresh() } }.disabled(strava.busy)
                Button("Disconnect", role: .destructive) { strava.disconnect() }
            } else {
                TextField("Client ID", text: $strava.clientID).keyboardType(.numberPad).accessibilityIdentifier("strava-id")
                SecureField("Client secret", text: $strava.clientSecret).accessibilityIdentifier("strava-secret")
                Button("Connect Strava") { strava.connect() }.disabled(!strava.config.isComplete).accessibilityIdentifier("strava-connect")
            }
            if let m = strava.message { Text(m).font(.footnote).foregroundStyle(.secondary) }
        } header: { Text("Strava (second way)") } footer: {
            Text("Not tested with a real account. The first way needs no key: in the Strava app, turn on Apple Health, and your runs show in Activities. This second way needs your own API application from strava.com/settings/api with the callback domain “strava”. Your keys stay in this iPhone's Keychain.")
                .accessibilityIdentifier("strava-note")
        }
    }
}

/// Small texts in the Keychain, only on this device.
enum Keychain {
    private static func query(_ key: String) -> [CFString: Any] {
        [kSecClass: kSecClassGenericPassword, kSecAttrService: "com.joshuayanggithub.heat", kSecAttrAccount: key]
    }
    static func get(_ key: String) -> String? {
        var q = query(key); q[kSecReturnData] = true
        var out: AnyObject?
        guard SecItemCopyMatching(q as CFDictionary, &out) == errSecSuccess, let d = out as? Data else { return nil }
        return String(decoding: d, as: UTF8.self)
    }
    static func set(_ key: String, _ value: String?) {
        SecItemDelete(query(key) as CFDictionary)
        guard let value else { return }
        var q = query(key); q[kSecValueData] = Data(value.utf8)
        q[kSecAttrAccessible] = kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly
        SecItemAdd(q as CFDictionary, nil)
    }
}
