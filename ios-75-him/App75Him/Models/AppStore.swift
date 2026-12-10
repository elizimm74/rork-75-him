import SwiftUI
import Observation

@Observable
final class AppStore {
    var data: AppData {
        didSet { save() }
    }
    /// Set to jump to a tab from anywhere (0 Home, 1 Workout, 2 Recipes, 3 Chat, 4 Profile).
    var requestedTab: Int?

    nonisolated private static var fileURL: URL {
        URL.documentsDirectory.appending(path: "him75.json")
    }

    init() {
        if let raw = try? Data(contentsOf: Self.fileURL),
           let decoded = try? JSONDecoder().decode(AppData.self, from: raw) {
            data = decoded
            for i in data.tasks.indices where data.tasks[i].title == "Two workouts, one outdoors" {
                data.tasks[i].title = "Complete today's workout"
            }
        } else {
            data = AppData()
        }
    }

    private func save() {
        if let raw = try? JSONEncoder().encode(data) {
            try? raw.write(to: Self.fileURL, options: .atomic)
        }
        syncWidget()
    }

    // MARK: Onboarding

    func finishOnboarding(_ answers: OnboardingAnswers) {
        data.answers = answers
        data.profile.name = answers.name.isEmpty ? "you" : answers.name
        data.startDate = Calendar.current.startOfDay(for: .now)
        data.onboarded = true
    }

    func restartOnboarding() {
        data.onboarded = false
    }

    func resetChallenge() {
        data.startDate = Calendar.current.startOfDay(for: .now)
        data.days = [:]
    }

    // MARK: Challenge days

    var dayNumber: Int {
        let days = Calendar.current.dateComponents([.day], from: Calendar.current.startOfDay(for: data.startDate), to: Calendar.current.startOfDay(for: .now)).day ?? 0
        return min(75, max(1, days + 1))
    }

    static func key(for date: Date) -> String {
        let c = Calendar.current.dateComponents([.year, .month, .day], from: date)
        return String(format: "%04d-%02d-%02d", c.year ?? 0, c.month ?? 0, c.day ?? 0)
    }

    var today: DayRecord {
        data.days[Self.key(for: .now)] ?? DayRecord()
    }

    func isDone(_ task: ChallengeTask) -> Bool {
        today.completed.contains(task.id)
    }

    func toggle(_ task: ChallengeTask) {
        let key = Self.key(for: .now)
        var record = data.days[key] ?? DayRecord()
        if record.completed.contains(task.id) {
            record.completed.remove(task.id)
        } else {
            record.completed.insert(task.id)
        }
        data.days[key] = record
    }

    func markDone(_ task: ChallengeTask) {
        let key = Self.key(for: .now)
        var record = data.days[key] ?? DayRecord()
        record.completed.insert(task.id)
        data.days[key] = record
    }

    var completedToday: Int {
        data.tasks.filter { isDone($0) }.count
    }

    /// Days where every task was ticked.
    var perfectDays: Int {
        data.days.values.filter { record in
            !data.tasks.isEmpty && data.tasks.allSatisfy { record.completed.contains($0.id) }
        }.count
    }

    // MARK: Streaks

    /// Consecutive days (ending today, or yesterday if today is not done yet) a task was ticked.
    func streak(for task: ChallengeTask) -> Int {
        let cal = Calendar.current
        var day = cal.startOfDay(for: .now)
        if !(data.days[Self.key(for: day)]?.completed.contains(task.id) ?? false) {
            day = cal.date(byAdding: .day, value: -1, to: day) ?? day
        }
        var count = 0
        while data.days[Self.key(for: day)]?.completed.contains(task.id) ?? false {
            count += 1
            day = cal.date(byAdding: .day, value: -1, to: day) ?? day
        }
        return count
    }

    /// Consecutive days where every task was ticked.
    /// Points: every habit ticked is worth 20 points, a perfect day adds a 50 bonus.
    var score: Int {
        let total = max(data.tasks.count, 1)
        return data.days.values.reduce(0) { sum, rec in
            let done = rec.completed.count
            guard done > 0 else { return sum }
            return sum + done * 20 + (done >= total ? 50 : 0)
        }
    }

    var pointsToday: Int {
        let done = today.completed.count
        return done * 20 + (done >= max(data.tasks.count, 1) && done > 0 ? 50 : 0)
    }

