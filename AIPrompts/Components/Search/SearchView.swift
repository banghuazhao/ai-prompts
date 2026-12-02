import SharingGRDB
import SwiftUI

/// Searches prompts and vibe prompts together. Shown as the search tab on iOS 26.
struct SearchView: View {
    @FetchAll(Prompt.all, animation: .default) private var prompts
    @FetchAll(VibePrompt.all, animation: .default) private var vibePrompts
    @Dependency(\.defaultDatabase) private var database
    @Environment(\.promptCategories) private var categories
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    @State private var query = ScreenshotLaunchConfiguration.initialSearchQuery
    @State private var aiSearch = AISearchState()
    @State private var recentSearches = RecentSearches.load()

    private var trimmedQuery: String {
        query.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    /// Best matches first; equally good matches are in alphabetical order.
    private func matchingPrompts(for search: TextSearch) -> [Prompt] {
        guard !search.isEmpty else { return [] }
        return search.rank(
            prompts,
            title: { $0.act },
            fields: { prompt in
                [prompt.prompt, prompt.categoryID.flatMap { categories[$0]?.displayTitle } ?? ""]
            },
            alphabetizeTies: true
        )
    }

    private func matchingVibePrompts(for search: TextSearch) -> [VibePrompt] {
        guard !search.isEmpty else { return [] }
        return search.rank(
            vibePrompts,
            title: { $0.app },
            fields: { [$0.prompt, $0.techstack, $0.contributor] },
            alphabetizeTies: true
        )
    }

    var body: some View {
        let search = TextSearch(query)
        let canAskAI = !search.isEmpty && OnDeviceAI.status == .available
        NavigationStack {
            let promptResults = matchingPrompts(for: search)
            let vibePromptResults = matchingVibePrompts(for: search)
            List {
                if search.isEmpty {
                    if !recentSearches.isEmpty {
                        recentSearchesSection
                    }
                    searchDiscovery
                    suggestedSearches
                }
                if !search.isEmpty && promptResults.isEmpty && vibePromptResults.isEmpty {
                    noResults(canAskAI: canAskAI)
                }
                if !promptResults.isEmpty {
                    Section("Prompts") {
                        ForEach(promptResults) { prompt in
                            resultRow(for: prompt)
                        }
                    }
                }
                if !vibePromptResults.isEmpty {
                    Section("Vibe Prompts") {
                        ForEach(vibePromptResults) { vibePrompt in
                            resultRow(for: vibePrompt)
                        }
                    }
                }
                if canAskAI {
                    aiSection(for: search.query)
                }
            }
            .listStyle(.plain)
            .navigationLinkIndicatorVisibility(.hidden)
            .scrollContentBackground(.hidden)
            .background(AIStudioPalette.canvas.ignoresSafeArea())
            .scrollDismissesKeyboard(.immediately)
            .navigationTitle("Search")
            .searchable(text: $query, prompt: "Prompts and vibe prompts")
            .onAppear {
                // The Prompts and Vibe Prompts tabs add to the same history.
                recentSearches = RecentSearches.load()
            }
            .onChange(of: search.query) { _, newQuery in
                if let request = aiSearch.request, request.query != newQuery {
                    aiSearch = AISearchState()
                }
            }
            .onSubmit(of: .search) {
                rememberSearch()
                if canAskAI {
                    startAISearch()
                }
            }
            .task(id: aiSearch.request) { [request = aiSearch.request] in
                if let request {
                    await findWithAI(request)
                }
            }
        }
    }

    private var resultInsets: EdgeInsets {
        EdgeInsets(top: 5, leading: 16, bottom: 5, trailing: 16)
    }

    private func resultRow(for prompt: Prompt) -> some View {
        NavigationLink {
            PromptDetailView(model: PromptDetailModel(prompt: prompt))
                .onAppear(perform: rememberSearch)
        } label: {
            PromptRowView(prompt: prompt) {
                toggleFavorite(prompt)
            }
        }
        .listRowInsets(resultInsets)
        .listRowSeparator(.hidden)
        .listRowBackground(Color.clear)
    }

    private func resultRow(for vibePrompt: VibePrompt) -> some View {
        NavigationLink {
            VibePromptDetailView(model: VibePromptDetailModel(vibePrompt: vibePrompt))
                .onAppear(perform: rememberSearch)
        } label: {
            VibePromptRowView(vibePrompt: vibePrompt) {
                toggleFavorite(vibePrompt)
            }
        }
        .listRowInsets(resultInsets)
        .listRowSeparator(.hidden)
        .listRowBackground(Color.clear)
    }

    private var searchDiscovery: some View {
        HStack(spacing: 12) {
            Image(systemName: "magnifyingglass")
                .font(.headline)
                .frame(width: 36, height: 36)
                .background(.white.opacity(0.16), in: RoundedRectangle(cornerRadius: 11))
                .accessibilityHidden(true)

            Text("Search by title, topic, or the task you want to tackle.")
                .font(.subheadline.weight(.semibold))
                .fixedSize(horizontal: false, vertical: true)
        }
        .foregroundStyle(.white)
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(AIStudioPalette.heroGradient, in: RoundedRectangle(cornerRadius: 16))
        .listRowInsets(EdgeInsets(top: 8, leading: 16, bottom: 8, trailing: 16))
        .listRowSeparator(.hidden)
        .listRowBackground(Color.clear)
    }

    private var suggestedSearches: some View {
        Section("Try a search") {
            searchShortcut("AI Writing Tutor", systemImage: "pencil.line")
            searchShortcut("JavaScript Console", systemImage: "chevron.left.forwardslash.chevron.right")
            searchShortcut("Travel Guide", systemImage: "map")
        }
    }

    private func searchShortcut(_ search: String, systemImage: String) -> some View {
        Button {
            Haptics.shared.vibrateIfEnabled()
            query = search
        } label: {
            HStack(spacing: 12) {
                Image(systemName: systemImage)
                    .font(.subheadline.weight(.medium))
                    .foregroundStyle(.secondary)
                    .frame(width: 24)
                    .accessibilityHidden(true)
                Text(search)
                    .font(.subheadline)
                    .foregroundStyle(.primary)
                Spacer(minLength: 0)
                Image(systemName: "arrow.up.backward")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(.secondary)
                    .accessibilityHidden(true)
            }
            .frame(minHeight: 44)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .listRowInsets(EdgeInsets(top: 0, leading: 18, bottom: 0, trailing: 18))
        .listRowSeparatorTint(AIStudioPalette.border)
        .listRowBackground(Color.clear)
    }

    // MARK: - Recent searches

    private var recentSearchesSection: some View {
        Section {
            ForEach(recentSearches, id: \.self) { search in
                searchShortcut(search, systemImage: "clock")
                    .swipeActions {
                        Button("Remove", role: .destructive) {
                            removeRecentSearch(search)
                        }
                    }
            }
        } header: {
            HStack {
                Text("Recent Searches")
                Spacer()
                Button("Clear") {
                    Haptics.shared.vibrateIfEnabled()
                    withAnimation(reduceMotion ? nil : .default) {
                        recentSearches = []
                    }
                    RecentSearches.save([])
                }
                .font(.subheadline)
                .frame(minHeight: 44)
                .accessibilityLabel("Clear recent searches")
            }
        }
    }

    /// Called when a search is submitted or one of its results is opened.
    private func rememberSearch() {
        let updated = RecentSearches.adding(trimmedQuery, to: recentSearches)
        guard updated != recentSearches else { return }
        recentSearches = updated
        RecentSearches.save(updated)
    }

    private func removeRecentSearch(_ search: String) {
        withAnimation(reduceMotion ? nil : .default) {
            recentSearches.removeAll { $0 == search }
        }
        RecentSearches.save(recentSearches)
    }

    private func noResults(canAskAI: Bool) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Label("No exact matches", systemImage: "magnifyingglass")
                .font(.headline)
                .accessibilityAddTraits(.isHeader)
            Text(canAskAI
                ? "Try Apple Intelligence, or search with broader words."
                : "Try searching with broader words or a different topic.")
                .font(.subheadline)
                .foregroundStyle(.secondary)
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(AIStudioPalette.surface, in: RoundedRectangle(cornerRadius: 16))
        .overlay(RoundedRectangle(cornerRadius: 16).strokeBorder(AIStudioPalette.border))
        .listRowInsets(resultInsets)
        .listRowSeparator(.hidden)
        .listRowBackground(Color.clear)
    }

    // MARK: - Apple Intelligence

    private func aiSection(for query: String) -> some View {
        let isCurrent = aiSearch.request?.query == query
        return Section {
            if isCurrent && aiSearch.isSearching {
                Label {
                    Text("Finding prompts…")
                        .foregroundStyle(.secondary)
                } icon: {
                    ProgressView()
                }
                .listRowBackground(Color.clear)
            } else if isCurrent, let failure = aiSearch.failure {
                VStack(alignment: .leading, spacing: 8) {
                    Label(failure.message, systemImage: "exclamationmark.bubble")
                        .font(.callout)
                        .foregroundStyle(.secondary)
                    Button("Try Again", action: startAISearch)
                        .buttonStyle(.bordered)
                        .controlSize(.large)
                }
                .listRowBackground(Color.clear)
            } else if isCurrent {
                let matchedPrompts = aiSearch.promptIDs.compactMap { id in prompts.first { $0.id == id } }
                let matchedVibePrompts = aiSearch.vibePromptIDs.compactMap { id in vibePrompts.first { $0.id == id } }
                if matchedPrompts.isEmpty && matchedVibePrompts.isEmpty {
                    Text("No prompts fit this request. Try describing it differently.")
                        .font(.callout)
                        .foregroundStyle(.secondary)
                        .listRowBackground(Color.clear)
                }
                ForEach(matchedPrompts) { prompt in
                    resultRow(for: prompt)
                }
                ForEach(matchedVibePrompts) { vibePrompt in
                    resultRow(for: vibePrompt)
                }
            } else {
                Button(action: startAISearch) {
                    Label("Find with Apple Intelligence", systemImage: "sparkles")
                        .font(.subheadline.weight(.semibold))
                        .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.bordered)
                .listRowInsets(resultInsets)
                .listRowBackground(Color.clear)
            }
        } header: {
            if isCurrent {
                Text("Suggested by Apple Intelligence")
            }
        }
        .listRowSeparator(.hidden)
    }

    private func startAISearch() {
        let query = trimmedQuery
        guard !query.isEmpty, OnDeviceAI.status == .available,
              aiSearch.request?.query != query || !aiSearch.isSearching else { return }
        Haptics.shared.vibrateIfEnabled()
        aiSearch = AISearchState(request: .init(query: query), isSearching: true)
    }

    private func findWithAI(_ request: AISearchState.Request) async {
        guard #available(iOS 26.0, *), aiSearch.request == request,
              request.query == trimmedQuery, aiSearch.isSearching, !Task.isCancelled else { return }
        // Favorites and recently changed prompts go first in case the list has to be trimmed.
        let orderedPrompts = prompts.sorted {
            ($0.isFavorite ? 1 : 0, $0.modifiedDate) > ($1.isFavorite ? 1 : 0, $1.modifiedDate)
        }
        let promptsByTitle = Dictionary(orderedPrompts.map { ($0.act, $0.id) }, uniquingKeysWith: { first, _ in first })
        let vibePromptsByTitle = Dictionary(vibePrompts.map { ($0.app, $0.id) }, uniquingKeysWith: { first, _ in first })
        let titles = Array((orderedPrompts.map(\.act) + vibePrompts.map(\.app)).prefix(AISearchState.maxTitles))

        var result = AISearchState(request: request)
        do {
            let matches = try await PromptAssistant.findPrompts(matching: request.query, among: titles)
            result.promptIDs = matches.compactMap { promptsByTitle[$0] }
            result.vibePromptIDs = matches.compactMap { promptsByTitle[$0] == nil ? vibePromptsByTitle[$0] : nil }
        } catch is CancellationError {
            return
        } catch {
            result.failure = OnDeviceAIFailure(error)
        }
        guard !Task.isCancelled, aiSearch.request == request, request.query == trimmedQuery else { return }
        aiSearch = result
    }

    private func toggleFavorite(_ prompt: Prompt) {
        withErrorReporting {
            var updated = prompt
            updated.isFavorite.toggle()
            PromptActions.favoriteToggled(isFavorite: updated.isFavorite)
            try database.write { db in
                try Prompt.update(updated).execute(db)
            }
        }
    }

    private func toggleFavorite(_ vibePrompt: VibePrompt) {
        withErrorReporting {
            var updated = vibePrompt
            updated.isFavorite.toggle()
            PromptActions.favoriteToggled(isFavorite: updated.isFavorite)
            try database.write { db in
                try VibePrompt.update(updated).execute(db)
            }
        }
    }
}

#Preview {
    let _ = prepareDependencies {
        $0.defaultDatabase = try! appDatabase()
    }
    SearchView()
}

/// The latest natural language search and its results.
private struct AISearchState {
    struct Request: Equatable {
        let query: String
        let id = UUID()
    }

    /// Keeps the list of titles (and the request) inside the on-device model's context window.
    static let maxTitles = 300

    var request: Request?
    var isSearching = false
    var promptIDs: [Prompt.ID] = []
    var vibePromptIDs: [VibePrompt.ID] = []
    var failure: OnDeviceAIFailure?
}
