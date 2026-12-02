import Foundation

/// Reads leaderboard data and metadata that Skills.sh renders on its public pages.
enum SkillsWebsiteDocument {
    struct Detail: Sendable {
        let description: String?
        let summary: String?
        let summaryHighlights: [String]
        let installs: Int?
        let installsDisplay: String?
        let starsDisplay: String?
        let firstSeen: String?
        let activity: [Int]?
        let audits: [CatalogSkillAudit]
        let hostedInstallation: HostedInstallation?
    }

    struct HostedInstallation: Sendable {
        let sourceURL: URL
        let command: String
    }

    private struct Leaderboard: Decodable {
        let initialSkills: [SkillsCatalogClient.SkillRow]
        let view: SkillsLeaderboardRange
    }

    static func leaderboardRows(
        in html: String,
        range: SkillsLeaderboardRange
    ) -> [SkillsCatalogClient.SkillRow]? {
        // The server's Bootstrap payload carries exact metrics, including weekly activity.
        // Read its JSON string chunks as data. No page scripts are evaluated.
        var flight = ""
        for push in matches(#"self\.__next_f\.push\((\[.*?\])\)</script>"#, in: html) {
            guard let tuple = try? JSONSerialization.jsonObject(with: Data(push[1].utf8)) as? [Any],
                  tuple.count == 2, tuple[0] as? Int == 1,
                  let chunk = tuple[1] as? String
            else { continue }
            flight += chunk
        }
        guard let start = flight.range(of: #"{"initialSkills":"#)?.lowerBound,
              let json = firstJSONObject(in: flight[start...]),
              let leaderboard = try? JSONDecoder().decode(Leaderboard.self, from: Data(json.utf8)),
              leaderboard.view == range
        else { return nil }
        return Array(leaderboard.initialSkills.prefix(600))
    }

    static func detail(in html: String, at url: URL) -> Detail? {
        let installationHeading = html.contains(">Installation</span>") || html.contains(">Installation</div>")
        guard installationHeading else { return nil }

        let structured = matches(#"<script\b[^>]*\btype="application/ld\+json"[^>]*>(.*?)</script>"#, in: html)
            .compactMap { try? JSONSerialization.jsonObject(with: Data($0[1].utf8)) as? [String: Any] }
            .first { $0["@type"] as? String == "SoftwareApplication" }
        let statistics = structured?["interactionStatistic"] as? [String: Any]
        let description = structured?["description"] as? String
            ?? capture(#"<meta\s+name="description"\s+content="([^"]+)""#, in: html).map(decodeEntities)
        let summary = summarySection(in: html)
        let activity = capture(#"aria-label="Weekly installs:\s*([^"]+)""#, in: html)
            .map { $0.components(separatedBy: ", ").compactMap { Int($0.replacingOccurrences(of: ",", with: "")) } }
            .flatMap { $0.isEmpty ? nil : $0 }

        return Detail(
            description: description,
            summary: summary?.lead,
            summaryHighlights: summary?.highlights ?? [],
            installs: statistics?["userInteractionCount"] as? Int,
            installsDisplay: value(after: "Installs", in: html),
            starsDisplay: value(after: "GitHub Stars", in: html),
            firstSeen: value(after: "First Seen", in: html),
            activity: activity,
            audits: auditRows(in: html, skillURL: url),
            hostedInstallation: hostedInstallation(in: html, skillURL: url)
        )
    }

    private static func hostedInstallation(in html: String, skillURL: URL) -> HostedInstallation? {
        let path = skillURL.pathComponents
        guard path.count == 4, path[1] == "site",
              let code = capture(#">Installation</(?:span|div)>.*?<code\b[^>]*>(.*?)</code>"#, in: html),
              let command = plainText(code), command.hasPrefix("$ npx skills add ")
        else { return nil }

        // Copy only the supported CLI form and a shell-safe HTTPS URL for this publisher.
        let arguments = command.dropFirst("$ npx skills add ".count).split(separator: " ")
        guard arguments.count == 1 || (arguments.count == 3 && arguments[1] == "--skill" && arguments[2] == path[3]),
              let source = arguments.first,
              source.range(of: #"^https://[a-zA-Z0-9._~:/%+-]+\z"#, options: .regularExpression) != nil,
              let url = URL(string: String(source)),
              let host = url.host?.lowercased(), url.port == nil,
              host.removingWWWPrefix == path[2].lowercased().removingWWWPrefix
        else { return nil }

        return HostedInstallation(sourceURL: url, command: String(command.dropFirst(2)))
    }

    static func compactCount(_ count: String) -> Int? {
        let compact = count.trimmingCharacters(in: .whitespacesAndNewlines).replacingOccurrences(of: ",", with: "")
        let suffix = compact.last?.uppercased()
        let multiplier: Double
        switch suffix {
        case "K": multiplier = 1_000
        case "M": multiplier = 1_000_000
        case "B": multiplier = 1_000_000_000
        default: return Int(compact)
        }
        guard let value = Double(compact.dropLast()), value >= 0 else { return nil }
        return Int(exactly: (value * multiplier).rounded())
    }

    static func markdownDescription(_ markdown: String) -> String? {
        let lines = markdown.split(omittingEmptySubsequences: false, whereSeparator: \.isNewline)
        guard lines.first?.trimmingCharacters(in: .whitespaces) == "---" else { return nil }
        let frontMatter = lines.dropFirst().prefix { $0.trimmingCharacters(in: .whitespaces) != "---" }
        guard let key = frontMatter.firstIndex(where: { $0.hasPrefix("description:") }) else { return nil }
        let value = frontMatter[key].dropFirst("description:".count).trimmingCharacters(in: .whitespaces)
        if value.isEmpty || value.hasPrefix(">") || value.hasPrefix("|") {
            let continuation = frontMatter[frontMatter.index(after: key)...].prefix { $0.first?.isWhitespace == true }
            let folded = continuation.map { $0.trimmingCharacters(in: .whitespaces) }.joined(separator: " ")
            return folded.isEmpty ? nil : folded
        }
        guard value.count > 1, ["\"", "'"].contains(value.first), value.first == value.last else { return value }
        return String(value.dropFirst().dropLast())
    }

    private static func firstJSONObject(in source: Substring) -> Substring? {
        var depth = 0
        var isQuoted = false
        var isEscaped = false

        for index in source.indices {
            let character = source[index]
            if isQuoted {
                if isEscaped {
                    isEscaped = false
                } else if character == "\\" {
                    isEscaped = true
                } else if character == "\"" {
                    isQuoted = false
                }
                continue
            }
            switch character {
            case "\"": isQuoted = true
            case "{": depth += 1
            case "}":
                depth -= 1
                if depth == 0 { return source[...index] }
            default: break
            }
        }
        return nil
    }

    private static func summarySection(in html: String) -> (lead: String?, highlights: [String])? {
        guard let heading = html.range(of: #">Summary</(?:div|h[2-6])>"#, options: .regularExpression),
              let document = html.range(of: ">SKILL.md</span>", range: heading.upperBound..<html.endIndex)
        else { return nil }
        let section = String(html[heading.upperBound..<document.lowerBound])
        let lead = capture(#"<p\b[^>]*>(.*?)</p>"#, in: section).flatMap(plainText)
        let highlights = matches(#"<li\b[^>]*>(.*?)</li>"#, in: section).compactMap { plainText($0[1]) }
        return (lead, highlights)
    }

    private static func value(after label: String, in html: String) -> String? {
        let escaped = NSRegularExpression.escapedPattern(for: label)
        return capture(">\(escaped)</(?:span|div)>(?:</div>)?\\s*<div\\b[^>]*>(.*?)</div>", in: html)
            .flatMap(plainText)
    }

    private static func auditRows(in html: String, skillURL: URL) -> [CatalogSkillAudit] {
        let path = NSRegularExpression.escapedPattern(for: skillURL.path)
        let pattern = "<a\\b[^>]*\\bhref=\"\(path)/security/([^\"]+)\"[^>]*>(.*?)</a>"
        return matches(pattern, in: html).compactMap { link in
            let providerID = link[1]
            let labels = matches(#"<span\b[^>]*>(.*?)</span>"#, in: link[2]).compactMap { plainText($0[1]) }
            guard CatalogSkill.isSafeComponent(providerID), labels.count >= 2 else { return nil }
            return CatalogSkillAudit(
                id: providerID,
                provider: labels[0],
                status: labels[1].lowercased(),
                summary: nil,
                url: skillURL.appendingPathComponent("security").appendingPathComponent(providerID)
            )
        }
    }

    private static func plainText(_ html: String) -> String? {
        let stripped = html
            .replacingOccurrences(of: #"(?is)<!--.*?-->|<svg\b[^>]*>.*?</svg>|<[^>]*>"#, with: "", options: .regularExpression)
        let text = decodeEntities(stripped)
            .replacingOccurrences(of: #"\s+"#, with: " ", options: .regularExpression)
            .trimmingCharacters(in: .whitespacesAndNewlines)
        return text.isEmpty ? nil : text
    }

    private static func decodeEntities(_ value: String) -> String {
        let named = [
            "&amp;": "&", "&lt;": "<", "&gt;": ">", "&quot;": "\"", "&apos;": "'", "&nbsp;": " ",
            "&ndash;": "–", "&mdash;": "—", "&hellip;": "…", "&rsquo;": "’", "&lsquo;": "‘",
            "&ldquo;": "“", "&rdquo;": "”"
        ]
        let pattern = #"&(?:#[xX][0-9A-Fa-f]{1,8}|#[0-9]{1,8}|[A-Za-z]{2,12});"#
        guard let regex = try? NSRegularExpression(pattern: pattern) else { return value }
        var text = value
        let substitutions = regex.matches(in: value, range: NSRange(value.startIndex..., in: value))
        for match in substitutions.reversed() {
            guard let range = Range(match.range, in: text) else { continue }
            let entity = String(text[range])
            if let character = named[entity] {
                text.replaceSubrange(range, with: character)
            } else if entity.hasPrefix("&#") {
                let raw = entity.dropFirst(2).dropLast()
                let hex = raw.first == "x" || raw.first == "X"
                if let number = UInt32(hex ? raw.dropFirst() : raw, radix: hex ? 16 : 10),
                   let scalar = UnicodeScalar(number) {
                    text.replaceSubrange(range, with: String(scalar))
                }
            }
        }
        return text
    }

    private static func capture(_ pattern: String, in text: String) -> String? {
        matches(pattern, in: text).first?[1]
    }

    private static func matches(_ pattern: String, in text: String) -> [[String]] {
        guard let regex = try? NSRegularExpression(pattern: pattern, options: .dotMatchesLineSeparators) else { return [] }
        return regex.matches(in: text, range: NSRange(text.startIndex..., in: text)).map { result in
            (0..<result.numberOfRanges).map { index in
                Range(result.range(at: index), in: text).map { String(text[$0]) } ?? ""
            }
        }
    }
}

private extension String {
    var removingWWWPrefix: String {
        hasPrefix("www.") ? String(dropFirst(4)) : self
    }
}
