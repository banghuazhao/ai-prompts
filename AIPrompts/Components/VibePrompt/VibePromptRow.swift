import SwiftUI

struct VibePromptRowView: View {
    let vibePrompt: VibePrompt
    let onFavorite: () -> Void

    var body: some View {
        let techStack = vibePrompt.techstackArray
        let hiddenCount = techStack.count - min(2, techStack.count)

        PromptLibraryRow(
            title: vibePrompt.app,
            preview: vibePrompt.prompt,
            symbol: "laptopcomputer.and.iphone",
            isNew: vibePrompt.isNew,
            isFavorite: vibePrompt.isFavorite,
            onFavorite: onFavorite,
            onCopy: {
                PromptActions.copy(vibePrompt.prompt)
                VibePromptUsage.record(vibePromptID: vibePrompt.id)
            }
        ) {
            if !techStack.isEmpty {
                HStack(spacing: 5) {
                    Text(techStack.prefix(2).joined(separator: " · "))
                        .lineLimit(1)
                    if hiddenCount > 0 {
                        Text("+\(hiddenCount)")
                            .monospacedDigit()
                            .fixedSize()
                            .accessibilityLabel("\(hiddenCount) more technologies")
                    }
                }
            }
        }
    }
}

#Preview {
    List {
        VibePromptRowView(vibePrompt: VibePrompt(
            id: 0,
            app: "Todo List",
            prompt: "Create a responsive todo app with HTML5, CSS3 and vanilla JavaScript.",
            contributor: "f",
            techstack: "HTML,CSS,JavaScript"
        )) {}
        VibePromptRowView(vibePrompt: VibePrompt(
            id: 0,
            app: "Weather Dashboard",
            prompt: "Build a comprehensive weather dashboard using HTML5, CSS3, JavaScript and the OpenWeatherMap API.",
            contributor: "f",
            techstack: "HTML,CSS,JavaScript,API"
        )) {}
    }
}
