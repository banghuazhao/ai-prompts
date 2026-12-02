import SwiftUI

struct PromptRowView: View {
    let prompt: Prompt
    var showsActions = true
    let onFavorite: () -> Void

    @Environment(\.promptCategories) private var categories

    var body: some View {
        PromptLibraryRow(
            title: prompt.act,
            preview: prompt.prompt,
            symbol: prompt.forDevs ? "chevron.left.forwardslash.chevron.right" : "text.quote",
            isNew: prompt.isNew,
            isFavorite: prompt.isFavorite,
            showsActions: showsActions,
            onFavorite: onFavorite,
            onCopy: {
                PromptActions.copy(prompt.prompt)
                PromptUsage.record(promptID: prompt.id)
            }
        ) {
            if let category = prompt.categoryID.flatMap({ categories[$0] }) {
                Text(category.displayTitle)
                    .lineLimit(1)
            } else if prompt.forDevs {
                Text("For Developers")
            }
        }
    }
}

#Preview {
    List {
        PromptRowView(prompt: Prompt(
            id: 1,
            act: "JavaScript Console",
            prompt: "I want you to act as a javascript console. I will type commands and you will reply with what the javascript console should show.",
            forDevs: true
        ), onFavorite: {})
        PromptRowView(prompt: Prompt(
            id: 1,
            act: "English Translator",
            prompt: "I want you to act as an English translator, spelling corrector and improver.",
            forDevs: false
        ), onFavorite: {})
    }
}
