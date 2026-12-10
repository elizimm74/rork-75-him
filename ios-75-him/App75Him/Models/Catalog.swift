import Foundation

nonisolated struct Exercise: Identifiable, Hashable, Sendable {
    var id: String { name }
    let name: String
    let sets: Int
    let reps: String
    let image: String
    var cue: String = ""
}

nonisolated struct WorkoutDay: Identifiable, Hashable, Sendable {
    var id: String { title }
    let title: String
    let subtitle: String
    let minutes: Int
    let image: String
    let exercises: [Exercise]
    var isRest: Bool = false
}

enum WorkoutCatalog {
    static let push = WorkoutDay(title: "Push Day", subtitle: "Chest · Shoulders · Triceps", minutes: 52, image: "hero_push", exercises: [
        Exercise(name: "Incline dumbbell press", sets: 4, reps: "10", image: "ex_dbpress", cue: "Slow 3s lower, elbows at 45°"),
        Exercise(name: "Flat bench press", sets: 4, reps: "8", image: "ex_bench", cue: "Shoulder blades pinned back"),
        Exercise(name: "Cable fly", sets: 3, reps: "12", image: "ex_chest", cue: "Squeeze for a full second"),
        Exercise(name: "Seated shoulder press", sets: 4, reps: "8", image: "ex_shoulders", cue: "Brace your core, no arching"),
        Exercise(name: "Lateral raise", sets: 4, reps: "15", image: "ex_rings", cue: "Lead with the elbows"),
        Exercise(name: "Rope pushdown", sets: 3, reps: "12", image: "ex_triceps", cue: "Split the rope at the bottom"),
    ])

    static let pull = WorkoutDay(title: "Pull Day", subtitle: "Back · Biceps · Rear delts", minutes: 50, image: "hero_pull", exercises: [
        Exercise(name: "Weighted pull-up", sets: 4, reps: "6–8", image: "ex_pullup", cue: "Chest to the bar"),
        Exercise(name: "Lat pulldown", sets: 3, reps: "10", image: "ex_pulldown", cue: "Pull to the upper chest"),
        Exercise(name: "Barbell row", sets: 4, reps: "8", image: "ex_row", cue: "Flat back, row to the hips"),
        Exercise(name: "Face pull", sets: 3, reps: "15", image: "ex_back", cue: "Thumbs back, hold the squeeze"),
        Exercise(name: "Incline dumbbell curl", sets: 3, reps: "12", image: "ex_seatedcurl", cue: "No swinging"),
        Exercise(name: "Hammer curl", sets: 3, reps: "12", image: "ex_biceps"),
    ])

    static let legs = WorkoutDay(title: "Leg Day", subtitle: "Quads · Hamstrings · Glutes", minutes: 55, image: "hero_legs", exercises: [
        Exercise(name: "Back squat", sets: 4, reps: "6–8", image: "ex_squat", cue: "Hips below parallel"),
        Exercise(name: "Romanian deadlift", sets: 4, reps: "8", image: "ex_row", cue: "Push the hips back"),
        Exercise(name: "Walking lunge", sets: 3, reps: "12 each", image: "ex_legs"),
        Exercise(name: "Leg extension", sets: 3, reps: "15", image: "ex_legext"),
        Exercise(name: "Standing calf raise", sets: 4, reps: "15", image: "ex_calf", cue: "Pause at the top"),
    ])

    static let upper = WorkoutDay(title: "Upper Aesthetic", subtitle: "V-taper · Arms · Shoulders", minutes: 48, image: "mood_city", exercises: [
        Exercise(name: "Overhead press", sets: 4, reps: "8", image: "ex_dbpress"),
        Exercise(name: "Wide-grip pull-up", sets: 4, reps: "AMRAP", image: "ex_pullup"),
        Exercise(name: "Cable lateral raise", sets: 4, reps: "15", image: "ex_shoulders"),
        Exercise(name: "Dips", sets: 3, reps: "10", image: "ex_pushup"),
        Exercise(name: "EZ-bar curl", sets: 3, reps: "10", image: "ex_arnoldcurl"),
        Exercise(name: "Overhead tricep extension", sets: 3, reps: "12", image: "ex_triceps"),
    ])

    static let conditioning = WorkoutDay(title: "Outdoor Conditioning", subtitle: "Run · Intervals · Core", minutes: 40, image: "hero_cardio", exercises: [
        Exercise(name: "Easy warm-up jog", sets: 1, reps: "10 min", image: "ex_run"),
        Exercise(name: "Hill sprints", sets: 8, reps: "20 s", image: "w_running", cue: "Walk back down to recover"),
        Exercise(name: "Hanging knee raise", sets: 3, reps: "15", image: "ex_rings"),
        Exercise(name: "Plank", sets: 3, reps: "45 s", image: "ex_pushup"),
        Exercise(name: "Cool-down walk", sets: 1, reps: "10 min", image: "w_walking"),
    ])

    static let boxing = WorkoutDay(title: "Fight Conditioning", subtitle: "Bag work · Footwork · Core", minutes: 45, image: "w_boxing", exercises: [
        Exercise(name: "Jump rope", sets: 3, reps: "3 min", image: "w_cardio"),
        Exercise(name: "Heavy bag rounds", sets: 6, reps: "3 min", image: "w_boxing", cue: "1 min rest between rounds"),
        Exercise(name: "Shadow boxing", sets: 2, reps: "3 min", image: "ex_shadow"),
        Exercise(name: "Russian twist", sets: 3, reps: "20", image: "ex_pushup"),
    ])

