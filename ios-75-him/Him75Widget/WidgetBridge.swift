import Foundation
import WidgetKit

nonisolated struct WidgetTask: Codable, Sendable, Hashable {
    var id: String
    var title: String
    var emoji: String
    var done: Bool
}

nonisolated struct WidgetSnapshot: Codable, Sendable {
    var startDate: Date
    var dayKey: String
    var streak: Int
    var score: Int
    var pointsToday: Int
    var tasks: [WidgetTask]
    /// One entry per challenge day (75): 0 = nothing/future, 1 = partial, 2 = perfect.
    var days: [Int]
    var pendingToggles: [String] = []
}

nonisolated enum WidgetBridge {
    static let group = "group.app.rork.him75.x9p3w6"
    static let key = "widgetSnapshot"

    static func read() -> WidgetSnapshot? {
        guard let raw = UserDefaults(suiteName: group)?.data(forKey: key) else { return nil }
        return try? JSONDecoder().decode(WidgetSnapshot.self, from: raw)
    }

    static func write(_ snap: WidgetSnapshot) {
        guard let raw = try? JSONEncoder().encode(snap) else { return }
        UserDefaults(suiteName: group)?.set(raw, forKey: key)
        WidgetCenter.shared.reloadAllTimelines()
    }
}
