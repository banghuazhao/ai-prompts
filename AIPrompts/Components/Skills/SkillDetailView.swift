import Charts
import SwiftUI

struct SkillDetailView: View {
    let skill: CatalogSkill
    @Binding var isFavorite: Bool

    @State private var detail: CatalogSkillDetail?
    @State private var loadFailed = false
    @State private var loadAttempt = 0
    @State private var copiedCommand = false
    @ScaledMetric(relativeTo: .footnote) private var chartHeight = 116.0

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                heading
                installation(installationCommand)

                if let detail {
                    if detail.summary != nil || !detail.summaryHighlights.isEmpty {
                        summary(detail)
                    }
                    if let markdown = detail.markdown, !markdown.isEmpty {
                        SkillMarkdownView(markdown: markdown)
                    } else {
                        section("SKILL.md") {
                            Text("Skill file unavailable.")
                                .foregroundStyle(AIStudioPalette.secondaryInk)
                        }
                    }
                    information(detail)
                    if detail.skill.activity.count > 1 {
                        activity(detail.skill.activity)
                    }
                    audits(detail.audits)
                } else {
                    requestState
                }
            }
            .frame(maxWidth: 680, alignment: .leading)
            .padding(16)
            .frame(maxWidth: .infinity)
        }
        .background(AIStudioPalette.canvas.ignoresSafeArea())
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            if let websiteURL {
                ToolbarItem(placement: .topBarTrailing) {
                    Link(destination: websiteURL) {
                        Label("Open on Skills.sh", systemImage: "arrow.up.right")
                            .labelStyle(.iconOnly)
                    }
                    .accessibilityIdentifier("openSkillWebsite")
                }
            }
        }
        .task(id: loadAttempt) {
            await load()
        }
        .task(id: copiedCommand) {
            guard copiedCommand else { return }
            try? await Task.sleep(for: .seconds(2))
            if !Task.isCancelled {
                copiedCommand = false
            }
        }
    }

    private var websiteURL: URL? {
        detail?.skill.websiteURL ?? skill.websiteURL
    }

    private var installationCommand: String? {
        if let command = detail?.installationCommand { return command }
        guard skill.githubRepository != nil else { return nil }
        return skill.installationCommand
    }

    private var heading: some View {
        HStack(alignment: .top, spacing: 12) {
            VStack(alignment: .leading, spacing: 6) {
                Text(skill.name)
                    .font(.largeTitle.bold())
                    .fixedSize(horizontal: false, vertical: true)
                    .accessibilityAddTraits(.isHeader)

                Text(skill.source)
                    .font(.subheadline)
                    .foregroundStyle(AIStudioPalette.secondaryInk)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .frame(maxWidth: .infinity, alignment: .leading)

            Button {
                isFavorite.toggle()
            } label: {
                Image(systemName: isFavorite ? "heart.fill" : "heart")
                    .font(.title3)
                    .foregroundStyle(isFavorite ? Color.pink : Color.secondary)
                    .frame(minWidth: 44, minHeight: 44)
                    .background(AIStudioPalette.surface, in: Circle())
                    .overlay(Circle().strokeBorder(AIStudioPalette.border).allowsHitTesting(false))
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel(isFavorite ? "Remove from favorites" : "Add to favorites")
            .accessibilityIdentifier("toggleSkillFavorite")
        }
    }

    private var requestState: some View {
        VStack(alignment: .leading, spacing: 12) {
            if loadFailed {
                Text("Couldn’t load skill details")
                    .font(.headline)
                    .accessibilityAddTraits(.isHeader)
                Button("Try Again", systemImage: "arrow.clockwise") {
                    loadFailed = false
                    loadAttempt += 1
                }
                .buttonStyle(.bordered)
            } else {
                ProgressView("Loading skill details…")
            }
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .promptRowSurface()
    }

    private func installation(_ command: String?) -> some View {
        section("Installation") {
            if let command, !command.isEmpty {
                Text(command)
                    .font(.system(.footnote, design: .monospaced))
                    .textSelection(.enabled)
                    .fixedSize(horizontal: false, vertical: true)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(12)
                    .background(AIStudioPalette.canvas, in: .rect(cornerRadius: 10))

                HStack(spacing: 8) {
                    Button {
                        Haptics.shared.vibrateIfEnabled()
                        PromptActions.copy(command)
                        copiedCommand = true
                    } label: {
                        Label(copiedCommand ? "Copied!" : "Copy Command", systemImage: copiedCommand ? "checkmark" : "doc.on.doc")
                            .multilineTextAlignment(.center)
                            .frame(maxWidth: .infinity, minHeight: 44)
                    }
                    .buttonStyle(.borderedProminent)
                    .tint(AIStudioPalette.violet)
                    .accessibilityIdentifier("copySkillInstallCommand")

                    ShareLink(item: command) {
                        Label("Share Install Command", systemImage: "square.and.arrow.up")
                            .labelStyle(.iconOnly)
                            .frame(minWidth: 44, minHeight: 44)
                    }
                    .buttonStyle(.bordered)
                    .tint(AIStudioPalette.accentInk)
                }
                .font(.subheadline.weight(.semibold))
                .buttonBorderShape(.roundedRectangle(radius: 10))

                Text("Run this command in a terminal on your computer.")
                    .font(.footnote)
                    .foregroundStyle(AIStudioPalette.secondaryInk)
            } else if let websiteURL {
                Link(destination: websiteURL) {
                    Label("View installation on Skills.sh", systemImage: "arrow.up.right")
                        .frame(minHeight: 44, alignment: .leading)
                }
                .foregroundStyle(AIStudioPalette.accentInk)
            } else {
                Text("Install command unavailable.")
                    .foregroundStyle(AIStudioPalette.secondaryInk)
            }
        }
    }

    private func summary(_ detail: CatalogSkillDetail) -> some View {
        section("Summary") {
            if let summary = detail.summary {
                Text(summary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            ForEach(Array(detail.summaryHighlights.enumerated()), id: \.offset) { _, highlight in
                HStack(alignment: .firstTextBaseline, spacing: 8) {
                    Text("•")
                        .foregroundStyle(AIStudioPalette.accentInk)
                        .accessibilityHidden(true)
                    Text(highlight)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
        }
    }

    private func information(_ detail: CatalogSkillDetail) -> some View {
        section("Skill Information") {
            LabeledContent("Installs") {
                if let installs = detail.skill.installs {
                    Text(installs, format: .number)
                        .monospacedDigit()
                } else if let installs = detail.installsDisplay {
                    Text(installs)
                        .monospacedDigit()
                } else {
                    Text("Unavailable")
                }
            }

            if let sourceURL = detail.repositoryURL {
                Divider()
                let title: LocalizedStringKey = detail.skill.githubRepository == nil ? "Publisher" : "Repository"
                LabeledContent(title) {
                    Link(destination: sourceURL) {
                        Label(detail.skill.source, systemImage: "arrow.up.right")
                            .multilineTextAlignment(.trailing)
                            .frame(minHeight: 44, alignment: .trailing)
                    }
                    .foregroundStyle(AIStudioPalette.accentInk)
                }
            }
            if let stars = detail.githubStarsDisplay {
                Divider()
                LabeledContent("GitHub Stars", value: stars)
            } else if let stars = detail.githubStars {
                Divider()
                LabeledContent("GitHub Stars") {
                    Text(stars, format: .number)
                        .monospacedDigit()
                }
            }
            if let firstSeen = detail.firstSeen {
                Divider()
                LabeledContent("First Seen", value: firstSeen)
            }
        }
    }

    private func activity(_ installs: [Int]) -> some View {
        section("Activity") {
            Text("Weekly installs")
                .font(.subheadline)
                .foregroundStyle(AIStudioPalette.secondaryInk)
            Chart(Array(installs.enumerated()), id: \.offset) { week, count in
                AreaMark(x: .value("Week", week + 1), y: .value("Installs", count))
                    .foregroundStyle(AIStudioPalette.violet.opacity(0.10))
                    .accessibilityHidden(true)
                LineMark(x: .value("Week", week + 1), y: .value("Installs", count))
                    .foregroundStyle(AIStudioPalette.accentInk)
            }
            .chartXAxis(.hidden)
            .chartYAxis {
                AxisMarks(values: .automatic(desiredCount: 3)) { value in
                    AxisGridLine()
                    AxisValueLabel {
                        if let count = value.as(Int.self) {
                            Text(count, format: .number.notation(.compactName))
                        }
                    }
                }
            }
            .frame(height: chartHeight)
            .accessibilityLabel("Weekly install activity")
        }
    }

    private func audits(_ audits: [CatalogSkillAudit]) -> some View {
        section("Security Audits") {
            if audits.isEmpty {
                Text("Audit results unavailable.")
                    .foregroundStyle(AIStudioPalette.secondaryInk)
            } else {
                ForEach(Array(audits.enumerated()), id: \.element.id) { index, audit in
                    if index > 0 { Divider() }
                    if let url = audit.url {
                        Link(destination: url) {
                            auditRow(audit, hasLink: true)
                        }
                    } else {
                        auditRow(audit, hasLink: false)
                    }
                }
            }
        }
    }

    private func auditRow(_ audit: CatalogSkillAudit, hasLink: Bool) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack(alignment: .firstTextBaseline, spacing: 8) {
                Text(audit.provider)
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(.primary)
                    .frame(maxWidth: .infinity, alignment: .leading)
                auditStatus(audit.status)
                    .font(.subheadline)
                if hasLink {
                    Image(systemName: "arrow.up.right")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(AIStudioPalette.accentInk)
                        .accessibilityHidden(true)
                }
            }
            if let summary = audit.summary {
                Text(summary)
                    .font(.footnote)
                    .foregroundStyle(AIStudioPalette.secondaryInk)
            }
        }
        .frame(minHeight: hasLink ? 44 : nil, alignment: .leading)
        .frame(maxWidth: .infinity, alignment: .leading)
        .contentShape(Rectangle())
    }

    private func auditStatus(_ status: String) -> some View {
        let label: Text
        let symbol: String
        let color: Color
        switch status.lowercased() {
        case "pass":
            label = Text("Pass")
            symbol = "checkmark.circle.fill"
            color = .green
        case "warn", "warning":
            label = Text("Warn")
            symbol = "exclamationmark.triangle.fill"
            color = .orange
        case "fail":
            label = Text("Fail")
            symbol = "xmark.circle.fill"
            color = .red
        default:
            label = Text(status)
            symbol = "info.circle"
            color = AIStudioPalette.secondaryInk
        }
        return Label {
            label.foregroundStyle(.primary)
        } icon: {
            Image(systemName: symbol).foregroundStyle(color)
        }
    }

    private func section<Content: View>(
        _ title: LocalizedStringKey,
        @ViewBuilder content: () -> Content
    ) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(title)
                .font(.headline)
                .accessibilityAddTraits(.isHeader)
            content()
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .promptRowSurface()
    }

    private func load() async {
        guard detail == nil else { return }
        do {
            let response = try await SkillsCatalogClient.shared.detail(for: skill, reload: loadAttempt > 0)
            try Task.checkCancellation()
            detail = response
        } catch {
            if !Task.isCancelled {
                loadFailed = true
            }
        }
    }
}
