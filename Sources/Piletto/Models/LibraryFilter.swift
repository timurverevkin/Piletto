import Foundation

enum LibraryFilter: Hashable, Identifiable {
    case all
    case recent
    case palette(UUID)

    var id: String {
        switch self {
        case .all: "all"
        case .recent: "recent"
        case .palette(let id): id.uuidString
        }
    }
}
