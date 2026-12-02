import SharingGRDB
import SwiftUI
import SwiftUINavigation

@Observable
@MainActor
class FavoritesViewModel {
    enum Collection: Hashable {
        case prompts
        case vibePrompts
        case chats
    }

    var selectedCollection: Collection

    init(selectedCollection: Collection) {
        self.selectedCollection = selectedCollection
    }

    @ObservationIgnored
    @FetchAll(
        Prompt.all
            .where(\.isFavorite)
            .order { $0.modifiedDate.desc() }
        , animation: .default) var favoritePrompts

    @ObservationIgnored
    @FetchAll(
        VibePrompt.all
            .where(\.isFavorite)
            .order { $0.modifiedDate.desc() }
        , animation: .default) var favoriteVibePrompts

    @ObservationIgnored
    @FetchAll(AIChat.all.order { $0.modifiedDate.desc() }, animation: .default) var aiChats

    /// Saved on-device chats live here, next to favorites, so they don't need a tab of their own.
    var showsAIChats: Bool {
        OnDeviceAI.isSupported || !aiChats.isEmpty
    }

    @ObservationIgnored
    @Dependency(\.defaultDatabase) var database
    
    @ObservationIgnored
    @Dependency(\.purchaseManager) var purchaseManager

    @CasePathable
    enum Route {
        case editingPrompt(Prompt)
        case editingVibePrompt(VibePrompt)
        case duplicatingPrompt(Prompt.Draft)
        case duplicatingVibePrompt(VibePrompt.Draft)
        case customizingPrompt(Prompt)
        case customizingVibePrompt(VibePrompt)
    }

    var route: Route?

    // Prompt actions
    func onEdit(_ prompt: Prompt) {
        route = .editingPrompt(prompt)
    }

    func onDuplicate(_ prompt: Prompt) {
        route = .duplicatingPrompt(Prompt.Draft(duplicating: prompt))
    }

    /// Deletes right away; the banner that follows offers Undo.
    func onDelete(_ prompt: Prompt) {
        PromptTrash.delete(prompt)
    }

    func onUpdate(_ newPrompt: Prompt) {
        withErrorReporting {
            try database.write { db in
                try Prompt.update(newPrompt).execute(db)
            }
        }
    }

    func onFavorite(_ prompt: Prompt) {
        withErrorReporting {
            var updatedPrompt = prompt
            updatedPrompt.isFavorite.toggle()
            try database.write { db in
                try Prompt.update(updatedPrompt).execute(db)
            }
        }
    }

    func onCopy(_ prompt: Prompt) {
        PromptActions.copy(prompt.prompt)
        PromptUsage.record(promptID: prompt.id)
    }

    // VibePrompt actions
    func onCopy(_ vibePrompt: VibePrompt) {
        PromptActions.copy(vibePrompt.prompt)
        VibePromptUsage.record(vibePromptID: vibePrompt.id)
    }

    func onEdit(_ vibePrompt: VibePrompt) {
        route = .editingVibePrompt(vibePrompt)
    }

    func onDuplicate(_ vibePrompt: VibePrompt) {
        route = .duplicatingVibePrompt(VibePrompt.Draft(duplicating: vibePrompt))
    }

    func onDelete(_ vibePrompt: VibePrompt) {
        PromptTrash.delete(vibePrompt)
    }

    func onUpdate(_ newVibePrompt: VibePrompt) {
        withErrorReporting {
            try database.write { db in
                try VibePrompt.update(newVibePrompt).execute(db)
            }
        }
    }

    func onFavorite(_ vibePrompt: VibePrompt) {
        withErrorReporting {
            var updatedPrompt = vibePrompt
            updatedPrompt.isFavorite.toggle()
            try database.write { db in
                try VibePrompt.update(updatedPrompt).execute(db)
            }
        }
    }
}

