import Foundation
import AetherNoteCore

enum MaterialStyle: String, Codable, CaseIterable, Identifiable, Sendable {
    case glass, paper, white
    var id: String { rawValue }
}

enum NotebookSheetMode: String, Hashable, Sendable {
    case day
    case week
}

struct DeletedEntryUndo: Equatable, Sendable {
    let entry: Entry
    let day: Day
    let index: Int
}

struct Preferences: Codable, Equatable, Sendable {
    var language = Language.system
    var material = MaterialStyle.glass
    var showWeekends = false
    var motion = true
    var edgeReveal = false
    var lineEnabled = true
    var reminders = true
    var pinned = false

    init() {}

    private enum CodingKeys: String, CodingKey {
        case language, material, showWeekends, motion, edgeReveal, lineEnabled, reminders, pinned
    }

    init(from decoder: Decoder) throws {
        let values = try decoder.container(keyedBy: CodingKeys.self)
        language = try values.decodeIfPresent(Language.self, forKey: .language) ?? .system
        material = try values.decodeIfPresent(MaterialStyle.self, forKey: .material) ?? .glass
        showWeekends = try values.decodeIfPresent(Bool.self, forKey: .showWeekends) ?? false
        motion = try values.decodeIfPresent(Bool.self, forKey: .motion) ?? true
        edgeReveal = try values.decodeIfPresent(Bool.self, forKey: .edgeReveal) ?? false
        lineEnabled = try values.decodeIfPresent(Bool.self, forKey: .lineEnabled) ?? true
        reminders = try values.decodeIfPresent(Bool.self, forKey: .reminders) ?? true
        pinned = try values.decodeIfPresent(Bool.self, forKey: .pinned) ?? false
    }
}
