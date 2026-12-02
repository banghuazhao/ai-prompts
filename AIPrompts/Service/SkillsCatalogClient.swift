import Foundation

/// The public Skills.sh catalog, with one bounded website read per leaderboard selection.
actor SkillsCatalogClient {
    static let shared = SkillsCatalogClient()

    private let session: URLSession
    private var leaderboards = Cache<SkillsLeaderboardRange, [CatalogSkill]>(lifetime: 120, capacity: 3)
    private var searches = Cache<String, [CatalogSkill]>(lifetime: 60, capacity: 24)
    private var details = Cache<String, CatalogSkillDetail>(lifetime: 300, capacity: 24)
    private var retryAfter: Date?

    init(session: URLSession = .shared) {
        self.session = session
    }

    func leaderboard(_ range: SkillsLeaderboardRange, reload: Bool = false) async throws -> [CatalogSkill] {
        try Task.checkCancellation()
        if !reload, let cached = leaderboards.value(for: range) { return cached }

        let data = try await get(range.websiteURL, accept: "text/html", reload: reload)
        guard let html = String(data: data, encoding: .utf8),
              let rows = SkillsWebsiteDocument.leaderboardRows(in: html, range: range)
        else { throw CatalogError.unreadable }

        let skills = Self.uniqueSkills(rows)
        guard !skills.isEmpty || rows.isEmpty else { throw CatalogError.unreadable }
        leaderboards.set(skills, for: range)
        return skills
    }

    func search(_ query: String, reload: Bool = false) async throws -> [CatalogSkill] {
        try Task.checkCancellation()
        let term = query.trimmingCharacters(in: .whitespacesAndNewlines)
        guard term.count >= 2 else { return [] }

        let key = term.lowercased()
        if !reload, let cached = searches.value(for: key) { return cached }

        guard var url = URLComponents(url: endpoint(["api", "search"]), resolvingAgainstBaseURL: false) else {
            throw CatalogError.unreadable
        }
        url.queryItems = [
            URLQueryItem(name: "q", value: term),
            URLQueryItem(name: "limit", value: "50")
        ]
        // The server interprets a literal plus sign in the query as a space.
        url.percentEncodedQuery = url.percentEncodedQuery?.replacingOccurrences(of: "+", with: "%2B")
        guard let searchURL = url.url else { throw CatalogError.unreadable }

        let data = try await get(searchURL, reload: reload)
        let search = try JSONDecoder().decode(SearchResponse.self, from: data)
        let skills = Self.uniqueSkills(search.skills)
        searches.set(skills, for: key)
        return skills
    }

    func detail(for skill: CatalogSkill, reload: Bool = false) async throws -> CatalogSkillDetail {
        try Task.checkCancellation()
        if !reload, let cached = details.value(for: skill.id) { return cached }
        guard let pageURL = skill.websiteURL, let pagePath = skill.websitePath else {
            throw CatalogError.unreadable
        }

        async let pageResult = detailPage(at: pageURL, reload: reload)
        async let repositoryMarkdown = try? fetchRepositoryMarkdown(skill, reload: reload)
        let auditPath = skill.githubRepository == nil ? Array(pagePath.dropFirst()) : pagePath
        async let auditsResult = try? fetchAudits(skill, path: auditPath, reload: reload)

        let pageResponse = await pageResult
        try Task.checkCancellation()
        if case .failure(CatalogError.status(404)) = pageResponse { throw CatalogError.status(404) }
        let page = try? pageResponse.get()
        let sourceURL = page?.hostedInstallation?.sourceURL ?? skill.sourceURL
        let markdown: String?
        if skill.githubRepository == nil, let sourceURL {
            markdown = await fetchHostedMarkdown(skill, from: sourceURL, reload: reload)
        } else {
            markdown = await repositoryMarkdown
        }
        let audits = await auditsResult
        try Task.checkCancellation()
        if case .failure(let error) = pageResponse, markdown == nil { throw error }

        // Trending and Hot counts are period-specific. List activity confirms an All Time row.
        let allTimeRow = leaderboards.value(for: .allTime)?.first { $0.id == skill.id }
        let totalInstalls = page?.installs ?? allTimeRow?.installs
        let refinedSkill = CatalogSkill(
            id: skill.id,
            name: skill.name,
            source: skill.source,
            slug: skill.slug,
            installs: totalInstalls,
            description: page?.description ?? skill.description,
            activity: page?.activity ?? allTimeRow?.activity ?? skill.activity,
            isOfficial: skill.isOfficial
        )
        let detail = CatalogSkillDetail(
            skill: refinedSkill,
            summary: page?.summary ?? markdown.flatMap(SkillsWebsiteDocument.markdownDescription) ?? page?.description ?? skill.description,
            summaryHighlights: page?.summaryHighlights ?? [],
            markdown: markdown,
            repositoryURL: sourceURL,
            installsDisplay: totalInstalls == nil ? page?.installsDisplay : nil,
            githubStars: page?.starsDisplay.flatMap(SkillsWebsiteDocument.compactCount),
            githubStarsDisplay: page?.starsDisplay,
            firstSeen: page?.firstSeen,
            audits: audits.flatMap { $0.isEmpty ? nil : $0 } ?? page?.audits ?? [],
            installationCommand: page?.hostedInstallation?.command ?? skill.installationCommand
        )
        if page != nil, markdown != nil {
            details.set(detail, for: skill.id)
        }
        return detail
    }

    private func detailPage(at url: URL, reload: Bool) async -> Result<SkillsWebsiteDocument.Detail, Error> {
        do {
            let data = try await get(url, accept: "text/html", reload: reload)
            guard let html = String(data: data, encoding: .utf8),
                  let document = SkillsWebsiteDocument.detail(in: html, at: url)
            else { throw CatalogError.unreadable }
            return .success(document)
        } catch {
            return .failure(error)
        }
    }

    private func fetchRepositoryMarkdown(_ skill: CatalogSkill, reload: Bool) async throws -> String? {
        guard let repo = skill.githubRepository else { return nil }
        let url = endpoint(["api", "download", repo.owner, repo.name, skill.slug])
        let data = try await get(url, reload: reload)
        let snapshot = try JSONDecoder().decode(Snapshot.self, from: data)
        return snapshot.files.first { $0.path.caseInsensitiveCompare("SKILL.md") == .orderedSame }?.contents
    }

    private func fetchHostedMarkdown(_ skill: CatalogSkill, from publisher: URL, reload: Bool) async -> String? {
        var candidates: [URL] = []
        for namespace in ["agent-skills", "skills"] {
            let manifest = endpoint([".well-known", namespace, "index.json"], base: publisher)
            guard let data = try? await get(manifest, reload: reload, publisher: publisher),
                  let metadata = try? JSONDecoder().decode(HostedManifest.self, from: data),
                  let entry = metadata.skills.first(where: { $0.name.caseInsensitiveCompare(skill.slug) == .orderedSame })
            else { continue }
            if let location = entry.url, let url = URL(string: location, relativeTo: manifest)?.absoluteURL,
               PublisherRedirects.isSameOrigin(url, as: publisher) {
                candidates.append(url)
            }
            break
        }

        candidates += ["agent-skills", "skills"].map { endpoint([".well-known", $0, skill.slug, "SKILL.md"], base: publisher) }
        for url in candidates {
            guard let data = try? await get(url, accept: "text/markdown, text/plain", reload: reload, publisher: publisher),
                  let markdown = String(data: data, encoding: .utf8),
                  markdown.trimmingCharacters(in: .whitespacesAndNewlines).hasPrefix("---")
            else { continue }
            return markdown
        }
        return nil
    }

    private func fetchAudits(_ skill: CatalogSkill, path: [String], reload: Bool) async throws -> [CatalogSkillAudit] {
        let data = try await get(endpoint(["api", "v1", "skills", "audit"] + path), reload: reload)
        let audits = try JSONDecoder().decode(AuditsResponse.self, from: data)
        return audits.audits.map { audit in
            let link = CatalogSkill.isSafeComponent(audit.slug)
                ? skill.websiteURL?.appendingPathComponent("security").appendingPathComponent(audit.slug)
                : nil
            return CatalogSkillAudit(id: audit.slug, provider: audit.provider, status: audit.status, summary: audit.summary, url: link)
        }
    }

    private func endpoint(_ parts: [String], base: URL = CatalogSkill.directoryURL) -> URL {
        parts.reduce(base) { $0.appendingPathComponent($1) }
    }

    private func get(_ url: URL, accept: String = "application/json", reload: Bool, publisher: URL? = nil) async throws -> Data {
        try Task.checkCancellation()
        let isSkillsHost = url.host == CatalogSkill.directoryURL.host
        if isSkillsHost, let retryAfter, retryAfter > Date() { throw CatalogError.status(429) }

        var request = URLRequest(url: url, timeoutInterval: 15)
        request.setValue(accept, forHTTPHeaderField: "Accept")
        if reload { request.cachePolicy = .reloadIgnoringLocalCacheData }

        let (data, response) = try await session.data(for: request, delegate: publisher.map(PublisherRedirects.init))
        try Task.checkCancellation()
        guard let http = response as? HTTPURLResponse else { throw CatalogError.unreadable }

        if http.statusCode == 429, isSkillsHost {
            let cooldown = Self.retryDate(from: http.value(forHTTPHeaderField: "Retry-After"))
            retryAfter = max(retryAfter ?? .distantPast, cooldown)
        }
        guard (200 ..< 300).contains(http.statusCode) else { throw CatalogError.status(http.statusCode) }
        guard data.count <= 4_000_000 else { throw CatalogError.unreadable }
        return data
    }

    private static func retryDate(from header: String?) -> Date {
        if let header {
            if let seconds = TimeInterval(header), seconds.isFinite, seconds >= 0 {
                return Date().addingTimeInterval(seconds)
            }
            let formatter = DateFormatter()
            formatter.locale = Locale(identifier: "en_US_POSIX")
            formatter.timeZone = TimeZone(secondsFromGMT: 0)
            formatter.dateFormat = "EEE, dd MMM yyyy HH:mm:ss zzz"
            if let date = formatter.date(from: header) { return date }
        }
        return Date().addingTimeInterval(60)
    }

    private static func uniqueSkills(_ rows: [SkillRow]) -> [CatalogSkill] {
        var seen: Set<String> = []
        return rows.compactMap { row in
            guard let skill = row.catalogSkill, seen.insert(skill.id).inserted else { return nil }
            return skill
        }
    }
}

