import SwiftUI
import HeatCore

// "Athlete sources": who said what about the training of each athlete. The data is athlete-sources.json (tools/research/athletes/make_sources.py).

struct AthleteSource: Decodable, Identifiable {
    enum Kind: String, Decodable, CaseIterable {
        case direct, reported, weak
        var title: String { self == .direct ? "First hand" : self == .reported ? "Report" : "Weak" }
        var meaning: String {
            switch self {
            case .direct: return "The athlete, or their own trainer or staff, says or shows it."
            case .reported: return "An interview, a club, a teammate or a reporter tells it."
            case .weak: return "The page names no good origin."
            }
        }
        var symbol: String { self == .direct ? "checkmark.seal.fill" : self == .reported ? "newspaper" : "exclamationmark.triangle" }
        var color: Color { self == .direct ? Palette.green : self == .reported ? .secondary : .orange }
    }
    struct Session: Decodable, Hashable { let name: String, kind: Kind, exercises: [String] }
    let url: String, who: String, kind: Kind, opened: Bool, gone: Bool, facts: [String], sessions: [Session]
    var id: String { url }
    var site: String { (URL(string: url)?.host() ?? url).replacingOccurrences(of: "www.", with: "") }
    /// A page that was not read, or that is gone.
    var warning: String? {
        gone ? "This page is gone. The text comes from a search result." : opened ? nil : "The page could not be read. The text comes from a search result."
    }
}

struct AthleteRecord: Decodable, Identifiable {
    let id: String, name: String, sport: String, known: String
    let claims: [String], plans: [String], sources: [AthleteSource]

    static let all: [AthleteRecord] = {
        guard let u = Bundle.main.url(forResource: "athlete-sources", withExtension: "json"), let d = try? Data(contentsOf: u) else { return [] }
        do { return try JSONDecoder().decode([AthleteRecord].self, from: d) } catch { assertionFailure("\(error)"); return [] }
    }()
    static func plan(_ id: String) -> AthleteRecord? { all.first { $0.plans.contains(id) } }
    /// The athletes with a plan in which the source names this exercise or move.
    static func using(_ ref: String) -> [AthleteRecord] {
        all.filter { a in a.plans.contains { PlanCatalog.plan($0)?.days.contains { $0.items.contains { $0.ref == ref && $0.basis == .source } } ?? false } }
    }
    func fits(_ text: String) -> Bool {
        let all = ([name, sport] + sources.flatMap { [$0.who, $0.site] + $0.sessions.flatMap(\.exercises) }).joined(separator: " ")
        return text.split(separator: " ").allSatisfy { all.localizedStandardContains($0) }
    }
}

struct AthleteSourceList: View {
    /// Links to the plans work only in a tab that has the plan pages.
    var links = true
    @State private var search = ""
    var body: some View {
        let found = AthleteRecord.all.filter { $0.fits(search) }
        List {
            if search.isEmpty {
                Section {
                    ForEach(AthleteSource.Kind.allCases, id: \.self) { k in
                        VStack(alignment: .leading, spacing: 2) { KindLabel(kind: k); Text(k.meaning).font(.subheadline).foregroundStyle(.secondary) }
                    }
                } header: { Text("How good is a source") } footer: {
                    Text("An AI read these pages on 24 December 2026 and wrote the facts in its own words. No athlete made or approved this. Open the page to check a fact.")
                }
            }
            ForEach(["soccer", "basketball", "tennis", "sprint", "American football"], id: \.self) { sport in
                let list = found.filter { $0.sport == sport }
                if !list.isEmpty {
                    Section(sport.prefix(1).uppercased() + sport.dropFirst()) {
                        ForEach(list) { a in
                            Group {
                                if links { NavigationLink(value: PlanRef.athlete(a.id)) { row(a) } } else { NavigationLink { AthleteSourcePage(athlete: a, links: false) } label: { row(a) } }
                            }
                            .accessibilityIdentifier("athlete-\(a.id)")
                        }
                    }
                }
            }
            if found.isEmpty { ContentUnavailableView.search(text: search).listRowBackground(Color.clear) }
        }
        .searchable(text: $search, placement: .navigationBarDrawer(displayMode: .always), prompt: "Athlete, exercise or website")
        .navigationTitle("Athlete sources").navigationBarTitleDisplayMode(.inline)
    }
    func row(_ a: AthleteRecord) -> some View {
        TitleRow(title: a.name, detail: plural(a.sources.count, "source") + " · " + (a.plans.isEmpty ? "no plan" : plural(a.plans.count, "plan")))
    }
}

struct KindLabel: View {
    let kind: AthleteSource.Kind
    var body: some View {
        HStack(spacing: 6) { Image(systemName: kind.symbol).foregroundStyle(kind.color); Text(kind.title) }
            .font(.subheadline.weight(.semibold)).accessibilityElement(children: .combine)
    }
}

struct AthleteSourcePage: View {
    let athlete: AthleteRecord
    var links = true
    var body: some View {
        List {
            Section("What is known") { Text(athlete.known) }
            if links, !athlete.plans.isEmpty {
                Section("Plans in Heat") {
                    ForEach(athlete.plans.compactMap { PlanCatalog.plan($0) }) { p in NavigationLink(p.name, value: PlanRef.plan(p.id)) }
                }
            }
            if !athlete.claims.isEmpty {
                Section { ForEach(athlete.claims, id: \.self) { Label($0, systemImage: "xmark.circle").foregroundStyle(.primary, .red) } } header: { Text("Not confirmed or false") }
            }
            ForEach(athlete.sources) { s in
                Section {
                    VStack(alignment: .leading, spacing: 6) { Text(s.who).font(.headline); KindLabel(kind: s.kind) }
                    if let w = s.warning { Text(w).font(.footnote).foregroundStyle(.secondary) }
                    ForEach(s.facts, id: \.self) { Text($0).font(.subheadline) }
                    ForEach(s.sessions, id: \.self) { x in
                        DisclosureGroup {
                            ForEach(x.exercises, id: \.self) { Text($0).font(.subheadline) }
                        } label: {
                            VStack(alignment: .leading, spacing: 2) {
                                Text(x.name).font(.subheadline.weight(.medium))
                                Text(plural(x.exercises.count, "exercise") + (x.kind == .weak && s.kind != .weak ? " · weak" : "")).font(.caption).foregroundStyle(.secondary)
                            }
                        }
                    }
                    if let u = URL(string: s.url) {
                        Link(destination: u) { HStack { Text(s.site); Spacer(); Image(systemName: "arrow.up.right") } }.accessibilityLabel("Open the page on \(s.site)").accessibilityIdentifier("source-link")
                    }
                }
            }
        }
        .navigationTitle(athlete.name).navigationBarTitleDisplayMode(.inline)
        .accessibilityIdentifier("athlete-page")
    }
}

/// For the page of an exercise or a move: the athletes whose sources name it.
struct AthletesSection: View {
    let id: String
    var body: some View {
        let list = AthleteRecord.using(id)
        if !list.isEmpty {
            Section {
                ForEach(list) { a in NavigationLink(a.name) { AthleteSourcePage(athlete: a, links: false) }.accessibilityIdentifier("used-by-\(a.id)") }
            } header: { Text("Athletes") } footer: { Text("A source about these athletes names this exercise. Open a name to see the sources.") }
        }
    }
}
