import SharingGRDB
import SwiftUI

struct ContentView: View {
    @State private var selectedTab = ScreenshotLaunchConfiguration.initialTab
    @State private var opensFavoritesOnLaunch = ScreenshotLaunchConfiguration.opensFavorites
    @State private var deepLinkDestination: DeepLinkRouter.Destination?
    @FetchAll(PromptCategory.all) private var categories
    private let router = DeepLinkRouter.shared
    @AppStorage("selectedThemeColor") private var selectedThemeColor = ThemeColor.default.rawValue
    @AppStorage(AppAppearance.storageKey) private var appearance: AppAppearance = .system
    @Environment(\.scenePhase) private var scenePhase

    var body: some View {
        Group {
            if #available(iOS 26.0, *) {
                glassTabView
            } else {
                legacyTabView
            }
        }
        .tint((ThemeColor(rawValue: selectedThemeColor) ?? .default).primaryColor)
        .onAppear {
            appearance.apply()
            if opensFavoritesOnLaunch {
                opensFavoritesOnLaunch = false
                deepLinkDestination = .favorites
            }
        }
        .onChange(of: appearance) { _, newValue in
            newValue.apply()
        }
        .onChange(of: scenePhase) { _, newPhase in
            // Catches windows that weren't attached yet on first appearance.
            if newPhase == .active {
                appearance.apply()
                presentPendingIntent()
            }
        }
        .onOpenURL { url in
            if let destination = router.destination(for: url) {
                deepLinkDestination = destination
            }
        }
        .onChange(of: router.pendingDestination?.id, initial: true) {
            presentPendingIntent()
        }
        .sheet(item: $deepLinkDestination) { destination in
            NavigationStack {
                Group {
                    switch destination {
                    case let .prompt(prompt):
                        PromptDetailView(model: PromptDetailModel(prompt: prompt))
                    case let .vibePrompt(vibePrompt):
                        VibePromptDetailView(model: VibePromptDetailModel(vibePrompt: vibePrompt))
                    case .favorites:
                        FavoritesView()
                    }
                }
                .toolbar {
                    ToolbarItem(placement: .cancellationAction) {
                        Button("Done") {
                            deepLinkDestination = nil
                        }
                    }
                }
            }
            .overlay(alignment: .bottom) {
                if case .favorites = destination {
                    UndoBanner()
                        .padding(.bottom, 16)
                }
            }
        }
        // Above the tab bar, so it stays put when a detail page that deleted its prompt closes.
        .overlay(alignment: .bottom) {
            if deepLinkDestination == nil {
                UndoBanner()
                    .padding(.bottom, 72)
            }
        }
        // Last, so the router's sheet sees it too.
        .environment(\.promptCategories, categoriesByID)
    }

    private func presentPendingIntent() {
        guard scenePhase == .active, let destination = router.takePendingDestination() else { return }
        deepLinkDestination = destination
    }

    private var categoriesByID: [PromptCategory.ID: PromptCategory] {
        Dictionary(categories.map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first })
    }

    /// Floating Liquid Glass tab bar with a dedicated search tab that collapses while scrolling.
    @available(iOS 26.0, *)
    private var glassTabView: some View {
        TabView(selection: $selectedTab) {
            Tab("Prompts", systemImage: "text.bubble", value: 0) {
                PromptListView()
                    .readableContentWidth()
            }

            Tab("Vibe Prompts", systemImage: "laptopcomputer", value: 1) {
                VibePromptListView()
                    .readableContentWidth()
            }

            Tab("Skills", systemImage: "square.stack.3d.up", value: 2) {
                SkillsDirectoryView()
            }

            Tab("More", systemImage: "ellipsis.circle", value: 3) {
                MoreView()
                    .readableContentWidth(.scrollView)
            }

            Tab(value: 4, role: .search) {
                SearchView()
                    .readableContentWidth()
            }
        }
        .platformTabStyle()
        .onChange(of: selectedTab) { _, _ in
            Haptics.shared.vibrateIfEnabled()
        }
    }

    private var legacyTabView: some View {
        TabView(selection: $selectedTab) {
            PromptListView()
                .readableContentWidth()
                .tabItem {
                    Label("Prompts", systemImage: "text.bubble")
                }
                .tag(0)

            VibePromptListView()
                .readableContentWidth()
                .tabItem {
                    Label("Vibe Prompts", systemImage: "laptopcomputer")
                }
                .tag(1)

            SkillsDirectoryView()
                .tabItem {
                    Label("Skills", systemImage: "square.stack.3d.up")
                }
                .tag(2)

            MoreView()
                .readableContentWidth(.scrollView)
                .tabItem {
                    Label("More", systemImage: "ellipsis.circle")
                }
                .tag(3)
        }
        .onChange(of: selectedTab) { _ in
            Haptics.shared.vibrateIfEnabled()
        }
    }
}

#Preview {
    let _ = prepareDependencies {
        $0.defaultDatabase = try! appDatabase()
    }
    ContentView()
}