extension SkillsCatalogClient {
    enum CatalogError: LocalizedError {
        case unreadable
        case status(Int)

        var errorDescription: String? {
            switch self {
            case .status(429): String(localized: "Skills.sh is receiving too many requests. Try again in a moment.")
            case .status(404): String(localized: "This skill is unavailable on Skills.sh.")
            default: String(localized: "Skills.sh couldn’t be loaded. Try again.")
            }
        }
    }

    struct SkillRow: Decodable {
        let source: String
        let skillId: String?
        let slug: String?
        let name: String
        let installs: Int?
        let description: String?
        let weeklyInstalls: [Int]?
        let installsYesterday: Int?
        let change: Int?
        let isOfficial: Bool?

        var catalogSkill: CatalogSkill? {
            guard let slug = slug ?? skillId else { return nil }
            let sourceID = source.lowercased().hasPrefix("https://") ? String(source.dropFirst(8)) : source
            let skill = CatalogSkill(
                id: "\(sourceID)/\(slug)".lowercased(),
                name: name,
                source: source,
                slug: slug,
                installs: installs,
                description: description,
                activity: weeklyInstalls ?? [],
                previousInstalls: installsYesterday,
                installChange: change,
                isOfficial: isOfficial ?? false
            )
            return skill.websiteURL == nil ? nil : skill
        }
    }