    /// How close the user is to the goal set in onboarding: points earned versus a
    /// perfect run over the weeks the plan said it would take.
    var goalProgress: Double {
        let perfectDay = Double(max(data.tasks.count, 1) * 20 + 50)
        let target = Double(data.answers.daysToGoal) * perfectDay * 0.85
        return min(1, Double(score) / max(target, 1))
    }

    var daysToGoal: Int {
        let cal = Calendar.current
        let end = cal.date(byAdding: .day, value: data.answers.daysToGoal, to: cal.startOfDay(for: data.startDate)) ?? .now
        return max(0, cal.dateComponents([.day], from: cal.startOfDay(for: .now), to: end).day ?? 0)
    }

    var goalDateText: String {
        let cal = Calendar.current
        let end = cal.date(byAdding: .day, value: data.answers.daysToGoal, to: cal.startOfDay(for: data.startDate)) ?? .now
        return end.formatted(.dateTime.month(.abbreviated).day())
    }

    var goalWeightText: String {
        let a = data.answers
        return a.usesImperialWeight ? "\(Int((Double(a.goalWeightKg) * 2.20462).rounded())) lbs" : "\(a.goalWeightKg) kg"
    }

    var dayStreak: Int {
        let cal = Calendar.current
        func perfect(_ d: Date) -> Bool {
            guard let r = data.days[Self.key(for: d)], !data.tasks.isEmpty else { return false }
            return data.tasks.allSatisfy { r.completed.contains($0.id) }
        }
        var day = cal.startOfDay(for: .now)
        if !perfect(day) { day = cal.date(byAdding: .day, value: -1, to: day) ?? day }
        var count = 0
        while perfect(day) {
            count += 1
            day = cal.date(byAdding: .day, value: -1, to: day) ?? day
        }
        return count
    }

    // MARK: Photos

    func setProof(_ imageData: Data, for task: ChallengeTask) {
        guard let file = Self.storeImage(imageData) else { return }
        let key = Self.key(for: .now)
        var record = data.days[key] ?? DayRecord()
        record.proofs[task.id] = file
        record.completed.insert(task.id)
        data.days[key] = record
    }

    func proof(for task: ChallengeTask) -> UIImage? {
        guard let file = today.proofs[task.id] else { return nil }
        return Self.loadImage(file)
    }

    var progressPhotos: [ProgressPhoto] { (data.progressLog ?? []).sorted { $0.date < $1.date } }

    func addProgressPhoto(_ imageData: Data, angle: String = "Front", date: Date = .now) {
        guard let file = Self.storeImage(imageData) else { return }
        let cal = Calendar.current
        var log = data.progressLog ?? []
        log.removeAll { cal.isDate($0.date, inSameDayAs: date) && ($0.angle ?? "Front") == angle }
        log.append(ProgressPhoto(date: date, file: file, angle: angle))
        data.progressLog = log
    }

    func deleteProgressPhoto(_ id: UUID) {
        data.progressLog?.removeAll { $0.id == id }
    }

    func setAvatar(_ imageData: Data) {
        data.profile.avatarFile = Self.storeImage(imageData)
    }

    var avatar: UIImage? {
        guard let file = data.profile.avatarFile else { return nil }
        return Self.loadImage(file)
    }

    /// All proof photos, newest first.
    var allProofs: [String] {
        data.days.sorted { $0.key > $1.key }.flatMap { $0.value.proofs.values.sorted() }
    }

    static func storeImage(_ raw: Data) -> String? {
        guard let image = UIImage(data: raw) else { return nil }
        let maxSide: CGFloat = 1200
        let scale = min(1, maxSide / max(image.size.width, image.size.height))
        let size = CGSize(width: image.size.width * scale, height: image.size.height * scale)
        let resized = UIGraphicsImageRenderer(size: size).image { _ in image.draw(in: CGRect(origin: .zero, size: size)) }
        guard let jpeg = resized.jpegData(compressionQuality: 0.82) else { return nil }
        let name = UUID().uuidString + ".jpg"
        do {
            try jpeg.write(to: URL.documentsDirectory.appending(path: name))
            return name
        } catch {
            return nil
        }
    }

    static func loadImage(_ file: String) -> UIImage? {
        UIImage(contentsOfFile: URL.documentsDirectory.appending(path: file).path())
    }

