import Foundation

enum SkillsLeaderboardRange: String, CaseIterable, Identifiable, Decodable, Sendable {
    case allTime = "all-time"
    case trending
    case hot

    var id: String { rawValue }

    var label: String {
        switch self {
        case .allTime: String(localized: "All Time")
        case .trending: String(localized: "Trending")
        case .hot: String(localized: "Hot")
        }
    }

    var websiteURL: URL {
        if self == .allTime { return CatalogSkill.directoryURL }
        return CatalogSkill.directoryURL.appendingPathComponent(rawValue)
    }
}

struct CatalogSkill: Identifiable, Hashable, Sendable {
    static let directoryURL = URL(string: "https://www.skills.sh")!

    let id: String
    let name: String
    let source: String
    let slug: String
    let installs: Int?
    let description: String?
    let activity: [Int]
    let previousInstalls: Int?
    let installChange: Int?
    let isOfficial: Bool

    init(
        id: String,
        name: String,
        source: String,
        slug: String,
        installs: Int? = nil,
        description: String? = nil,
        activity: [Int] = [],
        previousInstalls: Int? = nil,
        installChange: Int? = nil,
        isOfficial: Bool = false
    ) {
        self.id = id
        self.name = name
        self.source = source
        self.slug = slug
        self.installs = installs
        self.description = description
        self.activity = activity
        self.previousInstalls = previousInstalls
        self.installChange = installChange
        self.isOfficial = isOfficial
    }

    var websiteURL: URL? {
        websitePath?.reduce(Self.directoryURL) { $0.appendingPathComponent($1) }
    }

    var installationCommand: String? {
        guard let sourceURL else { return nil }
        return "npx skills add \(sourceURL.absoluteString) --skill \(slug)"
    }

    /// Relative components for the Skills.sh public listing and audit links.
    var websitePath: [String]? {
        guard Self.isSafeComponent(slug) else { return nil }
        if let repo = githubRepository {
            return [repo.owner, repo.name, slug]
        }
        if let host = sourceHost {
            return ["site", host, slug]
        }
        return nil
    }

    var githubRepository: (owner: String, name: String)? {
        let parts = source.split(separator: "/", omittingEmptySubsequences: false).map(String.init)
        guard parts.count == 2, parts.allSatisfy(Self.isSafeComponent) else { return nil }
        return (parts[0], parts[1])
    }

    var sourceURL: URL? {
        guard Self.isSafeComponent(slug) else { return nil }
        if let repo = githubRepository {
            return URL(string: "https://github.com/\(repo.owner)/\(repo.name)")
        }
        if let host = sourceHost {
            return URL(string: "https://\(host)")
        }
        return nil
    }

    var sourceHost: String? {
        // The directory also indexes publisher domains via the well-known Agent Skills standard.
        let normalized = source.lowercased().hasPrefix("https://") ? String(source.dropFirst(8)) : source
        let labels = normalized.split(separator: ".", omittingEmptySubsequences: false)
        guard labels.count > 1,
              normalized.utf8.count <= 253,
              labels.allSatisfy({ $0.range(of: #"^[a-zA-Z0-9](?:[a-zA-Z0-9-]{0,61}[a-zA-Z0-9])?\z"#, options: .regularExpression) != nil }),
              labels.last?.range(of: #"[a-zA-Z]"#, options: .regularExpression) != nil
        else { return nil }
        return normalized.lowercased()
    }

    static func isSafeComponent(_ value: String) -> Bool {
        value.range(of: #"^[a-zA-Z0-9][a-zA-Z0-9._-]{0,127}\z"#, options: .regularExpression) != nil
            && !value.contains("..")
    }
}

struct CatalogSkillDetail: Sendable {
    let skill: CatalogSkill
    let summary: String?
    let summaryHighlights: [String]
    let markdown: String?
    let repositoryURL: URL?
    let installsDisplay: String?
    let githubStars: Int?
    let githubStarsDisplay: String?
    let firstSeen: String?
    let audits: [CatalogSkillAudit]
    let installationCommand: String?
}

struct CatalogSkillAudit: Identifiable, Hashable, Sendable {
    let id: String
    let provider: String
    let status: String
    let summary: String?
    let url: URL?
}
