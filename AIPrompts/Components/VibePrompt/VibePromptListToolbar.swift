import SwiftUI
import SwiftUINavigation

struct VibePromptListToolbar: ToolbarContent {
    @Bindable var model: VibePromptListModel

    var body: some ToolbarContent {
        ToolbarItem(placement: .navigationBarLeading) {
            Menu {
                Button("Filter by Tech Stack", systemImage: "line.3.horizontal.decrease") {
                    Haptics.shared.vibrateIfEnabled()
                    model.onTapFilterTechStackSheet()
                }
                Picker("Sort", selection: $model.sortOption) {
                    ForEach(VibePromptListModel.SortOption.allCases) { option in
                        Text(LocalizedStringKey(option.rawValue)).tag(option)
                    }
                }
            } label: {
                Label(
                    "Sort & Filter",
                    systemImage: model.isDefault && model.selectedTechStacks.isEmpty
                        ? "arrow.up.arrow.down"
                        : "arrow.up.arrow.down.circle.fill"
                )
            }
            .help("Sort vibe prompts")
        }

        ToolbarItem(placement: .navigationBarLeading) {
            NavigationLink(value: FavoritesViewModel.Collection.vibePrompts) {
                Label("Favorites", systemImage: "heart")
                    .labelStyle(.iconOnly)
            }
            .accessibilityLabel("Favorites")
            .help("Favorites")
        }

        ToolbarItem(placement: .navigationBarTrailing) {
            Menu {
                Button("Generate Prompt Idea", systemImage: "sparkles") {
                    Haptics.shared.vibrateIfEnabled()
                    model.onGenerateIdea()
                }
                Button("Add from Clipboard", systemImage: "doc.on.clipboard") {
                    Haptics.shared.vibrateIfEnabled()
                    model.onAddFromClipboard()
                }
                .disabled(!model.canAddFromClipboard)
            } label: {
                Label("More", systemImage: "ellipsis")
            }
            .help("More actions")
        }

        ToolbarItem(placement: .navigationBarTrailing) {
            Button {
                Haptics.shared.vibrateIfEnabled()
                model.route = .showingAddVibePrompt
            } label: {
                Image(systemName: "plus")
            }
            .accessibilityLabel("Add vibe prompt")
            .help("Add vibe prompt")
        }
    }
}
