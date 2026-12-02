import Sharing
import SwiftUI

struct SkillsDirectoryView: View {
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @State private var section: DirectorySection = .leaderboard(.allTime)
    @State private var query = ScreenshotLaunchConfiguration.initialSearchQuery
    @State private var response: FeedResponse?
    @State private var loadToken: UUID?
    @State private var retryCount = 0
    @State private var refreshFailed = false
    @Shared(.appStorage("savedCatalogSkills")) private var savedSkills: [SavedCatalogSkill] = []

    private let client = SkillsCatalogClient.shared

    var body: some View {
        NavigationStack {
            let request = request
            List {
                if query.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                    rangePicker
                        .listRowInsets(EdgeInsets(top: 12, leading: 18, bottom: 8, trailing: 18))
                        .listRowBackground(Color.clear)
                        .listRowSeparator(.hidden)
                }

                if let request {
                    feed(for: request)
                } else {
                    savedFeed
                }
            }
            .listStyle(.plain)
            .navigationLinkIndicatorVisibility(.hidden)
            .scrollContentBackground(.hidden)
            .readableContentWidth()
            .background(AIStudioPalette.canvas.ignoresSafeArea())
            .navigationTitle("Skills")
            .navigationBarTitleDisplayMode(.inline)
            .navigationDestination(for: CatalogSkill.self) { skill in
                SkillDetailView(
                    skill: skill,
                    isFavorite: Binding(
                        get: { savedSkills.contains { $0.id == skill.id } },
                        set: { setFavorite($0, for: skill) }
                    )
                )
            }
            .searchable(
                text: $query,
                placement: .navigationBarDrawer(displayMode: .always),
                prompt: Text(section == .saved ? LocalizedStringKey("Search saved skills") : "Search skills")
            )
            .scrollDismissesKeyboard(.interactively)
            .task(id: LoadRequest(feed: request, retryCount: retryCount)) {
                guard let request else { return }
                await load(request, reload: response?.hasFailed(for: request) == true)
            }
            .refreshable {
                guard let request else { return }
                await load(request, reload: true)
            }
            .alert("Couldn’t refresh skills", isPresented: $refreshFailed) {
                Button("OK", role: .cancel) {}
            } message: {
                Text("Your current results are still available. Try pulling to refresh again.")
            }
        }
    }

    private var request: FeedRequest? {
        guard case let .leaderboard(range) = section else { return nil }
        let search = query.trimmingCharacters(in: .whitespacesAndNewlines)
        if search.isEmpty {
            return .leaderboard(range)
        }
        return search.count < 2 ? .shortQuery : .search(search)
    }

    @ViewBuilder
    private var rangePicker: some View {
        if dynamicTypeSize.isAccessibilitySize {
            segmentOptions.pickerStyle(.menu)
        } else {
            segmentOptions.pickerStyle(.segmented)
        }
    }

    private var segmentOptions: some View {
        Picker("Skill collection", selection: $section) {
            ForEach(SkillsLeaderboardRange.allCases) { range in
                Text(range.label).tag(DirectorySection.leaderboard(range))
            }
            Text("Saved").tag(DirectorySection.saved)
        }
        .accessibilityIdentifier("skills.leaderboardPicker")
    }

    @ViewBuilder
    private func feed(for request: FeedRequest) -> some View {
        if request == .shortQuery {
            ContentUnavailableView("Search skills", systemImage: "magnifyingglass", description: Text("Enter at least two characters."))
                .listRowSeparator(.hidden)
                .listRowBackground(Color.clear)
        } else if let response, response.request == request {
            switch response.state {
            case .loaded(let entries) where entries.isEmpty:
                ContentUnavailableView(
                    request.isSearch ? LocalizedStringKey("No matching skills") : "No skills to show",
                    systemImage: "magnifyingglass",
                    description: Text(request.isSearch ? LocalizedStringKey("Try a different name or repository.") : "Pull to refresh the leaderboard.")
                )
                .listRowSeparator(.hidden)
                .listRowBackground(Color.clear)
            case .loaded(let entries):
                let savedIDs = Set(savedSkills.map(\.id))
                feedHeading(for: request)
                ForEach(entries) { entry in
                    skillRow(entry.skill, rank: entry.rank, isFavorite: savedIDs.contains(entry.id))
                }
            case .failed:
                ContentUnavailableView {
                    Label("Couldn’t load skills", systemImage: "wifi.exclamationmark")
                } description: {
                    Text("Try again or browse on Skills.sh.")
                } actions: {
                    Button("Try Again") {
                        retryCount += 1
                    }
                    .buttonStyle(.borderedProminent)
                    Link("Open Skills.sh", destination: request.websiteURL)
                }
                .listRowSeparator(.hidden)
                .listRowBackground(Color.clear)
            }
        } else {
            ProgressView(request.isSearch ? LocalizedStringKey("Searching skills…") : "Loading skills…")
                .frame(maxWidth: .infinity, minHeight: 110)
                .listRowSeparator(.hidden)
                .listRowBackground(Color.clear)
        }
    }

    @ViewBuilder
    private var savedFeed: some View {
        let search = TextSearch(query)
        let matches = search.rank(savedSkills, title: \.name, fields: { [$0.source, $0.slug] })

        if matches.isEmpty {
            if search.isEmpty {
                ContentUnavailableView(
                    "No saved skills",
                    systemImage: "heart",
                    description: Text("Tap the heart on a skill to save it here.")
                )
                .listRowBackground(Color.clear)
                .listRowSeparator(.hidden)
            } else {
                ContentUnavailableView(
                    "No matching skills",
                    systemImage: "magnifyingglass",
                    description: Text("Try a different name or repository.")
                )
                .listRowBackground(Color.clear)
                .listRowSeparator(.hidden)
            }
        } else {
            ForEach(matches) { skill in
                skillRow(skill.catalogSkill, rank: nil, isFavorite: true)
            }
        }
    }

    private func skillRow(_ skill: CatalogSkill, rank: Int?, isFavorite: Bool) -> some View {
        NavigationLink(value: skill) {
            SkillDirectoryRow(skill: skill, rank: rank, isFavorite: isFavorite)
        }
        .contextMenu {
            Button(
                isFavorite ? LocalizedStringKey("Remove from favorites") : "Add to favorites",
                systemImage: isFavorite ? "heart.slash" : "heart"
            ) {
                setFavorite(!isFavorite, for: skill)
            }
        }
        .listRowInsets(EdgeInsets(top: 4, leading: 18, bottom: 4, trailing: 18))
        .listRowBackground(Color.clear)
        .listRowSeparator(.hidden)
    }

    private func setFavorite(_ isFavorite: Bool, for skill: CatalogSkill) {
        let changed = $savedSkills.withLock { skills in
            let index = skills.firstIndex { $0.id == skill.id }
            if isFavorite {
                guard index == nil else { return false }
                skills.insert(SavedCatalogSkill(skill), at: 0)
            } else {
                guard let index else { return false }
                skills.remove(at: index)
            }
            return true
        }
        if changed { Haptics.shared.vibrateIfEnabled() }
    }

    private func feedHeading(for request: FeedRequest) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 8) {
            VStack(alignment: .leading, spacing: 2) {
                Text(request.isSearch ? LocalizedStringKey("Search results") : "Leaderboard")
                    .font(.title3.weight(.semibold))
                    .accessibilityAddTraits(.isHeader)
                if let period = request.installPeriod {
                    Text(period)
                        .font(.caption)
                        .foregroundStyle(AIStudioPalette.secondaryInk)
                }
            }

            Spacer(minLength: 4)

            Link(destination: request.websiteURL) {
                Text(verbatim: "Skills.sh")
                    .font(.subheadline)
                    .foregroundStyle(AIStudioPalette.accentInk)
                    .frame(minHeight: 44)
            }
            .accessibilityLabel("Open Skills.sh")
        }
        .listRowInsets(EdgeInsets(top: 0, leading: 18, bottom: 0, trailing: 18))
        .listRowBackground(Color.clear)
        .listRowSeparator(.hidden)
    }

    private func load(_ request: FeedRequest, reload: Bool) async {
        guard !Task.isCancelled, self.request == request, request != .shortQuery else { return }
        let token = UUID()
        loadToken = token
        if response?.hasFailed(for: request) == true { response = nil }

        do {
            let skills: [CatalogSkill]
            switch request {
            case .leaderboard(let range):
                skills = try await client.leaderboard(range, reload: reload)
            case .search(let query):
                if !reload {
                    try await Task.sleep(for: .milliseconds(300))
                }
                skills = try await client.search(query, reload: reload)
            case .shortQuery:
                return
            }

            try Task.checkCancellation()
            guard loadToken == token, self.request == request else { return }
            let entries = skills.enumerated().map { index, skill in
                RankedSkill(skill: skill, rank: request.isSearch ? nil : index + 1)
            }
            response = FeedResponse(request: request, state: .loaded(entries))
        } catch {
            guard !Task.isCancelled, loadToken == token, self.request == request else { return }
            if reload, let response, response.request == request,
               case let .loaded(entries) = response.state, !entries.isEmpty {
                refreshFailed = true
                return
            }
            response = FeedResponse(request: request, state: .failed)
        }
    }
}

