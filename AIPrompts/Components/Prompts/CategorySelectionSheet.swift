//
// Created by Banghua Zhao on 24/07/2025
// Copyright Apps Bay Limited. All rights reserved.
//

import Dependencies
import SharingGRDB
import SwiftUI

struct CategorySelectionSheet: View {
    @Environment(\.dismiss) private var dismiss
    @FetchAll(PromptCategory.all) private var categories
    @State var selectedCategory: PromptCategory.ID?
    /// Number of prompts in the library, shown next to "All" when set.
    var totalCount: Int? = nil
    /// Number of prompts in each category. Categories missing from it show 0 once any count is set.
    var promptCounts: [PromptCategory.ID: Int]? = nil
    let onSelect: (PromptCategory?) -> Void

    var body: some View {
        NavigationStack {
            List {
                categoryRow(Text("All Categories"), count: totalCount, isSelected: selectedCategory == nil) {
                    onSelect(nil)
                }

                ForEach(categories) { category in
                    categoryRow(
                        Text(category.displayTitle),
                        count: promptCounts.map { $0[category.id, default: 0] },
                        isSelected: category.id == selectedCategory
                    ) {
                        selectedCategory = category.id
                        onSelect(category)
                    }
                }
            }
            .listStyle(.insetGrouped)
            .glassSheetBackground()
            .navigationTitle("Categories")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
            }
        }
    }

    private func categoryRow(
        _ title: Text,
        count: Int?,
        isSelected: Bool,
        action: @escaping () -> Void
    ) -> some View {
        Button {
            Haptics.shared.vibrateIfEnabled()
            action()
        } label: {
            HStack(spacing: 10) {
                title
                Spacer(minLength: 8)
                if let count {
                    Text(count, format: .number)
                        .font(.subheadline.monospacedDigit())
                        .foregroundStyle(.secondary)
                        .accessibilityLabel(Text("\(count) prompts"))
                }
                Image(systemName: "checkmark")
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(AIStudioPalette.accentInk)
                    .opacity(isSelected ? 1 : 0)
                    .accessibilityHidden(true)
            }
            .frame(minHeight: 28)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }
}
