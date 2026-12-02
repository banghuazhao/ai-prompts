import Foundation
import Testing
@testable import AIPrompts

struct SavedCatalogSkillTests {
    @Test func roundTripPreservesInstallSources() throws {
        let gitSkill = CatalogSkill(
            id: "example/skills/sample",
            name: "GitHub Skill",
            source: "example/skills",
            slug: "sample",
            installs: 100,
            activity: [5, 12],
            previousInstalls: 10,
            installChange: 4
        )
        let domainSkill = CatalogSkill(
            id: "example.dev/sample",
            name: "Publisher Skill",
            source: "https://example.dev",
            slug: "sample"
        )
        let saved = [gitSkill, domainSkill].map(SavedCatalogSkill.init)
        let data = try JSONEncoder().encode(saved)
        let restored = try JSONDecoder().decode([SavedCatalogSkill].self, from: data)

        #expect(restored == saved)
        let skills = restored.map(\.catalogSkill)
        #expect(skills.map(\.installationCommand) == [
            "npx skills add https://github.com/example/skills --skill sample",
            "npx skills add https://example.dev --skill sample"
        ])
        let restoredGitSkill = try #require(skills.first)
        #expect(restoredGitSkill.installs == nil)
        #expect(restoredGitSkill.activity.isEmpty)
        #expect(restoredGitSkill.previousInstalls == nil)
        #expect(restoredGitSkill.installChange == nil)
    }
}