private extension SkillsDirectoryView {
    enum DirectorySection: Hashable {
        case leaderboard(SkillsLeaderboardRange)
        case saved
    }

    enum FeedRequest: Equatable {
        case leaderboard(SkillsLeaderboardRange)
        case search(String)
        case shortQuery

        var isSearch: Bool {
            if case .search = self { return true }
            return false
        }

        var installPeriod: LocalizedStringKey? {
            switch self {
            case .leaderboard(.trending): "Installs in the last 24 hours"
            case .leaderboard(.hot): "Installs this hour"
            default: nil
            }
        }

        var websiteURL: URL {
            switch self {
            case .leaderboard(let range):
                return range.websiteURL
            case .search(let query):
                let base = CatalogSkill.directoryURL
                var components = URLComponents(url: base, resolvingAgainstBaseURL: false)
                components?.queryItems = [URLQueryItem(name: "q", value: query)]
                return components?.url ?? base
            case .shortQuery:
                return CatalogSkill.directoryURL
            }
        }
    }

    struct LoadRequest: Equatable {
        let feed: FeedRequest?
        let retryCount: Int
    }

    struct FeedResponse {
        let request: FeedRequest
        let state: State

        enum State {
            case loaded([RankedSkill])
            case failed
        }

        func hasFailed(for request: FeedRequest) -> Bool {
            if self.request == request, case .failed = state { return true }
            return false
        }
    }

    struct RankedSkill: Identifiable {
        let skill: CatalogSkill
        let rank: Int?

        var id: String { skill.id }
    }
}
