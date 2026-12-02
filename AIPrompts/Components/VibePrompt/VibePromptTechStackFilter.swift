import SwiftUI
import SwiftUIFlowLayout

struct VibePromptTechStackFilter: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @Bindable var model: VibePromptListModel

    var body: some View {
        NavigationStack {
            ScrollView {
                let selected = Set(model.selectedTechStacks)
                let stacks = Set(model.allTechStacks).union(selected).sorted()
                Group {
                    if dynamicTypeSize.isAccessibilitySize {
                        LazyVStack(alignment: .leading, spacing: 8) {
                            ForEach(stacks, id: \.self) { stack in
                                stackButton(stack, isSelected: selected.contains(stack))
                            }
                        }
                    } else {
                        FlowLayout(items: stacks) { stack in
                            stackButton(stack, isSelected: selected.contains(stack))
                        }
                    }
                }
                .padding(18)
            }
            .navigationTitle("Filter by Tech Stack")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarLeading) {
                    Button("Clear") {
                        Haptics.shared.vibrateIfEnabled()
                        model.selectedTechStacks = []
                    }
                    .disabled(model.selectedTechStacks.isEmpty)
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") { dismiss() }
                }
            }
        }
        .presentationDetents([.medium, .large])
        .presentationDragIndicator(.visible)
    }

    private func stackButton(_ stack: String, isSelected: Bool) -> some View {
        Button {
            Haptics.shared.vibrateIfEnabled()
            model.onSelectTechStack(stack)
        } label: {
            HStack(spacing: 6) {
                Text(stack)
                if isSelected {
                    Image(systemName: "checkmark")
                        .accessibilityHidden(true)
                }
            }
            .font(.subheadline.weight(.semibold))
            .foregroundStyle(isSelected ? AIStudioPalette.accentInk : Color.primary)
            .padding(.horizontal, 12)
            .padding(.vertical, 6)
            .frame(minHeight: 44)
            .background(isSelected ? AIStudioPalette.violet.opacity(0.12) : AIStudioPalette.surface, in: Capsule())
            .overlay {
                Capsule()
                    .strokeBorder(isSelected ? AIStudioPalette.accentInk.opacity(0.35) : AIStudioPalette.border)
                    .allowsHitTesting(false)
            }
            .contentShape(Capsule())
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }
}
