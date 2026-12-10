import SwiftUI

private let mealGreen = Color(red: 0.34, green: 0.80, blue: 0.58)

struct MealsView: View {
    @Environment(AppStore.self) private var store
    @Environment(FoodStore.self) private var food

    @State private var selectedDate: Date = Calendar.current.startOfDay(for: .now)
    @State private var openedSlot: MealSlot?
    @State private var swappingSlot: MealSlot?
    @State private var openedMealDirect: Meal?
    @State private var showSaved = false
    @State private var showLog = false
    @State private var showScan = false

    private var targets: NutritionTargets {
        FoodStore.targets(for: store.data.answers)
    }

    private var eaten: MacroTotals {
        food.totals(on: selectedDate)
    }

    private var planned: MacroTotals {
        store.plannedTotals(on: selectedDate)
    }

    private var weekDates: [Date] {
        let cal = Calendar.current
        let today = cal.startOfDay(for: .now)
        let weekday = cal.component(.weekday, from: today) // 1 = Sun, 2 = Mon
        let daysFromMonday = (weekday + 5) % 7
        guard let monday = cal.date(byAdding: .day, value: -daysFromMonday, to: today) else { return [today] }
        return (0..<7).compactMap { cal.date(byAdding: .day, value: $0, to: monday) }
    }

    private var mealSlots: [MealSlot] {
        [.breakfast, .lunch, .dinner]
    }

    private var snackSlots: [MealSlot] {
        [.afternoonSnack, .eveningSnack]
    }

    private var loggedSlotCount: Int {
        MealSlot.allCases.filter { isSlotLogged($0) }.count
    }

    var body: some View {
        ScrollView(showsIndicators: false) {
            VStack(alignment: .leading, spacing: 20) {
                header
                weekStrip
                macroGoalsCard
                sectionHeader(isToday ? "Planned meals" : "\(dayName(selectedDate))'s meals", subtitle: "3 core meals")
                VStack(spacing: 12) {
                    ForEach(mealSlots) { slot in
                        mealCard(for: slot)
                    }
                }
                sectionHeader("Snacks", subtitle: "2 high-protein snacks")
                VStack(spacing: 12) {
                    ForEach(snackSlots) { slot in
                        mealCard(for: slot)
                    }
                }
            }
            .padding(.horizontal, 18)
            .padding(.top, 10)
            .padding(.bottom, 108)
        }
        .background(VibeBackdrop())
        .fullScreenCover(isPresented: $showScan) { FoodScanView() }
        .sheet(isPresented: $showLog) {
            FoodLogView()
                .presentationDetents([.large])
                .presentationDragIndicator(.visible)
        }
        .sheet(isPresented: $showSaved) {
            SavedMealsView { meal in
                showSaved = false
                Task {
                    try? await Task.sleep(for: .milliseconds(350))
                    openedMealDirect = meal
                }
            }
            .presentationDetents([.medium, .large])
            .presentationDragIndicator(.visible)
        }
        .sheet(item: $swappingSlot) { slot in
            SwapMealSheet(
                slot: slot,
                currentMeal: store.plannedMeal(for: slot, on: selectedDate)
            ) { replacement in
                Haptics.tap()
                let wasLogged = isSlotLogged(slot)
                if wasLogged {
                    toggleLogged(slot: slot)
                }
                withAnimation(.spring(duration: 0.35)) {
                    store.swapMeal(replacement, in: slot, on: selectedDate)
                }
                if wasLogged {
                    toggleLogged(slot: slot)
                }
                swappingSlot = nil
            }
            .presentationDetents([.medium, .large])
            .presentationDragIndicator(.visible)
        }
        .sheet(item: $openedSlot) { slot in
            let meal = store.plannedMeal(for: slot, on: selectedDate)
            MealDetailView(
                meal: meal,
                slotLabel: "\(slot.label) · \(slot.timeHint)",
                isLogged: isSlotLogged(slot),
                onToggleLog: { toggleLogged(slot: slot) },
                onSwap: {
                    openedSlot = nil
                    Task {
                        try? await Task.sleep(for: .milliseconds(350))
                        swappingSlot = slot
                    }
                }
            )
            .presentationDragIndicator(.visible)
        }
        .sheet(item: $openedMealDirect) { meal in
            MealDetailView(meal: meal)
                .presentationDragIndicator(.visible)
        }
    }

