import Foundation

nonisolated enum MainGoal: String, Codable, CaseIterable, Sendable {
    case loseFat, buildMuscle, getAesthetic, feelConfident, improveHealth
    var title: String {
        switch self {
        case .loseFat: "Lose fat"
        case .buildMuscle: "Build muscle"
        case .getAesthetic: "Get aesthetic"
        case .feelConfident: "Feel confident"
        case .improveHealth: "Improve health"
        }
    }
}

nonisolated enum FocusArea: String, Codable, CaseIterable, Sendable {
    case shoulders, chest, arms, abs, back, legs
    var title: String { rawValue.capitalized }
}

nonisolated enum WorkoutStyle: String, Codable, CaseIterable, Sendable {
    case lifting, running, calisthenics, boxing, cardio, mobility, sports, walking
    var title: String { rawValue.capitalized }
}

nonisolated struct OnboardingAnswers: Codable, Sendable, Equatable {
    var heardFrom: String?
    var goal: MainGoal?
    var planWants: Set<String> = []
    var workouts: Set<WorkoutStyle> = []
    var focus: Set<FocusArea> = [.chest, .shoulders, .abs]
    var bodyType: String?
    var currentBody: String?
    var dreamBody: String?
    var day: String?
    var energy: String?
    var sleep: String?
    var diet: String?
    var water: String?
    var relates: Bool?
    var name: String = ""
    var age: Int = 28
    var heightCm: Int = 180
    var usesImperialHeight = false
    var weightKg: Int = 78
    var goalWeightKg: Int = 76
    var usesImperialWeight = true
    var pace: Double = 0.5
    var special: String?

    /// Weeks to goal, from the pace the user picked and their goal.
    var weeksToGoal: Int {
        let base: Double = switch goal {
        case .buildMuscle: 12
        case .getAesthetic: 10
        case .loseFat: 8
        default: 8
        }
        return max(4, Int((base * (1.35 - pace * 0.7)).rounded()))
    }

    var daysToGoal: Int { 75 }

    var goalDate: Date {
        Calendar.current.date(byAdding: .day, value: daysToGoal, to: .now) ?? .now
    }
}

nonisolated struct ChallengeTask: Codable, Identifiable, Hashable, Sendable {
    var id = UUID()
    var title: String
    var emoji: String
}

nonisolated struct DayRecord: Codable, Sendable {
    var completed: Set<UUID> = []
    /// task id -> proof photo file name in Documents
    var proofs: [UUID: String] = [:]
}

nonisolated struct WorkoutLog: Codable, Identifiable, Sendable {
    var id = UUID()
    var date: Date
    var title: String
    var minutes: Int
    var setsDone: Int
}

nonisolated struct Profile: Codable, Sendable {
    var name: String = ""
    var bio: String = ""
    var avatarFile: String?
}

nonisolated struct ProgressPhoto: Codable, Sendable, Identifiable, Equatable {
    var id = UUID()
    var date: Date = .now
    var file: String
    var angle: String? = nil
}

nonisolated struct AppData: Codable, Sendable {
    var onboarded = false
    var answers = OnboardingAnswers()
    var profile = Profile()
    var startDate: Date = .now
    var tasks: [ChallengeTask] = AppData.defaultTasks
    var days: [String: DayRecord] = [:]
    var workoutLogs: [WorkoutLog] = []
    var savedMeals: Set<String> = []
    var progressLog: [ProgressPhoto]? = nil
    /// dateKey ("yyyy-MM-dd") -> [MealSlot.rawValue: meal.id]
    var mealPlanOverrides: [String: [String: String]]? = nil
    /// dateKey ("yyyy-MM-dd") -> [MealSlot.rawValue: FoodEntry.id]
    var loggedPlanSlots: [String: [String: UUID]]? = nil

    static let defaultTasks: [ChallengeTask] = [
        ChallengeTask(title: "Complete today's workout", emoji: "🏋️"),
        ChallengeTask(title: "Drink a gallon of water", emoji: "💧"),
        ChallengeTask(title: "Follow your diet, no alcohol", emoji: "🥩"),
        ChallengeTask(title: "Read 10 pages", emoji: "📖"),
        ChallengeTask(title: "Take a progress photo", emoji: "📸"),
    ]
}