    private struct SearchResponse: Decodable {
        let skills: [SkillRow]
    }

    private struct Snapshot: Decodable {
        struct File: Decodable {
            let path: String
            let contents: String?
        }

        let files: [File]
    }

    private struct HostedManifest: Decodable {
        struct Skill: Decodable {
            let name: String
            let url: String?
        }

        let skills: [Skill]
    }

    private final class PublisherRedirects: NSObject, URLSessionTaskDelegate {
        let publisher: URL

        init(publisher: URL) {
            self.publisher = publisher
        }

        func urlSession(
            _ session: URLSession,
            task: URLSessionTask,
            willPerformHTTPRedirection response: HTTPURLResponse,
            newRequest request: URLRequest,
            completionHandler: @escaping @Sendable (URLRequest?) -> Void
        ) {
            let allowed = request.url.map { Self.isSameOrigin($0, as: publisher) } ?? false
            completionHandler(allowed ? request : nil)
        }

        static func isSameOrigin(_ url: URL, as publisher: URL) -> Bool {
            url.scheme == "https" && url.host?.lowercased() == publisher.host?.lowercased() && url.port == publisher.port
                && url.user == nil && url.password == nil && url.fragment == nil
        }
    }

    private struct AuditsResponse: Decodable {
        struct Audit: Decodable {
            let slug: String
            let provider: String
            let status: String
            let summary: String?
        }

        let audits: [Audit]
    }

    private struct Cache<Key: Hashable, Value> {
        let lifetime: TimeInterval
        let capacity: Int
        private var entries: [Key: (value: Value, date: Date)] = [:]

        init(lifetime: TimeInterval, capacity: Int) {
            self.lifetime = lifetime
            self.capacity = capacity
        }

        func value(for key: Key) -> Value? {
            guard let entry = entries[key], Date().timeIntervalSince(entry.date) < lifetime else { return nil }
            return entry.value
        }

        mutating func set(_ value: Value, for key: Key) {
            if entries[key] == nil, entries.count == capacity,
               let oldest = entries.min(by: { $0.value.date < $1.value.date })?.key {
                entries.removeValue(forKey: oldest)
            }
            entries[key] = (value, Date())
        }
    }
}