    // MARK: Header

    private var header: some View {
        HStack(alignment: .center, spacing: 12) {
            VStack(alignment: .leading, spacing: 2) {
                Headline.makeText("*Meal* **plan**", size: 32)
                    .foregroundStyle(Theme.ink)
                Text("Day \(store.dayNumber) · \(store.data.answers.diet ?? "High-protein")")
                    .font(.serif(13))
                    .foregroundStyle(Theme.muted)
            }
            Spacer(minLength: 8)
            HStack(spacing: 8) {
                topAction(icon: "camera.viewfinder", filled: true) {
                    Haptics.tap(); showScan = true
                }
                topAction(icon: "flame", filled: false) {
                    Haptics.tap(); showLog = true
                }
                topAction(icon: store.data.savedMeals.isEmpty ? "bookmark" : "bookmark.fill", filled: false) {
                    Haptics.tap(); showSaved = true
                }
            }
        }
    }

    private func topAction(icon: String, filled: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: icon)
                .font(.system(size: 15, weight: .semibold))
                .foregroundStyle(filled ? Theme.onInk : Theme.ink)
                .frame(width: 40, height: 40)
                .background(Circle().fill(filled ? Theme.ink : Theme.card))
                .overlay(Circle().strokeBorder(filled ? .clear : Theme.hairline, lineWidth: 1))
        }
        .buttonStyle(PressableStyle())
    }

    // MARK: Week Strip

    private var weekStrip: some View {
        let cal = Calendar.current
        return HStack(spacing: 6) {
            ForEach(weekDates, id: \.self) { date in
                let selected = cal.isDate(date, inSameDayAs: selectedDate)
                let today = cal.isDateInToday(date)
                Button {
                    Haptics.select()
                    withAnimation(.spring(duration: 0.3)) { selectedDate = date }
                } label: {
                    VStack(spacing: 4) {
                        Text(shortWeekday(date))
                            .font(.system(size: 11, weight: .medium))
                            .foregroundStyle(selected ? Theme.onInk.opacity(0.7) : Theme.muted)
                        Text("\(cal.component(.day, from: date))")
                            .font(.serif(15, weight: .semibold))
                            .foregroundStyle(selected ? Theme.onInk : Theme.ink)
                        Circle()
                            .fill(today ? (selected ? Theme.onInk : Theme.ink) : .clear)
                            .frame(width: 4, height: 4)
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 9)
                    .background(
                        RoundedRectangle(cornerRadius: 16, style: .continuous)
                            .fill(selected ? Theme.ink : Theme.card)
                    )
                    .overlay(
                        RoundedRectangle(cornerRadius: 16, style: .continuous)
                            .strokeBorder(selected ? .clear : Theme.hairline, lineWidth: 1)
                    )
                }
                .buttonStyle(.plain)
            }
        }
    }

    // MARK: Macro Goals Hero Card

    private var macroGoalsCard: some View {
        let remaining = targets.kcal - eaten.kcal
        let eatenRatio = min(1.0, Double(eaten.kcal) / Double(max(1, targets.kcal)))
        let plannedRatio = min(1.0, Double(planned.kcal) / Double(max(1, targets.kcal)))

        return VStack(alignment: .leading, spacing: 18) {
            HStack(alignment: .top) {
                VStack(alignment: .leading, spacing: 4) {
                    Text("DAILY GOALS")
                        .font(.system(size: 11, weight: .semibold))
                        .tracking(1.2)
                        .foregroundStyle(Theme.muted)
                    HStack(alignment: .firstTextBaseline, spacing: 6) {
                        Text("\(eaten.kcal)")
                            .font(.serif(36, weight: .semibold))
                            .foregroundStyle(Theme.ink)
                            .contentTransition(.numericText())
                        Text("/ \(targets.kcal) kcal")
                            .font(.serif(16))
                            .foregroundStyle(Theme.muted)
                    }
                }
                Spacer()
                Text(remaining >= 0 ? "\(remaining) left" : "\(abs(remaining)) over")
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundStyle(remaining >= 0 && remaining <= 200 ? mealGreen : Theme.ink)
                    .padding(.horizontal, 11)
                    .padding(.vertical, 6)
                    .background(
                        Capsule().fill(
                            remaining >= 0 && remaining <= 200
                            ? mealGreen.opacity(0.16)
                            : Theme.disabled
                        )
                    )
            }

            // Dual progress bar: translucent planned total behind crisp eaten total
            VStack(spacing: 8) {
                GeometryReader { geo in
                    ZStack(alignment: .leading) {
                        Capsule()
                            .fill(Theme.disabled)
                        Capsule()
                            .fill(Theme.ink.opacity(0.20))
                            .frame(width: max(8, geo.size.width * plannedRatio))
                        Capsule()
                            .fill(Theme.ink)
                            .frame(width: eaten.kcal > 0 ? max(8, geo.size.width * eatenRatio) : 0)
                            .animation(.spring(duration: 0.4), value: eaten.kcal)
                    }
                }
                .frame(height: 8)

                HStack {
                    Text("Planned: \(planned.kcal) kcal")
                        .font(.system(size: 12, weight: .medium))
                        .foregroundStyle(Theme.muted)
                    Spacer()
                    Text("\(loggedSlotCount) of \(MealSlot.allCases.count) eaten")
                        .font(.system(size: 12, weight: .medium))
                        .foregroundStyle(loggedSlotCount == MealSlot.allCases.count ? mealGreen : Theme.muted)
                }
            }

            Divider().overlay(Theme.hairline)

            // 3 crisp macro goal columns
            HStack(spacing: 12) {
                macroGoalColumn(
                    label: "Protein",
                    eaten: Int(eaten.protein.rounded()),
                    goal: targets.protein,
                    planned: Int(planned.protein.rounded()),
                    tint: Color(red: 0.34, green: 0.80, blue: 0.58)
                )
                macroGoalColumn(
                    label: "Carbs",
                    eaten: Int(eaten.carbs.rounded()),
                    goal: targets.carbs,
                    planned: Int(planned.carbs.rounded()),
                    tint: Color(red: 0.92, green: 0.74, blue: 0.40)
                )
                macroGoalColumn(
                    label: "Fat",
                    eaten: Int(eaten.fat.rounded()),
                    goal: targets.fat,
                    planned: Int(planned.fat.rounded()),
                    tint: Color(red: 0.56, green: 0.70, blue: 0.94)
                )
            }
        }
        .padding(18)
        .cardStyle(radius: 24)
    }

    private func macroGoalColumn(label: String, eaten: Int, goal: Int, planned: Int, tint: Color) -> some View {
        let eatenRatio = min(1.0, Double(eaten) / Double(max(1, goal)))
        let plannedRatio = min(1.0, Double(planned) / Double(max(1, goal)))

        return VStack(alignment: .leading, spacing: 7) {
            Text(label)
                .font(.system(size: 12, weight: .medium))
                .foregroundStyle(Theme.muted)
            HStack(alignment: .firstTextBaseline, spacing: 2) {
                Text("\(eaten)")
                    .font(.serif(18, weight: .semibold))
                    .foregroundStyle(Theme.ink)
                    .contentTransition(.numericText())
                Text("/\(goal)g")
                    .font(.system(size: 12))
                    .foregroundStyle(Theme.muted)
            }
            GeometryReader { geo in
                ZStack(alignment: .leading) {
                    Capsule().fill(Theme.disabled)
                    Capsule()
                        .fill(tint.opacity(0.24))
                        .frame(width: max(4, geo.size.width * plannedRatio))
                    Capsule()
                        .fill(tint)
                        .frame(width: eaten > 0 ? max(4, geo.size.width * eatenRatio) : 0)
                        .animation(.spring(duration: 0.4), value: eaten)
                }
            }
            .frame(height: 5)
            Text("Plan \(planned)g")
                .font(.system(size: 11))
                .foregroundStyle(Theme.muted.opacity(0.85))
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    // MARK: Section Header

    private func sectionHeader(_ title: String, subtitle: String) -> some View {
        HStack(alignment: .firstTextBaseline) {
            Text(title)
                .font(.serif(22, weight: .semibold))
                .foregroundStyle(Theme.ink)
            Spacer()
            Text(subtitle)
                .font(.system(size: 12, weight: .medium))
                .foregroundStyle(Theme.muted)
        }
        .padding(.top, 2)
    }

    // MARK: Planned Meal Card

    private func mealCard(for slot: MealSlot) -> some View {
        let meal = store.plannedMeal(for: slot, on: selectedDate)
        let logged = isSlotLogged(slot)

        return HStack(spacing: 13) {
            // Tappable photo + info opens recipe details
            Button {
                Haptics.tap()
                openedSlot = slot
            } label: {
                HStack(spacing: 13) {
                    ZStack(alignment: .topLeading) {
                        PhotoView(name: meal.image)
                            .frame(width: 82, height: 82)
                            .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
                            .opacity(logged ? 0.68 : 1)

                        if logged {
                            Image(systemName: "checkmark")
                                .font(.system(size: 10, weight: .bold))
                                .foregroundStyle(.white)
                                .frame(width: 22, height: 22)
                                .background(Circle().fill(mealGreen))
                                .padding(6)
                        }
                    }

                    VStack(alignment: .leading, spacing: 5) {
                        Text("\(slot.label.uppercased()) · \(meal.minutes) MIN")
                            .font(.system(size: 10, weight: .semibold))
                            .tracking(0.8)
                            .foregroundStyle(Theme.muted)

                        Text(meal.title)
                            .font(.serif(17, weight: .semibold))
                            .foregroundStyle(Theme.ink)
                            .lineLimit(2)
                            .multilineTextAlignment(.leading)

                        HStack(spacing: 6) {
                            Text("\(meal.kcal) kcal")
                                .font(.system(size: 12, weight: .semibold))
                                .foregroundStyle(Theme.ink.opacity(0.9))
                            Text("· \(meal.protein)P · \(meal.carbs)C · \(meal.fat)F")
                                .font(.system(size: 12))
                                .foregroundStyle(Theme.muted)
                        }
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)

            // Quick controls: Log eaten + Swap
            VStack(spacing: 8) {
                Button {
                    toggleLogged(slot: slot)
                } label: {
                    Image(systemName: logged ? "checkmark.circle.fill" : "circle")
                        .font(.system(size: 24, weight: .medium))
                        .foregroundStyle(logged ? mealGreen : Theme.muted.opacity(0.7))
                        .frame(width: 34, height: 34)
                }
                .buttonStyle(PressableStyle())
                .accessibilityLabel(logged ? "Remove from food log" : "Mark meal eaten")

                Button {
                    Haptics.tap()
                    swappingSlot = slot
                } label: {
                    Image(systemName: "arrow.triangle.2.circlepath")
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundStyle(Theme.muted)
                        .frame(width: 32, height: 32)
                        .background(Circle().fill(Theme.disabled))
                }
                .buttonStyle(PressableStyle())
                .accessibilityLabel("Swap \(slot.label)")
            }
        }
        .padding(12)
        .cardStyle(radius: 22)
    }

    // MARK: Logging Integration

    private func isSlotLogged(_ slot: MealSlot) -> Bool {
        guard let entryID = store.loggedEntryID(for: slot, on: selectedDate) else { return false }
        return food.entries.contains { $0.id == entryID }
    }

    private func toggleLogged(slot: MealSlot) {
        Haptics.tap()
        if let entryID = store.loggedEntryID(for: slot, on: selectedDate),
           let existing = food.entries.first(where: { $0.id == entryID }) {
            withAnimation(.spring(duration: 0.3)) {
                food.remove(existing)
                store.setLoggedEntry(nil, for: slot, on: selectedDate)
            }
        } else {
            let meal = store.plannedMeal(for: slot, on: selectedDate)
            let item = FoodItem(
                name: meal.title,
                grams: 100,
                kcal100: Double(meal.kcal),
                protein100: Double(meal.protein),
                carbs100: Double(meal.carbs),
                fat100: Double(meal.fat),
                source: "Meal plan"
            )
            let logDate = Calendar.current.isDateInToday(selectedDate) ? Date.now : selectedDate
            let entry = FoodEntry(date: logDate, title: meal.title, items: [item])
            withAnimation(.spring(duration: 0.3)) {
                food.add(entry, photo: nil)
                store.setLoggedEntry(entry.id, for: slot, on: selectedDate)
            }
        }
    }

    // MARK: Date Helpers

    private var isToday: Bool {
        Calendar.current.isDateInToday(selectedDate)
    }

    private func shortWeekday(_ date: Date) -> String {
        let f = DateFormatter()
        f.dateFormat = "EEEEE"
        return f.string(from: date)
    }

    private func dayName(_ date: Date) -> String {
        let f = DateFormatter()
        f.dateFormat = "EEEE"
        return f.string(from: date)
    }
}

// MARK: Swap Meal Sheet

private struct SwapMealSheet: View {
    let slot: MealSlot
    let currentMeal: Meal
    var onSelect: (Meal) -> Void

    @State private var showAll = false

    private var options: [Meal] {
        showAll ? MealCatalog.all : MealCatalog.meals(in: slot.category)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            HStack(alignment: .center) {
                Headline.makeText("*Swap* **\(slot.label.lowercased())**", size: 26)
                    .foregroundStyle(Theme.ink)
                Spacer()
                Button {
                    Haptics.select()
                    withAnimation(.spring(duration: 0.25)) { showAll.toggle() }
                } label: {
                    Text(showAll ? slot.category.rawValue : "All meals")
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundStyle(Theme.ink)
                        .padding(.horizontal, 12)
                        .padding(.vertical, 7)
                        .background(Capsule().fill(Theme.disabled))
                }
                .buttonStyle(.plain)
            }
            .padding(.top, 20)

            ScrollView(showsIndicators: false) {
                VStack(spacing: 10) {
                    ForEach(options) { meal in
                        let selected = meal.id == currentMeal.id
                        Button { onSelect(meal) } label: {
                            HStack(spacing: 12) {
                                PhotoView(name: meal.image)
                                    .frame(width: 66, height: 66)
                                    .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))

                                VStack(alignment: .leading, spacing: 4) {
                                    Text(meal.title)
                                        .font(.serif(16, weight: .semibold))
                                        .foregroundStyle(Theme.ink)
                                        .multilineTextAlignment(.leading)
                                    Text("\(meal.kcal) kcal · \(meal.protein)g P · \(meal.carbs)g C · \(meal.fat)g F")
                                        .font(.system(size: 12))
                                        .foregroundStyle(Theme.muted)
                                    Text("\(meal.minutes) min prep")
                                        .font(.system(size: 11))
                                        .foregroundStyle(Theme.muted.opacity(0.8))
                                }
                                Spacer()
                                if selected {
                                    Image(systemName: "checkmark.circle.fill")
                                        .font(.system(size: 22))
                                        .foregroundStyle(mealGreen)
                                } else {
                                    Image(systemName: "plus.circle")
                                        .font(.system(size: 22))
                                        .foregroundStyle(Theme.muted)
                                }
                            }
                            .padding(10)
                            .cardStyle(radius: 18)
                            .overlay(
                                RoundedRectangle(cornerRadius: 18, style: .continuous)
                                    .strokeBorder(selected ? mealGreen.opacity(0.6) : .clear, lineWidth: 1.5)
                            )
                        }
                        .buttonStyle(PressableStyle())
                    }
                }
                .padding(.bottom, 24)
            }
        }
        .padding(.horizontal, 20)
        .background(Theme.canvas)
    }
}

