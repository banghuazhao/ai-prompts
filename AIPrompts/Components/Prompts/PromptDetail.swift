import Dependencies
import SwiftUI
import SwiftUINavigation
import SharingGRDB

@Observable
@MainActor
class PromptDetailModel {
    @ObservationIgnored
    @Dependency(\.defaultDatabase) var database

    var prompt: Prompt

    @CasePathable
    enum Route {
        case editingPrompt
        case customizing
        case runningOnDevice
        case sharingCard
    }

    var route: Route?

    var copiedToClipboard = false

    init(prompt: Prompt) {
        self.prompt = prompt
    }
    
    func onCopy() {
        PromptActions.copy(prompt.prompt)
        recordUse()
        copiedToClipboard = true
        DispatchQueue.main.asyncAfter(deadline: .now() + 2) {
            self.copiedToClipboard = false
        }
    }

    func onFavorite() {
        withErrorReporting {
            var updatedPrompt = prompt
            updatedPrompt.isFavorite.toggle()
            try database.write { db in
                try Prompt.update(updatedPrompt).execute(db)
            }
            prompt = updatedPrompt
            PromptActions.favoriteToggled(isFavorite: updatedPrompt.isFavorite)
        }
    }

    var template: PromptTemplate {
        PromptTemplate(prompt.prompt)
    }

    func onCustomize() {
        route = .customizing
    }

    /// Runs the prompt right away when every blank has a value, otherwise asks for them first.
    func onRunOnDevice() {
        if template.runnablePrompt == nil {
            route = .customizing
        } else {
            route = .runningOnDevice
            recordUse()
        }
    }

    func recordUse() {
        PromptUsage.record(promptID: prompt.id)
    }

    func onEdit() {
        route = .editingPrompt
    }

    /// Deletes right away and closes the page; the banner that follows offers Undo.
    func onDelete(dismiss: () -> Void) {
        PromptTrash.delete(prompt)
        dismiss()
    }

    func onUpdate(_ newPrompt: Prompt) {
        withAnimation {
            route = nil
            prompt = newPrompt
        }
    }
}

struct PromptDetailView: View {
    @State var model: PromptDetailModel
    @Environment(\.dismiss) private var dismiss
    @Environment(\.promptCategories) private var categories

    private var category: PromptCategory? {
        model.prompt.categoryID.flatMap { categories[$0] }
    }

    var body: some View {
        detailContent
            .toolbar { detailActions }
            .sheet(isPresented: Binding($model.route.customizing)) {
                PromptCustomizeView(title: model.prompt.act, prompt: model.prompt.prompt, onUse: model.recordUse)
            }
            .sheet(isPresented: Binding($model.route.runningOnDevice)) {
                PromptRunSheet(title: model.prompt.act, prompt: model.template.runnablePrompt ?? model.prompt.prompt)
            }
            .sheet(isPresented: Binding($model.route.sharingCard)) {
                ShareCardSheet(content: ShareCardContent(title: model.prompt.act, body: model.prompt.prompt))
            }
            .sheet(isPresented: Binding($model.route.editingPrompt)) {
                PromptFormView(
                    model: PromptFormModel(
                        prompt: Prompt.Draft(model.prompt)
                    ) { newPrompt in
                        model.onUpdate(newPrompt)
                    }
                )
            }
    }

    private var detailContent: some View {
        let prompt = model.prompt
        let onRun: (() -> Void)? = OnDeviceAI.isSupported ? { model.onRunOnDevice() } : nil

        return PromptDetailContent(
            title: prompt.act,
            kind: "AI Prompt",
            symbol: "text.bubble",
            prompt: prompt.prompt,
            isFavorite: prompt.isFavorite,
            isCopied: model.copiedToClipboard,
            variableCount: model.template.variables.count,
            onFavorite: model.onFavorite,
            onCopy: model.onCopy,
            onCustomize: model.onCustomize,
            onRun: onRun,
            onLaunch: model.recordUse
        ) {
            if category != nil || prompt.forDevs {
                ViewThatFits(in: .horizontal) {
                    HStack(spacing: 16) {
                        metadata
                    }
                    .fixedSize(horizontal: true, vertical: false)

                    VStack(alignment: .leading, spacing: 6) {
                        metadata
                    }
                }
            }
        }
    }

    @ToolbarContentBuilder
    private var detailActions: some ToolbarContent {
        ToolbarItemGroup(placement: .topBarTrailing) {
            Button("Edit Prompt", systemImage: "pencil") {
                Haptics.shared.vibrateIfEnabled()
                model.onEdit()
            }
            .labelStyle(.iconOnly)

            Menu("More", systemImage: "ellipsis") {
                ShareLink(item: "\(model.prompt.act)\n\n\(model.prompt.prompt)") {
                    Label("Share Text", systemImage: "text.alignleft")
                }
                .simultaneousGesture(TapGesture().onEnded { PromptActions.share() })

                Button("Share as Image", systemImage: "photo") {
                    Haptics.shared.vibrateIfEnabled()
                    model.route = .sharingCard
                }

                Divider()

                Button("Delete Prompt", systemImage: "trash", role: .destructive) {
                    Haptics.shared.vibrateIfEnabled()
                    model.onDelete { dismiss() }
                }
            }
            .labelStyle(.iconOnly)
        }
    }

    @ViewBuilder
    private var metadata: some View {
        if let category {
            Label(category.displayTitle, systemImage: "square.grid.2x2")
        }

        if model.prompt.forDevs {
            Label("For Developers", systemImage: "chevron.left.forwardslash.chevron.right")
        }
    }
}

#Preview {
    NavigationStack {
        PromptDetailView(
            model: PromptDetailModel(
                prompt: Prompt(id: 1, act: "Test Prompt", prompt: "This is a test prompt content.", forDevs: true)
            )
        )
    }
}
