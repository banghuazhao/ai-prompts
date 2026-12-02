import Dependencies
import SharingGRDB
import SwiftUI
import SwiftUINavigation

@Observable
@MainActor
class VibePromptDetailModel {
    @ObservationIgnored
    @Dependency(\.defaultDatabase) var database

    var vibePrompt: VibePrompt

    @CasePathable
    enum Route {
        case editingPrompt
        case customizing
        case runningOnDevice
        case sharingCard
    }

    var route: Route?
    var copiedToClipboard = false

    init(vibePrompt: VibePrompt) {
        self.vibePrompt = vibePrompt
    }

    func onCopy() {
        PromptActions.copy(vibePrompt.prompt)
        recordUse()
        copiedToClipboard = true
        DispatchQueue.main.asyncAfter(deadline: .now() + 2) {
            self.copiedToClipboard = false
        }
    }

    func onFavorite() {
        withErrorReporting {
            var updatedPrompt = vibePrompt
            updatedPrompt.isFavorite.toggle()
            try database.write { db in
                try VibePrompt.update(updatedPrompt).execute(db)
            }
            vibePrompt = updatedPrompt
            PromptActions.favoriteToggled(isFavorite: updatedPrompt.isFavorite)
        }
    }

    var template: PromptTemplate {
        PromptTemplate(vibePrompt.prompt)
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
        VibePromptUsage.record(vibePromptID: vibePrompt.id)
    }

    func onEdit() {
        route = .editingPrompt
    }

    /// Deletes right away and closes the page; the banner that follows offers Undo.
    func onDelete(dismiss: () -> Void) {
        PromptTrash.delete(vibePrompt)
        dismiss()
    }

    func onUpdate(_ newPrompt: VibePrompt) {
        withAnimation {
            route = nil
            vibePrompt = newPrompt
        }
    }
}

struct VibePromptDetailView: View {
    @State var model: VibePromptDetailModel
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        detailContent
            .toolbar { detailActions }
            .sheet(isPresented: Binding($model.route.customizing)) {
                PromptCustomizeView(title: model.vibePrompt.app, prompt: model.vibePrompt.prompt, onUse: model.recordUse)
            }
            .sheet(isPresented: Binding($model.route.runningOnDevice)) {
                PromptRunSheet(title: model.vibePrompt.app, prompt: model.template.runnablePrompt ?? model.vibePrompt.prompt)
            }
            .sheet(isPresented: Binding($model.route.sharingCard)) {
                ShareCardSheet(content: ShareCardContent(title: model.vibePrompt.app, body: model.vibePrompt.prompt))
            }
            .sheet(isPresented: Binding($model.route.editingPrompt)) {
                VibePromptFormView(
                    model: VibePromptFormModel(
                        prompt: VibePrompt.Draft(model.vibePrompt)
                    ) { newPrompt in
                        model.onUpdate(newPrompt)
                    }
                )
            }
    }

    private var detailContent: some View {
        let prompt = model.vibePrompt
        let onRun: (() -> Void)? = OnDeviceAI.isSupported ? { model.onRunOnDevice() } : nil
        let techStack = prompt.techstackArray

        return PromptDetailContent(
            title: prompt.app,
            kind: "Vibe Prompt",
            symbol: "laptopcomputer",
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
            if !prompt.contributor.isEmpty || !techStack.isEmpty {
                VStack(alignment: .leading, spacing: 6) {
                    if !prompt.contributor.isEmpty {
                        Link(destination: prompt.contributorGithubURL) {
                            Label(prompt.contributor, systemImage: "person.crop.circle")
                                .underline()
                        }
                        .accessibilityHint("Opens GitHub profile")
                    }

                    if !techStack.isEmpty {
                        Label(techStack.joined(separator: " · "), systemImage: "square.stack.3d.up")
                            .fixedSize(horizontal: false, vertical: true)
                            .accessibilityLabel("Tech Stack")
                            .accessibilityValue(techStack.formatted())
                    }
                }
            }
        }
    }

    @ToolbarContentBuilder
    private var detailActions: some ToolbarContent {
        ToolbarItemGroup(placement: .topBarTrailing) {
            Button("Edit Vibe Prompt", systemImage: "pencil") {
                Haptics.shared.vibrateIfEnabled()
                model.onEdit()
            }
            .labelStyle(.iconOnly)

            Menu("More", systemImage: "ellipsis") {
                ShareLink(item: "\(model.vibePrompt.app)\n\n\(model.vibePrompt.prompt)") {
                    Label("Share Text", systemImage: "text.alignleft")
                }
                .simultaneousGesture(TapGesture().onEnded { PromptActions.share() })

                Button("Share as Image", systemImage: "photo") {
                    Haptics.shared.vibrateIfEnabled()
                    model.route = .sharingCard
                }

                Divider()

                Button("Delete Vibe Prompt", systemImage: "trash", role: .destructive) {
                    Haptics.shared.vibrateIfEnabled()
                    model.onDelete { dismiss() }
                }
            }
            .labelStyle(.iconOnly)
        }
    }
}

#Preview {
    NavigationStack {
        VibePromptDetailView(
            model: VibePromptDetailModel(
                vibePrompt: VibePrompt(id: 0, app: "Test App", prompt: "This is a test vibe prompt content.", contributor: "Test Contributor", techstack: "Swift, SwiftUI, iOS")
            )
        )
    }
}
