import SwiftUI
import Observation
import UIKit

// MARK: Models

nonisolated struct FoodItem: Codable, Identifiable, Hashable, Sendable {
    var id = UUID()
    var name: String
    /// Grams (or ml) eaten.
    var grams: Double
    /// Nutrition per 100 g, the basis for every edit of the portion.
    var kcal100: Double
    var protein100: Double
    var carbs100: Double
    var fat100: Double
    var source: String = "AI estimate"
    /// "high", "medium" or "low" for AI estimates; nil for label data.
    var confidence: String? = nil
    var isLabel: Bool { source != "AI estimate" }

    var kcal: Int { Int((kcal100 * grams / 100).rounded()) }
    var protein: Double { protein100 * grams / 100 }
    var carbs: Double { carbs100 * grams / 100 }
    var fat: Double { fat100 * grams / 100 }
}

nonisolated struct FoodEntry: Codable, Identifiable, Hashable, Sendable {
    var id = UUID()
    var date: Date = .now
    var title: String
    var items: [FoodItem]
    var photoFile: String?

    var kcal: Int { items.reduce(0) { $0 + $1.kcal } }
    var protein: Double { items.reduce(0) { $0 + $1.protein } }
    var carbs: Double { items.reduce(0) { $0 + $1.carbs } }
    var fat: Double { items.reduce(0) { $0 + $1.fat } }
}

nonisolated struct MacroTotals: Sendable {
    var kcal = 0
    var protein = 0.0
    var carbs = 0.0
    var fat = 0.0
}

nonisolated struct NutritionTargets: Sendable {
    var kcal: Int
    var protein: Int
    var carbs: Int
    var fat: Int
}

// MARK: Store (kept in its own file so older saves still load)

@Observable
final class FoodStore {
    var entries: [FoodEntry] {
        didSet { save() }
    }

    nonisolated private static var fileURL: URL { URL.documentsDirectory.appending(path: "him75-food.json") }

    init() {
        if let raw = try? Data(contentsOf: Self.fileURL),
           let decoded = try? JSONDecoder().decode([FoodEntry].self, from: raw) {
            entries = decoded
        } else {
            entries = []
        }
    }

    private func save() {
        if let raw = try? JSONEncoder().encode(entries) { try? raw.write(to: Self.fileURL, options: .atomic) }
    }

    func add(_ entry: FoodEntry, photo: UIImage?) {
        var e = entry
        if let photo, let data = photo.resized(maxSide: 600).jpegData(compressionQuality: 0.7) {
            let name = "food-\(e.id.uuidString).jpg"
            try? data.write(to: URL.documentsDirectory.appending(path: name), options: .atomic)
            e.photoFile = name
        }
        entries.append(e)
    }

    func remove(_ e: FoodEntry) {
        if let f = e.photoFile { try? FileManager.default.removeItem(at: URL.documentsDirectory.appending(path: f)) }
        entries.removeAll { $0.id == e.id }
    }

    func entries(on date: Date) -> [FoodEntry] {
        entries.filter { Calendar.current.isDate($0.date, inSameDayAs: date) }.sorted { $0.date < $1.date }
    }

    func totals(on date: Date) -> MacroTotals {
        entries(on: date).reduce(into: MacroTotals()) { t, e in
            t.kcal += e.kcal; t.protein += e.protein; t.carbs += e.carbs; t.fat += e.fat
        }
    }

    /// Recent distinct foods for one-tap re-logging.
    var recents: [FoodEntry] {
        var seen = Set<String>()
        return entries.sorted { $0.date > $1.date }.filter { seen.insert($0.title.lowercased()).inserted }.prefix(8).map { $0 }
    }

    static func photo(_ file: String?) -> UIImage? {
        guard let file else { return nil }
        return UIImage(contentsOfFile: URL.documentsDirectory.appending(path: file).path)
    }

