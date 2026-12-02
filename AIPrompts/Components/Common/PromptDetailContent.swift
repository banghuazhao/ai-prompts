import SwiftUI

struct PromptDetailContent<Metadata: View>: View {
    let title: String
    let kind: LocalizedStringKey
    let symbol: String
    let prompt: String
    let isFavorite: Bool
    let isCopied: Bool
    let variableCount: Int
    let onFavorite: () -> Void
    let onCopy: () -> Void
    let onCustomize: () -> Void
    let onRun: (() -> Void)?
    let onLaunch: () -> Void
    @ViewBuilder let metadata: Metadata

    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                heading
                primaryActions
                readingSurface

                if variableCount > 0, let onRun {
                    RunOnDeviceCard(action: onRun)
                }

                if "\(title) \(prompt)".looksLikeImagePrompt {
                    CreateImageButton(text: prompt, title: title) {
                        ImagePlaygroundCardLabel()
                    }
                    .buttonStyle(.plain)
                }

                LLMQuickLaunchSection(prompt: prompt, onLaunch: onLaunch, onNeedsBlanks: onCustomize)
            }
            .frame(maxWidth: 680, alignment: .leading)
            .padding(16)
            .frame(maxWidth: .infinity)
        }
        .background(AIStudioPalette.canvas.ignoresSafeArea())
        .navigationBarTitleDisplayMode(.inline)
    }

    private var heading: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(alignment: .top, spacing: 12) {
                VStack(alignment: .leading, spacing: 5) {
                    Label {
                        Text(kind)
                            .foregroundStyle(.secondary)
                    } icon: {
                        Image(systemName: symbol)
                            .foregroundStyle(colorScheme == .dark ? AIStudioPalette.cyan : AIStudioPalette.violet)
                    }
                    .font(.subheadline.weight(.semibold))

                    Text(title)
                        .font(.largeTitle.bold())
                        .fixedSize(horizontal: false, vertical: true)
                        .accessibilityAddTraits(.isHeader)
                }

                Spacer(minLength: 0)

                Button(action: onFavorite) {
                    Image(systemName: isFavorite ? "heart.fill" : "heart")
                        .font(.title3)
                        .foregroundStyle(isFavorite ? Color.pink : Color.secondary)
                        .frame(minWidth: 44, minHeight: 44)
                        .background(AIStudioPalette.surface, in: Circle())
                        .overlay(Circle().strokeBorder(AIStudioPalette.border))
                }
                .buttonStyle(.plain)
                .accessibilityLabel(isFavorite ? "Remove from Favorites" : "Add to Favorites")
            }

            metadata
                .font(.subheadline)
                .foregroundStyle(.secondary)
        }
    }

    private var primaryActions: some View {
        ViewThatFits(in: .horizontal) {
            HStack(spacing: 8) {
                actionButtons(expanded: false)
            }

            VStack(alignment: .leading, spacing: 8) {
                actionButtons(expanded: true)
            }
        }
        .buttonBorderShape(.roundedRectangle(radius: 12))
        .controlSize(.small)
        .font(.subheadline.weight(.semibold))
    }

    @ViewBuilder
    private func actionButtons(expanded: Bool) -> some View {
        Button {
            Haptics.shared.vibrateIfEnabled()
            onCopy()
        } label: {
            Label(isCopied ? "Copied!" : "Copy Prompt", systemImage: isCopied ? "checkmark" : "doc.on.doc")
                .fixedSize(horizontal: !expanded, vertical: true)
                .frame(maxWidth: expanded ? .infinity : nil, minHeight: 44)
        }
        .buttonStyle(.borderedProminent)
        .tint(AIStudioPalette.violet)
        .disabled(isCopied)

        if variableCount > 0 {
            secondaryAction("Customize & Use", symbol: "slider.horizontal.3", expanded: expanded, action: onCustomize)
                .accessibilityHint(variableCount == 1 ? "Fill in 1 blank before copying or launching" : "Fill in \(variableCount) blanks before copying or launching")
        } else if let onRun {
            secondaryAction("Run on Device", symbol: "sparkles", expanded: expanded, action: onRun)
                .accessibilityHint("Free and private with Apple Intelligence")
        }
    }

    private func secondaryAction(
        _ title: LocalizedStringKey,
        symbol: String,
        expanded: Bool,
        action: @escaping () -> Void
    ) -> some View {
        Button {
            Haptics.shared.vibrateIfEnabled()
            action()
        } label: {
            Label(title, systemImage: symbol)
                .fixedSize(horizontal: !expanded, vertical: true)
                .frame(maxWidth: expanded ? .infinity : nil, minHeight: 44)
        }
        .buttonStyle(.bordered)
        .tint(.primary)
    }

    private var readingSurface: some View {
        let stats = PromptStats(prompt)

        return VStack(alignment: .leading, spacing: 12) {
            ViewThatFits(in: .horizontal) {
                HStack(alignment: .firstTextBaseline, spacing: 12) {
                    promptHeading
                        .fixedSize()
                    Spacer(minLength: 0)
                    statsLabel(stats)
                        .fixedSize()
                }

                VStack(alignment: .leading, spacing: 4) {
                    promptHeading
                    statsLabel(stats)
                }
            }

            Divider()

            TranslatablePromptText(text: prompt)
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(AIStudioPalette.surface, in: .rect(cornerRadius: 16))
        .overlay(RoundedRectangle(cornerRadius: 16).strokeBorder(AIStudioPalette.border))
    }

    private var promptHeading: some View {
        Text("Prompt")
            .font(.headline)
            .accessibilityAddTraits(.isHeader)
    }

    private func statsLabel(_ stats: PromptStats) -> some View {
        Text("\(stats.words) words · ~\(stats.estimatedTokens) tokens")
            .font(.footnote)
            .monospacedDigit()
            .foregroundStyle(.secondary)
    }
}