    static let mobility = WorkoutDay(title: "Recovery & Mobility", subtitle: "Stretch · Walk · Breathe", minutes: 30, image: "w_mobility", exercises: [
        Exercise(name: "Outdoor walk", sets: 1, reps: "30 min", image: "day_walk"),
        Exercise(name: "Hip flexor stretch", sets: 2, reps: "60 s each", image: "w_mobility"),
        Exercise(name: "Thoracic rotations", sets: 2, reps: "10 each", image: "ex_stretch"),
        Exercise(name: "Box breathing", sets: 1, reps: "5 min", image: "ex_breath"),
    ], isRest: true)

    /// Monday-first weekly split built from the onboarding answers.
    static func week(for answers: OnboardingAnswers) -> [WorkoutDay] {
        let cardioDay: WorkoutDay = (answers.workouts.contains(.boxing) || answers.workouts.contains(.sports) || answers.workouts.contains(.walking)) ? boxing : conditioning
        switch answers.goal {
        case .loseFat:
            return [push, cardioDay, legs, pull, cardioDay, upper, mobility]
        case .getAesthetic:
            return [push, pull, legs, upper, cardioDay, pull, mobility]
        case .buildMuscle:
            return [push, pull, legs, mobility, upper, legs, mobility]
        default:
            return [push, pull, cardioDay, legs, upper, cardioDay, mobility]
        }
    }

    /// Today's session (index 0 = Monday).
    static func todayIndex() -> Int {
        let weekday = Calendar.current.component(.weekday, from: .now) // 1 = Sunday
        return (weekday + 5) % 7
    }
}

nonisolated enum MealCategory: String, CaseIterable, Sendable {
    case all = "All", mornings = "Mornings", lunch = "Lunch", snacks = "Snacks", dinners = "Dinners"
}

nonisolated struct Meal: Identifiable, Hashable, Sendable {
    let id: String
    let title: String
    let category: MealCategory
    let minutes: Int
    let image: String
    let kcal: Int
    let protein: Int
    let carbs: Int
    let fat: Int
    let ingredients: [String]
    let steps: [String]
    /// Relative card height in the masonry grid.
    var tall: Bool = false
}

enum MealCatalog {
    static let all: [Meal] = [
        Meal(id: "steak-eggs", title: "steak & eggs", category: .mornings, minutes: 12, image: "meal_steak_eggs", kcal: 620, protein: 52, carbs: 28, fat: 32,
             ingredients: ["150 g sirloin steak", "2 eggs", "1 slice sourdough", "Salt, pepper, butter"],
             steps: ["Pat the steak dry and season well.", "Sear 3 min per side in a hot pan, then rest 5 min.", "Fry the eggs in the same pan.", "Toast the sourdough and slice the steak."], tall: true),
        Meal(id: "protein-oats", title: "protein oats", category: .mornings, minutes: 5, image: "meal_protein_oats", kcal: 480, protein: 38, carbs: 58, fat: 12,
             ingredients: ["60 g rolled oats", "1 scoop whey", "1 banana", "1 tbsp peanut butter", "Blueberries"],
             steps: ["Cook the oats with water or milk.", "Stir in the whey off the heat.", "Top with banana, berries and peanut butter."]),
        Meal(id: "egg-wrap", title: "egg white wrap", category: .mornings, minutes: 8, image: "meal_egg_wrap", kcal: 410, protein: 40, carbs: 34, fat: 11,
             ingredients: ["150 ml egg whites", "1 whole wheat wrap", "60 g turkey", "Spinach, hot sauce"],
             steps: ["Pour the egg whites into a hot pan.", "Place the wrap on top and flip after 1 min.", "Fill with turkey and spinach, roll and toast."], tall: true),
        Meal(id: "chicken-rice", title: "chicken teriyaki bowl", category: .lunch, minutes: 20, image: "meal_chicken_rice", kcal: 650, protein: 48, carbs: 72, fat: 14,
             ingredients: ["180 g chicken thigh", "150 g cooked rice", "Cucumber, edamame", "Teriyaki sauce, sesame"],
             steps: ["Cube and pan-fry the chicken until golden.", "Glaze with teriyaki for the last minute.", "Serve over rice with cucumber and edamame."], tall: true),
        Meal(id: "yogurt-bowl", title: "greek yogurt bowl", category: .snacks, minutes: 4, image: "meal_yogurt_bowl", kcal: 320, protein: 30, carbs: 34, fat: 6,
             ingredients: ["250 g greek yogurt", "30 g granola", "Berries", "1 tsp honey"],
             steps: ["Spoon the yogurt into a bowl.", "Top with granola, berries and honey."]),
        Meal(id: "salmon-greens", title: "salmon & greens", category: .dinners, minutes: 18, image: "meal_salmon_greens", kcal: 590, protein: 44, carbs: 30, fat: 30,
             ingredients: ["180 g salmon fillet", "80 g quinoa", "Half an avocado", "Mixed greens, lemon"],
             steps: ["Season the salmon and sear skin-side down for 5 min.", "Flip and cook 2 more minutes.", "Serve on quinoa and greens with avocado and lemon."], tall: true),
        Meal(id: "steak-rice", title: "steak & rice bowl", category: .dinners, minutes: 25, image: "meal_steak_rice", kcal: 710, protein: 55, carbs: 70, fat: 20,
             ingredients: ["200 g flank steak", "150 g cooked rice", "Roasted peppers", "Chimichurri"],
             steps: ["Roast the peppers at 220°C for 15 min.", "Sear the steak 4 min per side and rest.", "Slice against the grain and serve with chimichurri."]),
    ]

    static func meals(in category: MealCategory) -> [Meal] {
        category == .all ? all : all.filter { $0.category == category }
    }
}