    /// Daily targets built from the onboarding answers: height, weight and goal weight, "your day",
    /// chosen workouts, body type, current and dream physique, main goal, pace and diet.
    /// Mifflin-St Jeor (age is not asked, 28 is assumed), then a deficit or surplus, then macros.
    static func targets(for a: OnboardingAnswers) -> NutritionTargets {
        let w = Double(a.weightKg), h = Double(a.heightCm), gw = w * (a.goal == .loseFat ? 0.93 : a.goal == .buildMuscle ? 1.04 : 1.0)
        let bmr = 10 * w + 6.25 * h - 5 * Double(a.age) + 5

        // Daily life plus the workouts they picked.
        var activity: Double = switch a.day {
        case "Desk job": 1.30
        case "I walk a lot": 1.45
        case "On my feet all day": 1.55
        default: 1.35
        }
        for s in a.workouts {
            let add: Double = switch s {
            case .lifting, .boxing, .sports, .running, .cardio: 0.05
            case .calisthenics: 0.045
            case .walking: 0.02
            case .mobility: 0.01
            }
            activity += add
        }
        var tdee = bmr * activity
        // Body type: how easily they gain or hold weight.
        switch a.bodyType {
        case "Ectomorph": tdee *= 1.04
        case "Endomorph": tdee *= 0.97
        default: break
        }

        // Direction: the weight they want wins, then the goal, then the physique they dream of.
        enum Dir { case cut, bulk, hold, recomp }
        let delta = gw - w
        var dir: Dir
        if delta <= -1.5 { dir = .cut } else if delta >= 1.5 { dir = .bulk } else {
            switch a.goal {
            case .loseFat: dir = .cut
            case .buildMuscle: dir = .bulk
            case .getAesthetic: dir = .recomp
            default: dir = .hold
            }
            if dir == .hold || dir == .recomp {
                switch a.dreamBody {
                case "Shredded", "Lean": dir = .cut
                case "Big": dir = .bulk
                default: break
                }
            }
            if a.currentBody == "Heavy" || a.currentBody == "Soft", dir == .hold || dir == .recomp { dir = .cut }
            if a.currentBody == "Skinny", dir == .hold || dir == .recomp { dir = .bulk }
        }

        // Pace slider: slower is gentler, faster is stronger.
        let pace = min(1, max(0, a.pace))
        var kcalF: Double
        switch dir {
        case .cut:
            let weeklyPct = 0.35 + 0.45 * pace          // % of bodyweight per week
            var deficit = w * weeklyPct / 100 * 7700 / 7
            if a.currentBody == "Heavy" { deficit *= 1.1 }
            if a.currentBody == "Fit" || a.currentBody == "Average" { deficit *= 0.85 }
            kcalF = tdee - min(deficit, tdee * 0.28)
        case .bulk:
            kcalF = tdee + 150 + 300 * pace
            if a.bodyType == "Endomorph" || a.currentBody == "Soft" || a.currentBody == "Heavy" { kcalF -= 100 }
        case .recomp: kcalF = tdee - 100
        case .hold: kcalF = tdee
        }
        let floor = max(1500.0, bmr * 1.05)
        let kcal = Int((max(kcalF, floor) / 25).rounded()) * 25

        // Protein: higher when cutting, based on a lean reference weight.
        let ref = dir == .cut ? max(gw, w * 0.85) : max(w, gw)
        var perKg: Double = switch dir { case .cut: 2.2; case .bulk: 1.9; case .recomp: 2.1; case .hold: 1.8 }
        if a.diet == "High-protein" { perKg += 0.3 }
        if a.bodyType == "Skinny-fat" { perKg += 0.1 }
        if a.workouts.contains(.lifting) || a.workouts.contains(.calisthenics) { perKg += 0.1 }
        var protein = Int((ref * perKg).rounded())
        protein = min(protein, Int(Double(kcal) * 0.4 / 4))

        var fat: Int, carbs: Int
        if a.diet == "Keto" {
            carbs = 30
            fat = max(40, Int((Double(kcal - protein * 4 - carbs * 4) / 9).rounded()))
        } else {
            let fatShare = a.diet == "High-protein" ? 0.25 : (a.diet == "Vegetarian" ? 0.28 : 0.27)
            fat = max(Int((w * 0.6).rounded()), Int((Double(kcal) * fatShare / 9).rounded()))
            carbs = max(50, Int((Double(kcal - protein * 4 - fat * 9) / 4).rounded()))
        }
        return NutritionTargets(kcal: kcal, protein: protein, carbs: carbs, fat: fat)
    }
}

