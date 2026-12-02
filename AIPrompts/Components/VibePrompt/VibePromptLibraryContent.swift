import SwiftUI
import SwiftUINavigation

struct VibePromptLibraryContent: View {
    @Bindable var model: VibePromptListModel

    var body: some View {
        List {
            // Filtering and sorting run once per update rather than for every use below.
            let visibleVibePrompts = model.filteredVibePrompts

            LibraryFilterButton(
                title: "Tech stacks",
                selection: model.selectedTechStacks.isEmpty ? Text("All") : Text("\(model.selectedTechStacks.count) Selected"),
                symbol: "laptopcomputer.and.iphone"
            ) {
                model.onTapFilterTechStackSheet()
            }
            .listRowInsets(EdgeInsets(top: 12, leading: 18, bottom: 8, trailing: 18))
            .listRowBackground(Color.clear)
            .listRowSeparator(.hidden)

            if !model.selectedTechStacks.isEmpty {
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 8) {
                        ForEach(model.selectedTechStacks, id: \.self) { techStack in
                            Button {
                                Haptics.shared.vibrateIfEnabled()
                                model.onDeselectTechStack(techStack)
                            } label: {
                                Label(techStack, systemImage: "xmark.circle")
                                    .font(.subheadline.weight(.medium))
                                    .foregroundStyle(AIStudioPalette.accentInk)
                                    .padding(.horizontal, 10)
                                    .frame(minHeight: 44)
                                    .background(AIStudioPalette.violet.opacity(0.10), in: Capsule())
                                    .contentShape(Capsule())
                            }
                            .buttonStyle(.plain)
                            .accessibilityLabel("Remove \(techStack) filter")
                        }
                    }
                }
                .scrollClipDisabled()
                .listRowInsets(EdgeInsets(top: 0, leading: 18, bottom: 12, trailing: 18))
                .listRowBackground(Color.clear)
                .listRowSeparator(.hidden)
            }

            HStack {
                Text(model.searchText.isEmpty ? LocalizedStringKey("Explore builds") : "Search results")
                    .font(.title3.weight(.semibold))
                    .accessibilityAddTraits(.isHeader)
                Spacer()
                Text(visibleVibePrompts.count, format: .number)
                    .font(.subheadline.monospacedDigit())
                    .foregroundStyle(.secondary)
                    .accessibilityLabel(Text("\(visibleVibePrompts.count) prompts"))
            }
            .listRowInsets(EdgeInsets(top: 4, leading: 18, bottom: 7, trailing: 18))
            .listRowBackground(Color.clear)
            .listRowSeparator(.hidden)

            ForEach(visibleVibePrompts) { vibePrompt in
                VibePromptListRow(model: model, vibePrompt: vibePrompt)
            }

            if visibleVibePrompts.isEmpty {
                ContentUnavailableView(
                    model.searchText.isEmpty ? "No builds here yet" : "No matching builds",
                    systemImage: "sparkle.magnifyingglass",
                    description: Text(model.searchText.isEmpty ? "Try another tech stack filter." : "Try a different search term.")
                )
                .listRowBackground(Color.clear)
                .listRowSeparator(.hidden)
            }
        }
        .scrollDismissesKeyboard(.immediately)
        .listStyle(.plain)
        .navigationLinkIndicatorVisibility(.hidden)
        .scrollContentBackground(.hidden)
        .background(AIStudioPalette.canvas)
        .searchable(text: $model.searchText, prompt: "Search prompts")
        .searchSuggestions {
            // Recent searches while the field is empty; typing filters the list instead.
            if model.searchText.isEmpty {
                ForEach(model.recentSearches, id: \.self) { search in
                    Label(search, systemImage: "clock.arrow.circlepath")
                        .searchCompletion(search)
                }
            }
        }
        .onSubmit(of: .search) {
            model.rememberSearch()
        }
        .onAppear {
            model.reloadRecentSearches()
        }
        .navigationTitle("Vibe Prompts")
        .navigationBarTitleDisplayMode(.inline)
        .navigationDestination(for: FavoritesViewModel.Collection.self) { collection in
            FavoritesView(initialCollection: collection)
        }
        .toolbar { VibePromptListToolbar(model: model) }
    }
}
