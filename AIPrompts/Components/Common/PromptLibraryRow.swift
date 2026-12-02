import SwiftUI

/// The shared library, search and favorites row, including its independent quick actions.
struct PromptLibraryRow<Metadata: View>: View {
    let title: String
    let preview: String
    let symbol: String
    let isNew: Bool
    let isFavorite: Bool
    var showsActions = true
    let onFavorite: () -> Void
    let onCopy: () -> Void
    @ViewBuilder let metadata: Metadata

    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @State private var copyFeedback: UUID?

    var body: some View {
        HStack(alignment: .center, spacing: 6) {
            HStack(alignment: .top, spacing: 10) {
                Image(systemName: symbol)
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundStyle(AIStudioPalette.accentInk)
                    .frame(width: 32, height: 32)
                    .background(AIStudioPalette.violet.opacity(0.10), in: RoundedRectangle(cornerRadius: 10))
                    .accessibilityHidden(true)

                VStack(alignment: .leading, spacing: 4) {
                    Text(title)
                        .font(.headline)
                        .foregroundStyle(.primary)
                        .lineLimit(dynamicTypeSize.isAccessibilitySize ? nil : 2)

                    Text(preview)
                        .font(.subheadline)
                        .foregroundStyle(AIStudioPalette.secondaryInk)
                        .lineLimit(2)

                    metadataLine
                }
                .multilineTextAlignment(.leading)
                .padding(.vertical, 2)
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            .accessibilityElement(children: .combine)

            if showsActions {
                VStack(spacing: 0) {
                    Button {
                        Haptics.shared.vibrateIfEnabled()
                        onFavorite()
                    } label: {
                        actionIcon(isFavorite ? "heart.fill" : "heart")
                            .foregroundStyle(isFavorite ? Color.red : Color.secondary)
                    }
                    .accessibilityLabel(isFavorite ? "Remove from favorites" : "Add to favorites")

                    Button {
                        Haptics.shared.vibrateIfEnabled()
                        onCopy()
                        copyFeedback = UUID()
                    } label: {
                        actionIcon(copyFeedback == nil ? "doc.on.doc" : "checkmark")
                            .foregroundStyle(AIStudioPalette.accentInk)
                    }
                    .accessibilityLabel(copyFeedback == nil ? "Copy prompt" : "Prompt copied")
                }
                .buttonStyle(.borderless)
            }
        }
        .padding(.leading, 12)
        .padding(.trailing, showsActions ? 2 : 12)
        .padding(.vertical, 8)
        .contentShape(Rectangle())
        .promptRowSurface()
        .task(id: copyFeedback) {
            guard copyFeedback != nil else { return }
            try? await Task.sleep(for: .seconds(2))
            if !Task.isCancelled {
                copyFeedback = nil
            }
        }
    }

    private var metadataLine: some View {
        let layout = dynamicTypeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: 4))
            : AnyLayout(HStackLayout(spacing: 6))
        return layout {
            metadata
            if isNew {
                NewBadge()
            }
        }
        .font(.caption.weight(.medium))
        .foregroundStyle(AIStudioPalette.secondaryInk)
    }

    private func actionIcon(_ symbol: String) -> some View {
        Image(systemName: symbol)
            .font(.system(size: 17, weight: .medium))
            .frame(width: 44, height: 44)
            .contentShape(Rectangle())
    }
}
