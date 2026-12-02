struct SavedCatalogSkill: Identifiable, Codable, Equatable, Sendable {
    let id: String
    let name: String
    let source: String
    let slug: String

    init(_ skill: CatalogSkill) {
        id = skill.id
        name = skill.name
        source = skill.source
        slug = skill.slug
    }

    var catalogSkill: CatalogSkill {
        CatalogSkill(id: id, name: name, source: source, slug: slug)
    }
}
