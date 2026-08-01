import Foundation

struct PaletteRecord: Identifiable, Codable, Equatable, Hashable {
    var id: UUID
    var name: String
    var sortOrder: Int
    var colors: [SwatchRecord]
    var updatedAt: Date

    init(
        id: UUID = UUID(),
        name: String,
        sortOrder: Int = 0,
        colors: [SwatchRecord] = [],
        updatedAt: Date = .now
    ) {
        self.id = id
        self.name = name
        self.sortOrder = sortOrder
        self.colors = colors
        self.updatedAt = updatedAt
    }

    var sortedColors: [SwatchRecord] {
        colors.sorted { $0.sortOrder < $1.sortOrder }
    }

    var accentColor: (r: Double, g: Double, b: Double)? {
        guard let first = sortedColors.first else { return nil }
        return (first.red, first.green, first.blue)
    }

    enum CodingKeys: String, CodingKey {
        case id, name, sortOrder, colors, updatedAt
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        id = try container.decode(UUID.self, forKey: .id)
        name = try container.decode(String.self, forKey: .name)
        sortOrder = try container.decodeIfPresent(Int.self, forKey: .sortOrder) ?? 0
        colors = try container.decodeIfPresent([SwatchRecord].self, forKey: .colors) ?? []
        updatedAt = try container.decodeIfPresent(Date.self, forKey: .updatedAt) ?? colors.map(\.createdAt).max() ?? .now
    }
}
