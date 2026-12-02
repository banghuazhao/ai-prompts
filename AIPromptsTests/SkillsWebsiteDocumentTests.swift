import Foundation
import Testing
@testable import AIPrompts

struct SkillsWebsiteDocumentTests {
    @Test func leaderboardUsesExactCountsFromSplitPayload() throws {
        let payload = #"""
        42:["$", "$L18", null, {"initialSkills":[{"source":"demo/skills","skillId":"sample","name":"A \"quoted\" {skill}","installs":21040,"weeklyInstalls":[7,4,12],"isOfficial":true},{"source":"demo.example","skillId":"sample","name":"Domain skill","installs":22}],"view":"all-time"}]
        """#
        let middle = payload.index(payload.startIndex, offsetBy: 100)
        let parts = [String(payload[..<middle]), String(payload[middle...])]
        let html = try parts.map { part -> String in
            let push = try JSONSerialization.data(withJSONObject: [1, part])
            return "<script>self.__next_f.push(\(String(decoding: push, as: UTF8.self)))</script>"
        }.joined()

        let skills = try #require(SkillsWebsiteDocument.leaderboardRows(in: html, range: .allTime)).compactMap(\.catalogSkill)
        #expect(skills.map(\.id) == ["demo/skills/sample", "demo.example/sample"])
        #expect(skills.first?.name == "A \"quoted\" {skill}")
        #expect(skills.first?.installs == 21_040)
        #expect(skills.first?.activity == [7, 4, 12])
        #expect(skills.first?.isOfficial == true)
        #expect(skills.last?.websiteURL?.path == "/site/demo.example/sample")
        #expect(SkillsWebsiteDocument.leaderboardRows(in: html, range: .hot) == nil)
    }

    @Test func detailUsesStructuredInstallsAndProviderStatuses() throws {
        let html = """
        <script type="application/ld+json">{"@type":"SoftwareApplication","description":"Published description","interactionStatistic":{"userInteractionCount":41058}}</script>
        <div><span>Installation</span></div>
        <div>Summary</div><div><p>Works with HTML &amp; Markdown.</p><ul><li>Builds <code>docs</code> &#39;quickly&#39;.</li></ul></div>
        <div><span>SKILL.md</span></div>
        <div><span>Installs</span></div><div>41.1K</div>
        <svg aria-label="Weekly installs: 900, 1,175, 1,250"></svg>
        <div><span>GitHub Stars</span></div><div><svg><g></g></svg>2.3K</div>
        <div><span>First Seen</span></div><div>Feb 9, 2026</div>
        <a href="/demo/skills/sample/security/provider"><span>Audit Provider</span><span>Warn</span></a>
        """
        let url = try #require(URL(string: "https://www.skills.sh/demo/skills/sample"))
        let detail = try #require(SkillsWebsiteDocument.detail(in: html, at: url))

        #expect(detail.installs == 41_058)
        #expect(detail.installsDisplay == "41.1K")
        #expect(detail.description == "Published description")
        #expect(detail.summary == "Works with HTML & Markdown.")
        #expect(detail.summaryHighlights == ["Builds docs 'quickly'."])
        #expect(detail.activity == [900, 1_175, 1_250])
        #expect(detail.starsDisplay == "2.3K")
        #expect(detail.firstSeen == "Feb 9, 2026")
        #expect(detail.audits.first?.provider == "Audit Provider")
        #expect(detail.audits.first?.status == "warn")
    }

    @Test func installCommandAcceptsValidatedIdentifiersOnly() {
        let git = CatalogSkill(id: "over/view/sample", name: "Sample", source: "over/view", slug: "sample")
        let publisher = CatalogSkill(id: "domain.dev/sample", name: "Sample", source: "domain.dev", slug: "sample")
        let injected = CatalogSkill(id: "over/view/sample", name: "Sample", source: "over/view", slug: "sample\n")
        let traversal = CatalogSkill(id: "bad", name: "Sample", source: "over/..", slug: "sample")

        #expect(git.installationCommand == "npx skills add https://github.com/over/view --skill sample")
        #expect(publisher.installationCommand == "npx skills add https://domain.dev --skill sample")
        #expect(injected.installationCommand == nil)
        #expect(traversal.websiteURL == nil)
    }

    @Test func hostedInstallationPreservesThePublisherPath() throws {
        let html = """
        <div><span>Installation</span></div>
        <code><span>$</span> <!-- -->npx skills add https://www.domain.dev/docs</code>
        """
        let url = try #require(URL(string: "https://www.skills.sh/site/domain.dev/sample"))
        let detail = try #require(SkillsWebsiteDocument.detail(in: html, at: url))

        #expect(detail.hostedInstallation?.command == "npx skills add https://www.domain.dev/docs")
        #expect(detail.hostedInstallation?.sourceURL.absoluteString == "https://www.domain.dev/docs")

        for untrustedSource in ["https://domain.dev/docs;danger", "https://another.dev/docs", "https://domain.dev/docs --skill another"] {
            let modified = html.replacingOccurrences(of: "https://www.domain.dev/docs", with: untrustedSource)
            let detail = try #require(SkillsWebsiteDocument.detail(in: modified, at: url))
            #expect(detail.hostedInstallation == nil)
        }
    }

    @Test func hostedDetailDownloadsTheManifestMarkdownAndKeepsPageAudits() async throws {
        let configuration = URLSessionConfiguration.ephemeral
        configuration.protocolClasses = [SkillsCatalogURLProtocol.self]
        let session = URLSession(configuration: configuration)
        defer { session.invalidateAndCancel() }
        let client = SkillsCatalogClient(session: session)
        let skill = CatalogSkill(id: "domain.dev/sample", name: "Sample", source: "domain.dev", slug: "sample")

        let detail = try await client.detail(for: skill)

        #expect(detail.installationCommand == "npx skills add https://www.domain.dev/docs")
        #expect(detail.repositoryURL?.absoluteString == "https://www.domain.dev/docs")
        #expect(detail.markdown?.contains("Hosted skill body") == true)
        #expect(detail.summary == "Hosted skill description")
        #expect(detail.audits.map(\.provider) == ["Audit Provider"])
    }

    @Test func searchEncodesLiteralPlusSigns() async throws {
        let configuration = URLSessionConfiguration.ephemeral
        configuration.protocolClasses = [SkillsCatalogURLProtocol.self]
        let session = URLSession(configuration: configuration)
        defer { session.invalidateAndCancel() }
        let client = SkillsCatalogClient(session: session)

        let skills = try await client.search("C++")

        #expect(skills.map(\.id) == ["demo/skills/cpp"])
    }
}

private final class SkillsCatalogURLProtocol: URLProtocol, @unchecked Sendable {
    override class func canInit(with request: URLRequest) -> Bool { true }
    override class func canonicalRequest(for request: URLRequest) -> URLRequest { request }

    override func startLoading() {
        guard let url = request.url else { return }
        let body = switch (url.host, url.path) {
        case ("www.skills.sh", "/site/domain.dev/sample"):
            """
            <div><span>Installation</span></div>
            <code><span>$</span> <!-- -->npx skills add https://www.domain.dev/docs</code>
            <a href="/site/domain.dev/sample/security/provider"><span>Audit Provider</span><span>Pass</span></a>
            """
        case ("www.skills.sh", "/api/v1/skills/audit/domain.dev/sample"):
            #"{"audits":[]}"#
        case ("www.skills.sh", "/api/search") where URLComponents(url: url, resolvingAgainstBaseURL: false)?.percentEncodedQuery == "q=C%2B%2B&limit=50":
            #"{"skills":[{"source":"demo/skills","skillId":"cpp","name":"C++"}]}"#
        case ("www.domain.dev", "/docs/.well-known/agent-skills/index.json"):
            #"{"skills":[{"name":"legacy"},{"name":"sample","url":"/docs/download/skill.md"}]}"#
        case ("www.domain.dev", "/docs/download/skill.md"):
            """
            ---
            name: sample
            description: Hosted skill description
            ---
            # Hosted skill body
            """
        default: ""
        }
        guard let response = HTTPURLResponse(url: url, statusCode: body.isEmpty ? 404 : 200, httpVersion: nil, headerFields: nil) else { return }
        client?.urlProtocol(self, didReceive: response, cacheStoragePolicy: .notAllowed)
        client?.urlProtocol(self, didLoad: Data(body.utf8))
        client?.urlProtocolDidFinishLoading(self)
    }

    override func stopLoading() {}
}