struct FavoritesView: View {
    @State private var model: FavoritesViewModel
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    init(initialCollection: FavoritesViewModel.Collection = .prompts) {
        _model = State(initialValue: FavoritesViewModel(selectedCollection: initialCollection))
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            collectionPicker
                .padding(.horizontal, 16)
                .padding(.vertical, 10)

            switch model.selectedCollection {
            case .prompts: favoritePrompts
            case .vibePrompts: favoriteVibePrompts
            case .chats: AIChatHistoryList(chats: model.aiChats)
            }

            if AdManager.isSupported && !model.purchaseManager.isPremiumUserPurchased {
                BannerView()
                    .frame(height: 50)
                    .padding(.bottom, 16)
            }
        }
        .readableFrameWidth()
        .background(AIStudioPalette.canvas.ignoresSafeArea())
        .navigationTitle("Favorites")
        .navigationBarTitleDisplayMode(.inline)
        .onChange(of: model.showsAIChats) { _, showsAIChats in
            if !showsAIChats && model.selectedCollection == .chats {
                model.selectedCollection = .prompts
            }
        }
        // Prompt sheets/alerts
        .sheet(item: $model.route.customizingPrompt, id: \.self) { prompt in
            PromptCustomizeView(title: prompt.act, prompt: prompt.prompt) {
                PromptUsage.record(promptID: prompt.id)
            }
        }
        .sheet(item: $model.route.customizingVibePrompt, id: \.self) { vibePrompt in
            PromptCustomizeView(title: vibePrompt.app, prompt: vibePrompt.prompt) {
                VibePromptUsage.record(vibePromptID: vibePrompt.id)
            }
        }
        .sheet(item: $model.route.editingPrompt, id: \.self) { prompt in
            PromptFormView(
                model: PromptFormModel(prompt: Prompt.Draft(prompt)) { _ in
                    model.route = nil
                }
            )
        }
        .sheet(item: $model.route.editingVibePrompt, id: \.self) { vibePrompt in
            VibePromptFormView(
                model: VibePromptFormModel(prompt: VibePrompt.Draft(vibePrompt)) { _ in
                    model.route = nil
                }
            )
        }
        .sheet(item: $model.route.duplicatingPrompt, id: \.self) { draft in
            PromptFormView(
                model: PromptFormModel(prompt: draft) { _ in
                    model.route = nil
                }
            )
        }
        .sheet(item: $model.route.duplicatingVibePrompt, id: \.self) { draft in
            VibePromptFormView(
                model: VibePromptFormModel(prompt: draft) { _ in
                    model.route = nil
                }
            )
        }
    }

    @ViewBuilder
    private var collectionPicker: some View {
        if dynamicTypeSize.isAccessibilitySize {
            collectionPicker(compact: false)
                .pickerStyle(.menu)
        } else {
            collectionPicker(compact: model.showsAIChats)
                .pickerStyle(.segmented)
        }
    }

    private func collectionPicker(compact: Bool) -> some View {
        Picker("Saved item type", selection: $model.selectedCollection) {
            Text("Prompts").tag(FavoritesViewModel.Collection.prompts)
            Text(compact ? "Vibe" : "Vibe Prompts")
                .accessibilityLabel("Vibe Prompts")
                .tag(FavoritesViewModel.Collection.vibePrompts)
            if model.showsAIChats {
                Text("Chats").tag(FavoritesViewModel.Collection.chats)
            }
        }
    }

    private var rowInsets: EdgeInsets {
        EdgeInsets(top: 5, leading: 16, bottom: 5, trailing: 16)
    }

    @ViewBuilder
    private var favoritePrompts: some View {
        if model.favoritePrompts.isEmpty {
            EmptyFavoritesView(
                title: "No Favorite Prompts",
                message: "Tap the heart on a prompt to keep it close at hand.",
                systemImage: "heart"
            )
        } else {
            List {
                Section("\(model.favoritePrompts.count) saved items") {
                    ForEach(model.favoritePrompts) { prompt in
                        NavigationLink {
                            PromptDetailView(model: PromptDetailModel(prompt: prompt))
                        } label: {
                            PromptRowView(prompt: prompt) {
                                model.onFavorite(prompt)
                            }
                            .contextMenu {
                                Button("Copy", systemImage: "doc.on.doc") { model.onCopy(prompt) }
                                OpenInDefaultLLMButton(
                                    prompt: prompt.prompt,
                                    onNeedsBlanks: { model.route = .customizingPrompt(prompt) }
                                ) {
                                    PromptUsage.record(promptID: prompt.id)
                                }
                                Button("Edit", systemImage: "pencil") { model.onEdit(prompt) }
                                Button("Duplicate", systemImage: "plus.square.on.square") { model.onDuplicate(prompt) }
                                Button("Unfavorite", systemImage: "heart.slash") { model.onFavorite(prompt) }
                                Button("Delete", systemImage: "trash", role: .destructive) { model.onDelete(prompt) }
                            }
                        }
                        .listRowInsets(rowInsets)
                        .listRowSeparator(.hidden)
                        .listRowBackground(Color.clear)
                        .promptSwipeActions(
                            isFavorite: prompt.isFavorite,
                            onFavorite: { model.onFavorite(prompt) },
                            onCopy: { model.onCopy(prompt) },
                            onDelete: { model.onDelete(prompt) }
                        )
                    }
                }
            }
            .listStyle(.plain)
            .navigationLinkIndicatorVisibility(.hidden)
            .scrollContentBackground(.hidden)
        }
    }

    @ViewBuilder
    private var favoriteVibePrompts: some View {
        if model.favoriteVibePrompts.isEmpty {
            EmptyFavoritesView(
                title: "No Favorite Vibe Prompts",
                message: "Tap the heart on a vibe prompt to save your ideas here.",
                systemImage: "sparkles"
            )
        } else {
            List {
                Section("\(model.favoriteVibePrompts.count) saved items") {
                    ForEach(model.favoriteVibePrompts) { vibePrompt in
                        NavigationLink {
                            VibePromptDetailView(model: .init(vibePrompt: vibePrompt))
                        } label: {
                            VibePromptRowView(vibePrompt: vibePrompt) {
                                model.onFavorite(vibePrompt)
                            }
                            .contextMenu {
                                Button("Copy", systemImage: "doc.on.doc") { model.onCopy(vibePrompt) }
                                OpenInDefaultLLMButton(
                                    prompt: vibePrompt.prompt,
                                    onNeedsBlanks: { model.route = .customizingVibePrompt(vibePrompt) }
                                ) {
                                    VibePromptUsage.record(vibePromptID: vibePrompt.id)
                                }
                                Button("Edit", systemImage: "pencil") { model.onEdit(vibePrompt) }
                                Button("Duplicate", systemImage: "plus.square.on.square") { model.onDuplicate(vibePrompt) }
                                Button("Unfavorite", systemImage: "heart.slash") { model.onFavorite(vibePrompt) }
                                Button("Delete", systemImage: "trash", role: .destructive) { model.onDelete(vibePrompt) }
                            }
                        }
                        .listRowInsets(rowInsets)
                        .listRowSeparator(.hidden)
                        .listRowBackground(Color.clear)
                        .promptSwipeActions(
                            isFavorite: vibePrompt.isFavorite,
                            onFavorite: { model.onFavorite(vibePrompt) },
                            onCopy: { model.onCopy(vibePrompt) },
                            onDelete: { model.onDelete(vibePrompt) }
                        )
                    }
                }
            }
            .listStyle(.plain)
            .navigationLinkIndicatorVisibility(.hidden)
            .scrollContentBackground(.hidden)
        }
    }
}

struct EmptyFavoritesView: View {
    let title: LocalizedStringKey
    let message: LocalizedStringKey
    let systemImage: String

    var body: some View {
        ScrollView {
            ContentUnavailableView {
                Label {
                    Text(title)
                } icon: {
                    Image(systemName: systemImage)
                        .foregroundStyle(.tint)
                }
            } description: {
                Text(message)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .frame(maxWidth: .infinity)
            .padding(.top, 24)
        }
        .scrollBounceBehavior(.basedOnSize)
    }
}