    // MARK: Workouts & meals

    func logWorkout(_ log: WorkoutLog) {
        data.workoutLogs.append(log)
        if let first = data.tasks.first(where: { $0.title.lowercased().contains("workout") }) {
            markDone(first)
        }
    }

    func didTrainToday(_ title: String) -> Bool {
        data.workoutLogs.contains { Calendar.current.isDateInToday($0.date) && $0.title == title }
    }

    func toggleSaved(_ mealID: String) {
        if data.savedMeals.contains(mealID) {
            data.savedMeals.remove(mealID)
        } else {
            data.savedMeals.insert(mealID)
        }
    }

    // MARK: Meal plan

    func plannedMeal(for slot: MealSlot, on date: Date) -> Meal {
        let key = Self.key(for: date)
        if let overrideID = data.mealPlanOverrides?[key]?[slot.rawValue],
           let meal = MealCatalog.meal(id: overrideID) {
            return meal
        }
        let dayOfYear = Calendar.current.ordinality(of: .day, in: .year, for: date) ?? 1
        return MealCatalog.defaultMeal(for: slot, dayOfYear: dayOfYear)
    }

    func swapMeal(_ meal: Meal, in slot: MealSlot, on date: Date) {
        let key = Self.key(for: date)
        var map = data.mealPlanOverrides ?? [:]
        var dayMap = map[key] ?? [:]
        dayMap[slot.rawValue] = meal.id
        map[key] = dayMap
        data.mealPlanOverrides = map
    }

    func loggedEntryID(for slot: MealSlot, on date: Date) -> UUID? {
        data.loggedPlanSlots?[Self.key(for: date)]?[slot.rawValue]
    }

    func setLoggedEntry(_ entryID: UUID?, for slot: MealSlot, on date: Date) {
        let key = Self.key(for: date)
        var map = data.loggedPlanSlots ?? [:]
        var dayMap = map[key] ?? [:]
        if let entryID {
            dayMap[slot.rawValue] = entryID
        } else {
            dayMap.removeValue(forKey: slot.rawValue)
        }
        map[key] = dayMap
        data.loggedPlanSlots = map
    }

    func plannedTotals(on date: Date) -> MacroTotals {
        MealSlot.allCases.reduce(into: MacroTotals()) { totals, slot in
            let meal = plannedMeal(for: slot, on: date)
            totals.kcal += meal.kcal
            totals.protein += Double(meal.protein)
            totals.carbs += Double(meal.carbs)
            totals.fat += Double(meal.fat)
        }
    }
}

extension AppStore {
    var friendSnapshot: FriendSnapshot {
        FriendSnapshot(done: data.tasks.filter { isDone($0) }.map(\.title),
                       total: data.tasks.count, score: score, streak: dayStreak,
                       day: dayNumber, dayKey: FriendsService.todayKey)
    }
}


extension AppStore {
    func syncWidget() {
        guard data.onboarded else { return }
        let cal = Calendar.current
        let start = cal.startOfDay(for: data.startDate)
        var days: [Int] = []
        for i in 0..<75 {
            guard let d = cal.date(byAdding: .day, value: i, to: start), d <= .now,
                  let r = data.days[Self.key(for: d)], !r.completed.isEmpty else { days.append(0); continue }
            let all = !data.tasks.isEmpty && data.tasks.allSatisfy { r.completed.contains($0.id) }
            days.append(all ? 2 : 1)
        }
        let pending = WidgetBridge.read()?.pendingToggles ?? []
        WidgetBridge.write(WidgetSnapshot(
            startDate: data.startDate, dayKey: Self.key(for: .now), streak: dayStreak, score: score, pointsToday: pointsToday,
            tasks: data.tasks.map { WidgetTask(id: $0.id.uuidString, title: $0.title, emoji: $0.emoji, done: isDone($0)) },
            days: days, pendingToggles: pending))
    }

    /// Ticks made from the Home Screen widget are applied when the app opens.
    func applyWidgetToggles() {
        guard var snap = WidgetBridge.read(), !snap.pendingToggles.isEmpty else { return }
        let ids = snap.pendingToggles
        snap.pendingToggles = []
        WidgetBridge.write(snap)
        for id in ids {
            if let task = data.tasks.first(where: { $0.id.uuidString == id }), !isDone(task) { markDone(task) }
        }
    }
}
