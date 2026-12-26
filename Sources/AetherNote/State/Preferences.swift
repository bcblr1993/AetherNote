import Foundation
import AetherNoteCore

enum MaterialStyle: String, Codable, CaseIterable, Identifiable, Sendable {
    case glass, white, paper
    var id: String { rawValue }
}

enum AppearanceMode: String, Codable, CaseIterable, Identifiable, Sendable {
    case system, light, dark
    var id: String { rawValue }
}

enum AppSection: Hashable, Sendable {
    case day
    case timeline
    case calendar
    case tasks
    case starred
    case photos
    case tag(String)
}

struct DeletedEntryUndo: Equatable, Sendable {
    let entry: Entry
    let day: Day
    let index: Int
}

struct Preferences: Codable, Equatable, Sendable {
    var language = Language.system
    var material = MaterialStyle.glass
    var appearance = AppearanceMode.system
    var motion = true
    var reminders = true
    var showMenuBarIcon = true

    // Legacy v0.1–v0.4 fields retained for lossless decoding compatibility
    var showWeekends = false
    var edgeReveal = false
    var lineEnabled = true
    var pinned = false

    init() {}

    private enum CodingKeys: String, CodingKey {
        case language, material, appearance, motion, reminders, showMenuBarIcon
        case showWeekends, edgeReveal, lineEnabled, pinned
    }

    init(from decoder: Decoder) throws {
        let values = try decoder.container(keyedBy: CodingKeys.self)
        language = try values.decodeIfPresent(Language.self, forKey: .language) ?? .system
        material = try values.decodeIfPresent(MaterialStyle.self, forKey: .material) ?? .glass
        appearance = try values.decodeIfPresent(AppearanceMode.self, forKey: .appearance) ?? .system
        motion = try values.decodeIfPresent(Bool.self, forKey: .motion) ?? true
        reminders = try values.decodeIfPresent(Bool.self, forKey: .reminders) ?? true
        showMenuBarIcon = try values.decodeIfPresent(Bool.self, forKey: .showMenuBarIcon) ?? true
        showWeekends = try values.decodeIfPresent(Bool.self, forKey: .showWeekends) ?? false
        edgeReveal = try values.decodeIfPresent(Bool.self, forKey: .edgeReveal) ?? false
        lineEnabled = try values.decodeIfPresent(Bool.self, forKey: .lineEnabled) ?? true
        pinned = try values.decodeIfPresent(Bool.self, forKey: .pinned) ?? false
    }
}
