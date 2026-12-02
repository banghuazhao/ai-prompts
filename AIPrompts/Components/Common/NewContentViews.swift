//
// Created by Banghua Zhao on 25/09/2026
// Copyright Apps Bay Limited. All rights reserved.
//

import SwiftUI

/// Marks prompts delivered by a recent content update.
struct NewBadge: View {
    var body: some View {
        Text("NEW")
            .font(.caption2.weight(.bold))
            .padding(.horizontal, 6)
            .padding(.vertical, 2)
            .background(AIStudioPalette.violet.opacity(0.10), in: Capsule())
            .foregroundStyle(AIStudioPalette.accentInk)
            .accessibilityLabel(Text("New prompt"))
    }
}

/// Banner at the top of a list announcing newly added prompts.
struct NewPromptsBanner: View {
    let count: Int
    let action: () -> Void

    var body: some View {
        Button {
            Haptics.shared.vibrateIfEnabled()
            action()
        } label: {
            HStack(spacing: 8) {
                Image(systemName: "sparkles")
                    .foregroundStyle(AIStudioPalette.accentInk)
                    .accessibilityHidden(true)
                Text(count == 1 ? "1 new prompt added" : "\(count) new prompts added")
                    .foregroundStyle(.primary)
                Spacer(minLength: 4)
                Image(systemName: "chevron.right")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(.secondary)
                    .accessibilityHidden(true)
            }
            .font(.subheadline.weight(.semibold))
            .padding(.horizontal, 12)
            .padding(.vertical, 6)
            .frame(minHeight: 44)
            .background(AIStudioPalette.violet.opacity(0.08), in: RoundedRectangle(cornerRadius: 12))
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }
}