// MARK: Meal Detail Sheet

struct MealDetailView: View {
    let meal: Meal
    var slotLabel: String? = nil
    var isLogged: Bool = false
    var onToggleLog: (() -> Void)? = nil
    var onSwap: (() -> Void)? = nil

    @Environment(AppStore.self) private var store

    var body: some View {
        let saved = store.data.savedMeals.contains(meal.id)
        ScrollView(showsIndicators: false) {
            VStack(alignment: .leading, spacing: 20) {
                PhotoView(name: meal.image)
                    .frame(height: 300)
                    .clipShape(RoundedRectangle(cornerRadius: 28, style: .continuous))
                    .padding(.horizontal, 12)
                    .padding(.top, 12)

                VStack(alignment: .leading, spacing: 18) {
                    HStack(alignment: .top) {
                        VStack(alignment: .leading, spacing: 4) {
                            if let slotLabel {
                                Text(slotLabel.uppercased())
                                    .font(.system(size: 11, weight: .semibold))
                                    .tracking(1)
                                    .foregroundStyle(Theme.muted)
                            }
                            Text(meal.title).font(.serif(30, weight: .semibold))
                            Text("\(meal.minutes) min · \(meal.category.rawValue)")
                                .font(.serif(14)).foregroundStyle(Theme.muted)
                        }
                        Spacer()
                        Button {
                            Haptics.tap()
                            withAnimation(.spring(duration: 0.3, bounce: 0.5)) { store.toggleSaved(meal.id) }
                        } label: {
                            Image(systemName: saved ? "bookmark.fill" : "bookmark")
                                .font(.system(size: 16, weight: .semibold))
                                .foregroundStyle(saved ? Theme.onInk : Theme.ink)
                                .frame(width: 44, height: 44)
                                .background(Circle().fill(saved ? Theme.ink : Theme.card))
                                .overlay(Circle().strokeBorder(Theme.hairline))
                                .symbolEffect(.bounce, value: saved)
                        }
                        .buttonStyle(PressableStyle())
                    }

                    HStack(spacing: 8) {
                        macro("\(meal.kcal)", "kcal")
                        macro("\(meal.protein)g", "protein")
                        macro("\(meal.carbs)g", "carbs")
                        macro("\(meal.fat)g", "fat")
                    }

                    if let onToggleLog {
                        HStack(spacing: 10) {
                            Button {
                                onToggleLog()
                            } label: {
                                HStack(spacing: 8) {
                                    Image(systemName: isLogged ? "checkmark.circle.fill" : "plus.circle.fill")
                                        .font(.system(size: 16, weight: .semibold))
                                    Text(isLogged ? "Logged to today" : "Log this meal")
                                        .font(.serif(16, weight: .semibold))
                                }
                                .foregroundStyle(isLogged ? .white : Theme.onInk)
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 14)
                                .background(
                                    Capsule().fill(isLogged ? mealGreen : Theme.ink)
                                )
                            }
                            .buttonStyle(PressableStyle())

                            if let onSwap {
                                Button {
                                    onSwap()
                                } label: {
                                    HStack(spacing: 6) {
                                        Image(systemName: "arrow.triangle.2.circlepath")
                                            .font(.system(size: 14, weight: .semibold))
                                        Text("Swap")
                                            .font(.serif(15, weight: .semibold))
                                    }
                                    .foregroundStyle(Theme.ink)
                                    .padding(.horizontal, 18)
                                    .padding(.vertical, 14)
                                    .background(Capsule().fill(Theme.card))
                                    .overlay(Capsule().strokeBorder(Theme.hairline))
                                }
                                .buttonStyle(PressableStyle())
                            }
                        }
                    }

                    Headline("**Ingredients**", size: 22, alignment: .leading)
                    VStack(alignment: .leading, spacing: 10) {
                        ForEach(meal.ingredients, id: \.self) { item in
                            HStack(spacing: 10) {
                                Circle().fill(Theme.ink).frame(width: 5, height: 5)
                                Text(item).font(.serif(15))
                            }
                        }
                    }

                    Headline("**Method**", size: 22, alignment: .leading)
                    VStack(alignment: .leading, spacing: 14) {
                        ForEach(Array(meal.steps.enumerated()), id: \.offset) { i, step in
                            HStack(alignment: .top, spacing: 12) {
                                Text("\(i + 1)").font(.serif(20, italic: true)).frame(width: 18)
                                Text(step).font(.serif(15)).fixedSize(horizontal: false, vertical: true)
                            }
                        }
                    }
                }
                .foregroundStyle(Theme.ink)
                .padding(.horizontal, 22)
                .padding(.bottom, 40)
            }
        }
        .background(Theme.canvas)
    }

    private func macro(_ value: String, _ label: String) -> some View {
        VStack(spacing: 2) {
            Text(value).font(.serif(17, weight: .semibold))
            Text(label).font(.serif(11)).foregroundStyle(Theme.muted)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 12)
        .cardStyle(radius: 16)
    }
}

