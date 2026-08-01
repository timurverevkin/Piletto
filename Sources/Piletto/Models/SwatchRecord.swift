import Foundation
import SwiftUI

struct SwatchRecord: Identifiable, Codable, Equatable, Hashable {
    var id: UUID
    var red: Double
    var green: Double
    var blue: Double
    var alpha: Double
    var hex: String
    var name: String?
    var notes: String?
    var source: String
    var createdAt: Date
    var sortOrder: Int

    init(
        id: UUID = UUID(),
        red: Double,
        green: Double,
        blue: Double,
        alpha: Double = 1,
        hex: String,
        name: String? = nil,
        notes: String? = nil,
        source: String = "eyedropper",
        createdAt: Date = .now,
        sortOrder: Int = 0
    ) {
        self.id = id
        self.red = red
        self.green = green
        self.blue = blue
        self.alpha = alpha
        self.hex = hex
        self.name = name
        self.notes = notes
        self.source = source
        self.createdAt = createdAt
        self.sortOrder = sortOrder
    }

    var swiftUIColor: Color {
        Color(.sRGB, red: red, green: green, blue: blue, opacity: alpha)
    }

    var hasCustomName: Bool {
        name?.isEmpty == false
    }

    var displayName: String {
        hasCustomName ? name! : hex
    }

    enum CodingKeys: String, CodingKey {
        case id, red, green, blue, alpha, hex, name, notes, source, createdAt, sortOrder
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        id = try container.decode(UUID.self, forKey: .id)
        red = try container.decode(Double.self, forKey: .red)
        green = try container.decode(Double.self, forKey: .green)
        blue = try container.decode(Double.self, forKey: .blue)
        alpha = try container.decodeIfPresent(Double.self, forKey: .alpha) ?? 1
        hex = try container.decode(String.self, forKey: .hex)
        name = try container.decodeIfPresent(String.self, forKey: .name)
        notes = try container.decodeIfPresent(String.self, forKey: .notes)
        source = try container.decodeIfPresent(String.self, forKey: .source) ?? "eyedropper"
        createdAt = try container.decode(Date.self, forKey: .createdAt)
        sortOrder = try container.decodeIfPresent(Int.self, forKey: .sortOrder) ?? 0
    }
}
