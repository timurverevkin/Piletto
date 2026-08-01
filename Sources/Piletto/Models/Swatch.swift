import Foundation
import SwiftUI

struct Swatch: Identifiable, Codable, Hashable, Sendable {
    var id: UUID
    var red: Double
    var green: Double
    var blue: Double
    var alpha: Double
    var hex: String
    var name: String?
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
        self.createdAt = createdAt
        self.sortOrder = sortOrder
    }

    var swiftUIColor: Color {
        Color(.sRGB, red: red, green: green, blue: blue, opacity: alpha)
    }

    var displayName: String {
        name?.isEmpty == false ? name! : hex
    }

    var hasCustomName: Bool {
        name?.isEmpty == false
    }
}
