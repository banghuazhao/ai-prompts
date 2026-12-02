import SwiftUI

struct SkillMarkdownView: View {
    let markdown: String

    @State private var expanded = false

    var body: some View {
        let document = documentBody
        let preview = document.prefix(950)
        let hasMore = preview.endIndex != document.endIndex
        let visibleMarkdown = expanded || !hasMore ? document : String(previewContent(preview))

        VStack(alignment: .leading, spacing: 12) {
            Text("SKILL.md")
                .font(.headline)
                .accessibilityAddTraits(.isHeader)

            Divider()

            if !visibleMarkdown.isEmpty {
                MarkdownView(markdown: visibleMarkdown)
                    .textSelection(.enabled)
                    .environment(\.openURL, OpenURLAction { url in
                        guard url.scheme?.lowercased() == "https", url.host != nil else { return .discarded }
                        return .systemAction
                    })
            }

            if hasMore {
                Button {
                    expanded.toggle()
                } label: {
                    Label(expanded ? "Show Less" : "Show Full SKILL.md", systemImage: expanded ? "chevron.up" : "chevron.down")
                        .font(.subheadline.weight(.semibold))
                        .frame(minHeight: 44)
                }
                .tint(AIStudioPalette.accentInk)
                .accessibilityIdentifier("toggleSkillMarkdown")
            }
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .promptRowSurface()
    }

    /// Code in the collapsed preview should be complete before exposing its Copy button.
    private func previewContent(_ prefix: Substring) -> Substring {
        let lineEnd = prefix.lastIndex(of: "\n") ?? prefix.endIndex
        let completeLines = prefix[..<lineEnd]
        var openFence: (marker: String, startIndex: String.Index)?

        for line in completeLines.split(separator: "\n") {
            let trimmed = line.trimmingCharacters(in: .whitespaces)
            if let fence = openFence {
                if trimmed.hasPrefix(fence.marker) { openFence = nil }
            } else if let marker = ["```", "~~~"].first(where: { trimmed.hasPrefix($0) }) {
                openFence = (marker, line.startIndex)
            }
        }

        return completeLines[..<(openFence?.startIndex ?? completeLines.endIndex)]
    }

    /// Skill snapshots can include YAML frontmatter before the document content.
    private var documentBody: String {
        let normalized = markdown.replacingOccurrences(of: "\r\n", with: "\n")
        guard normalized.hasPrefix("---\n") else { return normalized }
        let lines = normalized.split(separator: "\n", omittingEmptySubsequences: false)
        guard let end = lines.indices.dropFirst().first(where: { lines[$0] == "---" }) else { return normalized }
        let body = lines.dropFirst(end + 1).joined(separator: "\n")
        return body.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? normalized : body
    }
}