// MARK: Service: Gemini (via Rork) + Open Food Facts

nonisolated struct FoodLookupError: LocalizedError, Sendable {
    let message: String
    var errorDescription: String? { message }
}

nonisolated struct ScanQuestion: Identifiable, Hashable, Sendable {
    var id = UUID()
    var question: String
    var options: [String]
}

nonisolated struct ScanResult: Sendable {
    var title: String
    var items: [FoodItem]
    var notes: String
    var questions: [ScanQuestion] = []
}

nonisolated enum FoodService {
    static let model = "google/gemini-3-flash"

    private struct Draft: Decodable {
        struct Item: Decodable {
            var name: String
            var grams: Double
            var kcal_per_100g: Double
            var protein_per_100g: Double
            var carbs_per_100g: Double
            var fat_per_100g: Double
            var confidence: String?
        }
        struct Q: Decodable {
            var question: String
            var options: [String]
        }
        var cues: String?
        var questions: [Q]?
        var meal_name: String
        var is_food: Bool?
        var items: [Item]
        var notes: String?
    }

    private static let system = """
    You are a precise nutrition analyst, like a registered dietitian who weighs food. Identify every distinct food and drink.
    Rules for accuracy:
    - Estimate the weight in grams of each item as served, using scale cues: plate or bowl size (a dinner plate is about 26 cm), cutlery, hands, cups, cans, packaging, and typical serving sizes. Weigh cooked food as cooked.
    - Use USDA FoodData Central style values per 100 g for the exact preparation (fried vs grilled, with skin, with oil, sauces, dressings, cooking fat). Count hidden calories: oils, butter, sauces, sugar in drinks.
    - Split mixed dishes into main components (for example burger: bun, patty, cheese, sauce) when they can be seen or are standard.
    - Macros must match calories: kcal per 100 g should be close to 4*protein + 4*carbs + 9*fat (alcohol 7/g).
    - Packaged foods with a visible label or brand: use the real nutrition label values for that product when you know them.
    - First write "cues": the scale references you used (plate size, utensils, thickness, cup or can sizes) in one sentence, then weigh each item against them. Do not default to round numbers; commit to your best specific estimate.
    - Set confidence per item: "high" (clear, standard portion), "medium", or "low" (hidden ingredients, mixed dish, unclear size).
    - Add up to 2 "questions" ONLY about things that change calories by 10% or more and cannot be seen (cooking oil or butter, sauce or dressing amount, drink sugar, plate size, skin on). Each has 2 to 4 short tap answers. Leave the list empty when everything is clear.
    - If the image is not food, set is_food to false and items to [].
    Answer with JSON only, no markdown, in exactly this shape:
    {"is_food": true, "cues": "26 cm plate, fork for scale", "meal_name": "short name", "items": [{"name": "Grilled chicken breast", "grams": 150, "kcal_per_100g": 165, "protein_per_100g": 31, "carbs_per_100g": 0, "fat_per_100g": 3.6, "confidence": "high"}], "questions": [{"question": "Cooked with oil or butter?", "options": ["No oil", "1 tsp", "1 tbsp"]}], "notes": "one short sentence on assumptions"}
    """

    /// Photo of a meal, optional text hint from the user ("2 eggs, no oil").
    @MainActor static func analyze(image: UIImage?, text: String?) async throws -> ScanResult {
        var content: [[String: Any]] = []
        if let image, let data = image.resized(maxSide: 1280).jpegData(compressionQuality: 0.8) {
            content.append(["type": "image_url", "image_url": ["url": "data:image/jpeg;base64," + data.base64EncodedString()]])
        }
        var prompt = image == nil ? "Estimate the nutrition of this meal description." : "Analyze this meal photo."
        if let text, !text.trimmingCharacters(in: .whitespaces).isEmpty { prompt += " The user says: \"\(text)\". Trust the user's words over the picture when they conflict." }
        content.append(["type": "text", "text": prompt])
        let body: [String: Any] = [
            "model": model,
            "temperature": 0,
            "response_format": ["type": "json_object"],
            "messages": [
                ["role": "system", "content": system],
                ["role": "user", "content": content],
            ],
        ]
        let json = try await send(body)
        guard let draft = try? JSONDecoder().decode(Draft.self, from: Data(json.utf8)) else {
            throw FoodLookupError(message: "Couldn't read the result. Try again.")
        }
        if draft.is_food == false || draft.items.isEmpty { throw FoodLookupError(message: "No food found in that picture.") }
        let items = draft.items.map { i -> FoodItem in
            // Keep calories consistent with the macros the model returned.
            let atwater = 4 * i.protein_per_100g + 4 * i.carbs_per_100g + 9 * i.fat_per_100g
            let kcal = (i.kcal_per_100g > 0 && abs(i.kcal_per_100g - atwater) / max(atwater, 1) < 0.25) ? i.kcal_per_100g : max(i.kcal_per_100g, atwater)
            return FoodItem(name: i.name, grams: max(1, i.grams), kcal100: kcal, protein100: i.protein_per_100g, carbs100: i.carbs_per_100g, fat100: i.fat_per_100g, confidence: i.confidence?.lowercased())
        }
        let qs = (draft.questions ?? []).prefix(2).filter { $0.options.count >= 2 }.map { ScanQuestion(question: $0.question, options: Array($0.options.prefix(4))) }
        return ScanResult(title: draft.meal_name, items: items, notes: draft.notes ?? "", questions: qs)
    }

    private static func send(_ body: [String: Any]) async throws -> String {
        let base = Config.EXPO_PUBLIC_TOOLKIT_URL
        let key = Config.EXPO_PUBLIC_RORK_TOOLKIT_SECRET_KEY
        guard !base.isEmpty, !key.isEmpty, let url = URL(string: base + "/v2/vercel/v1/chat/completions") else {
            throw FoodLookupError(message: "AI isn't set up for this build yet.")
        }
        var req = URLRequest(url: url)
        req.httpMethod = "POST"
        req.timeoutInterval = 60
        req.setValue("Bearer " + key, forHTTPHeaderField: "Authorization")
        req.setValue("application/json", forHTTPHeaderField: "Content-Type")
        req.setValue(UUID().uuidString, forHTTPHeaderField: "idempotency-key")
        req.httpBody = try JSONSerialization.data(withJSONObject: body)
        var lastError = FoodLookupError(message: "Couldn't reach the scanner. Check your connection.")
        for attempt in 0..<3 {
            do {
                let (data, resp) = try await URLSession.shared.data(for: req)
                let code = (resp as? HTTPURLResponse)?.statusCode ?? 0
                if code == 200 {
                    guard let obj = try JSONSerialization.jsonObject(with: data) as? [String: Any],
                          let choice = (obj["choices"] as? [[String: Any]])?.first,
                          let msg = choice["message"] as? [String: Any],
                          var text = msg["content"] as? String else { throw FoodLookupError(message: "Empty answer. Try again.") }
                    text = text.trimmingCharacters(in: .whitespacesAndNewlines)
                    if text.hasPrefix("```") {
                        text = text.replacingOccurrences(of: "```json", with: "").replacingOccurrences(of: "```", with: "")
                    }
                    return text
                }
                if code == 402 { throw FoodLookupError(message: "Scanning is out of credits right now.") }
                if code == 401 || code == 413 { throw FoodLookupError(message: "Couldn't scan that photo.") }
                lastError = FoodLookupError(message: "The scanner is busy. Try again.")
                if code == 429 || code >= 500 { try await Task.sleep(for: .seconds(Double(attempt + 1) * 1.5)); continue }
                throw lastError
            } catch let e as FoodLookupError { throw e } catch {
                if attempt == 2 { break }
                try? await Task.sleep(for: .seconds(1))
            }
        }
        throw lastError
    }

    // MARK: Open Food Facts

    struct Product: Identifiable, Hashable, Sendable {
        var id: String
        var name: String
        var brand: String
        var kcal100: Double
        var protein100: Double
        var carbs100: Double
        var fat100: Double
        var servingGrams: Double?
        var servingLabel: String?

        func item(grams: Double? = nil) -> FoodItem {
            FoodItem(name: brand.isEmpty ? name : "\(name) (\(brand))", grams: grams ?? servingGrams ?? 100,
                     kcal100: kcal100, protein100: protein100, carbs100: carbs100, fat100: fat100, source: "Open Food Facts")
        }
    }

    private static func parse(_ p: [String: Any]) -> Product? {
        guard let n = p["nutriments"] as? [String: Any] else { return nil }
        func num(_ k: String) -> Double? {
            if let d = n[k] as? Double { return d }
            if let i = n[k] as? Int { return Double(i) }
            if let s = n[k] as? String { return Double(s) }
            return nil
        }
        var kcal = num("energy-kcal_100g")
        if kcal == nil, let kj = num("energy_100g") { kcal = kj / 4.184 }
        guard let kcal else { return nil }
        let name = ((p["product_name"] as? String) ?? "").trimmingCharacters(in: .whitespaces)
        guard !name.isEmpty else { return nil }
        let brand = ((p["brands"] as? String) ?? "").split(separator: ",").first.map { String($0).trimmingCharacters(in: .whitespaces) } ?? ""
        var serving: Double?
        if let q = p["serving_quantity"] as? Double { serving = q }
        else if let q = p["serving_quantity"] as? Int { serving = Double(q) }
        else if let s = p["serving_quantity"] as? String { serving = Double(s) }
        return Product(id: (p["code"] as? String) ?? UUID().uuidString, name: name, brand: brand, kcal100: kcal,
                       protein100: num("proteins_100g") ?? 0, carbs100: num("carbohydrates_100g") ?? 0, fat100: num("fat_100g") ?? 0,
                       servingGrams: (serving ?? 0) > 0 ? serving : nil, servingLabel: p["serving_size"] as? String)
    }

    private static let fields = "code,product_name,brands,nutriments,serving_size,serving_quantity"

    static func search(_ query: String) async -> [Product] {
        let q = query.trimmingCharacters(in: .whitespaces)
        guard q.count >= 2 else { return [] }
        var comps = URLComponents(string: "https://world.openfoodfacts.org/cgi/search.pl")!
        comps.queryItems = [
            .init(name: "search_terms", value: q), .init(name: "search_simple", value: "1"), .init(name: "action", value: "process"),
            .init(name: "json", value: "1"), .init(name: "page_size", value: "25"), .init(name: "fields", value: fields),
            .init(name: "sort_by", value: "unique_scans_n"),
        ]
        guard let url = comps.url else { return [] }
        var req = URLRequest(url: url)
        req.setValue("75Him/1.0 (support@him75.app)", forHTTPHeaderField: "User-Agent")
        req.timeoutInterval = 15
        guard let (data, _) = try? await URLSession.shared.data(for: req),
              let obj = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
              let products = obj["products"] as? [[String: Any]] else { return [] }
        return products.compactMap(parse)
    }

    static func barcode(_ code: String) async -> Product? {
        guard let url = URL(string: "https://world.openfoodfacts.org/api/v2/product/\(code).json?fields=\(fields)") else { return nil }
        var req = URLRequest(url: url)
        req.setValue("75Him/1.0 (support@him75.app)", forHTTPHeaderField: "User-Agent")
        req.timeoutInterval = 15
        guard let (data, _) = try? await URLSession.shared.data(for: req),
              let obj = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
              (obj["status"] as? Int) == 1, let p = obj["product"] as? [String: Any] else { return nil }
        var withCode = p; withCode["code"] = code
        return parse(withCode)
    }
}