// MARK: Saved Meals Sheet

private struct SavedMealsView: View {
    @Environment(AppStore.self) private var store
    var onOpen: (Meal) -> Void

    var body: some View {
        let saved = MealCatalog.all.filter { store.data.savedMeals.contains($0.id) }
        VStack(alignment: .leading, spacing: 16) {
            Headline("*Saved* **meals**", size: 28, alignment: .leading)
                .padding(.top, 24)
            if saved.isEmpty {
                VStack(spacing: 8) {
                    Image(systemName: "bookmark").font(.serif(28)).foregroundStyle(Theme.muted)
                    Text("Tap the bookmark on any meal to keep it here.")
                        .font(.serif(14)).foregroundStyle(Theme.muted)
                        .multilineTextAlignment(.center)
                }
                .frame(maxWidth: .infinity)
                .padding(.top, 40)
                Spacer()
            } else {
                ScrollView(showsIndicators: false) {
                    VStack(spacing: 10) {
                        ForEach(saved) { meal in
                            Button { onOpen(meal) } label: {
                                HStack(spacing: 14) {
                                    PhotoView(name: meal.image).frame(width: 64, height: 64)
                                        .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                                    VStack(alignment: .leading, spacing: 3) {
                                        Text(meal.title).font(.serif(16, weight: .semibold))
                                        Text("\(meal.kcal) kcal · \(meal.protein)g protein · \(meal.minutes) min")
                                            .font(.system(size: 12)).foregroundStyle(Theme.muted)
                                    }
                                    Spacer()
                                    Image(systemName: "chevron.right").foregroundStyle(Theme.muted)
                                }
                                .foregroundStyle(Theme.ink)
                                .padding(10)
                                .cardStyle(radius: 20)
                            }
                            .buttonStyle(PressableStyle())
                        }
                    }
                    .padding(.bottom, 24)
                }
            }
        }
        .padding(.horizontal, 20)
        .background(Theme.canvas)
    }
}
