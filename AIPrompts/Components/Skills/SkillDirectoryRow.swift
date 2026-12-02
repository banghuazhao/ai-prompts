import SwiftUI

struct SkillDirectoryRow: View {
    let skill: CatalogSkill
    let rank: Int?
    let isFavorite: Bool
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    var body: some View {
        HStack(spacing: 10) {
            rankLabel

            if dynamicTypeSize.isAccessibilitySize {
                VStack(alignment: .leading, spacing: 6) {
                    title
                    metrics
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            } else {
                title
                    .frame(maxWidth: .infinity, alignment: .leading)
                metrics
            }
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 10)
        .frame(minHeight: 56)
        .contentShape(Rectangle())
        .promptRowSurface()
        .accessibilityElement(children: .combine)
    }

    @ViewBuilder
    private var rankLabel: some View {
        if let rank {
            Text("#\(rank.formatted())")
                .font(.caption.weight(.semibold).monospacedDigit())
                .foregroundStyle(AIStudioPalette.accentInk)
                .fixedSize()
                .frame(minWidth: 30, alignment: .leading)
                .accessibilityLabel("Rank \(rank)")
        } else {
            Image(systemName: "shippingbox")
                .font(.system(size: 15, weight: .semibold))
                .foregroundStyle(AIStudioPalette.accentInk)
                .frame(width: 30, height: 30)
                .background(AIStudioPalette.violet.opacity(0.10), in: RoundedRectangle(cornerRadius: 9))
                .accessibilityHidden(true)
        }
    }

    private var title: some View {
        VStack(alignment: .leading, spacing: 3) {
            HStack(spacing: 5) {
                Text(skill.name)
                    .font(.headline)
                    .foregroundStyle(.primary)
                    .lineLimit(dynamicTypeSize.isAccessibilitySize ? nil : 2)
                if isFavorite {
                    Image(systemName: "heart.fill")
                        .font(.caption2)
                        .foregroundStyle(.pink)
                        .accessibilityLabel("Saved skill")
                }
            }
            Text(skill.source)
                .font(.caption)
                .foregroundStyle(AIStudioPalette.secondaryInk)
                .lineLimit(dynamicTypeSize.isAccessibilitySize ? nil : 1)
        }
        .multilineTextAlignment(.leading)
    }

    private var metrics: some View {
        HStack(spacing: 6) {
            if skill.activity.count > 1, !dynamicTypeSize.isAccessibilitySize {
                installActivity
                    .accessibilityHidden(true)
            }

            if let installs = skill.installs {
                VStack(alignment: .trailing, spacing: 3) {
                    HStack(spacing: 4) {
                        Image(systemName: "arrow.down.to.line")
                            .imageScale(.small)
                        Text(installs, format: .number.notation(.compactName))
                            .monospacedDigit()
                    }
                    .foregroundStyle(AIStudioPalette.secondaryInk)
                    .accessibilityElement(children: .ignore)
                    .accessibilityLabel(Text("\(installs) installs"))

                    if let change = skill.installChange, change != 0 {
                        Text(change, format: .number.notation(.compactName).sign(strategy: .always(includingZero: false)))
                            .foregroundStyle(change > 0 ? Color.green : Color.red)
                            .accessibilityLabel(Text("Install change \(change)"))
                    }
                }
                .font(.caption.weight(.medium))
                .fixedSize(horizontal: true, vertical: false)
            }
        }
    }

    private var installActivity: some View {
        let samples = skill.activity.suffix(8)
        let peak = Double(max(samples.max() ?? 0, 1))

        return HStack(alignment: .bottom, spacing: 1.5) {
            ForEach(Array(samples.enumerated()), id: \.offset) { index, sample in
                Capsule()
                    .fill(AIStudioPalette.accentInk.opacity(index == samples.count - 1 ? 0.85 : 0.36))
                    .frame(width: 2, height: max(2, 17 * Double(sample) / peak))
            }
        }
        .frame(height: 18, alignment: .bottom)
    }
}
