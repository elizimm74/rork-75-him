import SwiftUI

enum OnboardingStep: Int, CaseIterable {
    case welcome, become, name
    case hear, goal
    case age, height, curWeight, current, dream
    case plan, workouts
    case energy, sleep, diet
    case speed
    case potential, drift, clock
    case creating, ready

    var section: (title: String, index: Int, progress: Double)? {
        let about: [OnboardingStep] = [.name, .hear, .goal]
        let body: [OnboardingStep] = [.age, .height, .curWeight, .current, .dream]
        let training: [OnboardingStep] = [.plan, .workouts]
        let habits: [OnboardingStep] = [.energy, .sleep, .diet]
        let plan: [OnboardingStep] = [.speed]
        for (i, group) in [about, body, training, habits, plan].enumerated() {
            if let pos = group.firstIndex(of: self) {
                let title = ["About you", "Your body", "Training", "Habits", "Your plan"][i]
                return (title, i, Double(pos + 1) / Double(group.count))
            }
        }
        return nil
    }
}

struct OnboardingFlow: View {
    @Environment(AppStore.self) private var store
    @State private var step: OnboardingStep = .welcome
    @State private var answers = OnboardingAnswers()
    @State private var forward = true

    var body: some View {
        ZStack {
            Theme.canvas.ignoresSafeArea()
            screen(for: step)
                .id(step)
                .transition(.asymmetric(
                    insertion: .move(edge: forward ? .trailing : .leading).combined(with: .opacity),
                    removal: .move(edge: forward ? .leading : .trailing).combined(with: .opacity)))
        }
        .overlay(alignment: .topTrailing) {
            if step != .creating && step != .ready {
                Button {
                    Haptics.tap()
                    if answers.name.trimmingCharacters(in: .whitespaces).isEmpty { answers.name = store.data.profile.name }
                    store.finishOnboarding(answers)
                } label: {
                    Text("Skip")
                        .font(.system(size: 13, weight: .medium)).foregroundStyle(.white)
                        .padding(.horizontal, 14).frame(height: 32)
                        .background(Capsule().fill(.black.opacity(0.45)))
                        .overlay(Capsule().strokeBorder(.white.opacity(0.25), lineWidth: 0.5))
                }
                .buttonStyle(PressableStyle())
                .padding(.trailing, 18).padding(.top, 8)
            }
        }
        .overlay(alignment: .topLeading) {
            if [.become, .drift, .clock, .ready].contains(step) {
                Button {
                    Haptics.tap()
                    if step == .ready { forward = false; step = .speed } else { back() }
                } label: {
                    Image(systemName: "chevron.left")
                        .font(.system(size: 14, weight: .semibold)).foregroundStyle(.white)
                        .frame(width: 34, height: 34)
                        .background(Circle().fill(.black.opacity(0.45)))
                        .overlay(Circle().strokeBorder(.white.opacity(0.25), lineWidth: 0.5))
                }
                .buttonStyle(PressableStyle())
                .padding(.leading, 18).padding(.top, 8)
            }
        }
        .animation(.spring(duration: 0.45, bounce: 0.1), value: step)
        .onAppear {
            answers = store.data.answers
            if answers.name.isEmpty { answers.name = store.data.profile.name }
        }
    }

    private func next() {
        guard var n = OnboardingStep(rawValue: step.rawValue + 1) else { return }
        if n == .potential, let m = OnboardingStep(rawValue: n.rawValue + 1) { n = m } // hidden for now
        forward = true
        step = n
    }

    private func back() {
        guard var p = OnboardingStep(rawValue: step.rawValue - 1) else { return }
        if p == .potential, let m = OnboardingStep(rawValue: p.rawValue - 1) { p = m } // hidden for now
        forward = false
        step = p
    }

    private func header(dark: Bool = false) -> OnboardingHeader {
        let s = step.section ?? ("", 0, 0)
        return OnboardingHeader(title: s.title, section: s.index, progress: s.progress, dark: dark, onBack: back)
    }

    @ViewBuilder
    private func screen(for step: OnboardingStep) -> some View {
        switch step {
        case .welcome: WelcomeScreen(onNext: next)
        case .become: BecomeScreen(onReady: next)
        case .hear: hearScreen
        case .goal: goalScreen
        case .plan: planScreen
        case .workouts: workoutsScreen
        case .current: currentScreen
        case .dream: dreamScreen
        case .energy: energyScreen
        case .sleep: sleepScreen
        case .diet: dietScreen
        case .name: nameScreen
        case .age: ageScreen
        case .height: heightScreen
        case .curWeight: weightScreen(current: true)
        case .speed: speedScreen
        case .potential: PotentialScreen(weeks: answers.weeksToGoal, dream: answers.dreamBody, onContinue: next)
        case .drift: DriftScreen(onContinue: next)
        case .clock: DayClockScreen(name: answers.name, onContinue: next)
        case .creating: CreatingPlanScreen(onDone: next)
        case .ready:
            PlanReadyScreen(answers: answers, onGetPlan: { store.finishOnboarding(answers) })
        }
    }

    // MARK: About you

    private var hearScreen: some View {
        VStack(spacing: 0) {
            header()
            Headline("How did *you* **hear about 75 Him?**", size: 31)
                .padding(.horizontal, 40)
                .padding(.top, 22)
            VStack(alignment: .leading, spacing: 6) {
                ForEach(["TikTok", "Instagram", "YouTube", "Friend", "Other"], id: \.self) { option in
                    RadioRow(title: option, selected: answers.heardFrom == option) { answers.heardFrom = option }
                }
            }
            .padding(.horizontal, 40)
            .padding(.top, 34)
            Spacer(minLength: 0)
        }
        .overlay(alignment: .bottom) {
            ContinueBar(enabled: answers.heardFrom != nil, action: next)
        }
    }

    private var goalScreen: some View {
        QuestionScreen(header: header(), headline: "What's *your* main **goal?**", continueEnabled: answers.goal != nil, onContinue: next) {
            let items: [(MainGoal, String, String)] = [
                (.loseFat, "goal_fat", "w_calisthenics"), (.buildMuscle, "goal_muscle", "w_lifting"),
                (.getAesthetic, "goal_aesthetic", "mood_pool"), (.feelConfident, "goal_confident", "day_walk"),
                (.improveHealth, "goal_health", "w_running"),
            ]
            OptionList {
                ForEach(items, id: \.0) { item in
                    OptionRow(title: item.0.title, image: item.1, fallback: item.2, selected: answers.goal == item.0) {
                        answers.goal = item.0
                    }
                }
            }
        }
    }

    private var planScreen: some View {
        QuestionScreen(header: header(), headline: "What do you want in *your* **plan?**", continueEnabled: !answers.planWants.isEmpty, onContinue: next) {
            let items: [(String, String, String)] = [
                ("Meal plans", "plan_meal", "meal_chicken_rice"), ("Workout plan", "plan_workout", "hero_push"),
                ("Calorie counting", "plan_calories", "meal_steak_rice"), ("Recovery & sleep", "plan_recovery", "sleep_hero"),
                ("Habit tracking", "plan_habits", "hero_push"),
            ]
            OptionList {
                ForEach(items, id: \.0) { item in
                    OptionRow(title: item.0, image: item.1, fallback: item.2,
                              selected: answers.planWants.contains(item.0)) {
                        answers.planWants.formSymmetricDifference([item.0])
                    }
                }
            }
        }
    }

    private var workoutsScreen: some View {
        QuestionScreen(header: header(), headline: "Pick up to 3\n**workouts** *you*'d love", continueEnabled: !answers.workouts.isEmpty, onContinue: next) {
            OptionList {
                ForEach([WorkoutStyle.lifting, .calisthenics, .boxing, .running, .walking], id: \.self) { workoutTile($0) }
            }
        }
    }

    private func workoutTile(_ style: WorkoutStyle) -> some View {
        OptionRow(title: style.title, image: style == .sports ? "w_boxing" : "w_\(style.rawValue)", selected: answers.workouts.contains(style)) {
            if answers.workouts.contains(style) {
                answers.workouts.remove(style)
            } else if answers.workouts.count < 3 {
                answers.workouts.insert(style)
            } else {
                UINotificationFeedbackGenerator().notificationOccurred(.warning)
            }
        }
    }

    private var focusScreen: some View {
        QuestionScreen(header: header(), headline: "Which **area** do *you*\nwant to focus on?", continueEnabled: !answers.focus.isEmpty, onContinue: next) {
            let imgs: [FocusArea: String] = [.shoulders: "focus_shoulders", .chest: "focus_chest", .abs: "focus_abs", .legs: "focus_legs"]
            LazyVGrid(columns: twoColumns, spacing: 10) {
                ForEach([FocusArea.shoulders, .chest, .abs, .legs], id: \.self) { area in
                    PhotoTile(title: area.title, image: imgs[area] ?? "focus_\(area.rawValue)", height: 190, selected: answers.focus.contains(area)) {
                        answers.focus.formSymmetricDifference([area])
                    }
                }
            }
            .padding(.horizontal, 14)
            PhotoTile(title: FocusArea.arms.title, image: "focus_arms", height: 150, selected: answers.focus.contains(.arms)) {
                answers.focus.formSymmetricDifference([.arms])
            }
            .padding(.horizontal, 14)
            .padding(.top, 10)
        }
    }

    private var bodyScreen: some View {
        QuestionScreen(header: header(), headline: "What's *your*\n**body** type?", continueEnabled: answers.bodyType != nil, onContinue: next) {
            let items: [(String, String, String)] = [
                ("Ectomorph", "body_ecto", "figure.stand"), ("Mesomorph", "body_meso", "figure.strengthtraining.traditional"),
                ("Endomorph", "body_endo", "figure.stand"), ("Skinny-fat", "body_skinnyfat", "figure.walk"),
                ("Athletic", "body_athletic", "figure.run"),
            ]
            VStack(spacing: 12) {
                ForEach(items, id: \.0) { item in
                    CutoutOptionCard(title: item.0, image: item.1, symbol: item.2, height: 190, imageInset: 14,
                                     selected: answers.bodyType == item.0) {
                        answers.bodyType = item.0
                    }
                }
            }
            .padding(.horizontal, 20)
            .padding(.top, 20)
        }
    }

    private var currentScreen: some View {
        QuestionScreen(header: header(), headline: "What's *your* **current** physique?", continueEnabled: answers.currentBody != nil, onContinue: next) {
            let items: [(String, String, String)] = [
                ("Skinny", "current_skinny", "Light frame, little muscle"),
                ("Average", "current_average", "Some shape, not much definition"),
                ("Fit", "current_fit", "Already train, want to level up"),
                ("Heavy", "current_heavy", "A lot of extra weight to lose"),
                ("Other", "", "Something else"),
            ]
            OptionList {
                ForEach(items, id: \.0) { item in
                    OptionRow(title: item.0, image: item.1, selected: answers.currentBody == item.0) { answers.currentBody = item.0 }
                }
            }
        }
    }

    private var dreamScreen: some View {
        QuestionScreen(header: header(), headline: "What's *your* **dream** body?", continueEnabled: answers.dreamBody != nil, onContinue: next) {
            let items: [(String, String, String)] = [
                ("Lean", "dream_lean", "Slim and defined, low body fat"),
                ("Skinny strong", "dream_skinnystrong", "Slim, defined and surprisingly strong"),
                ("Aesthetic", "dream_aesthetic", "V-taper: wide shoulders, small waist"),
                ("Shredded", "dream_shredded", "Every muscle visible, abs and veins"),
                ("Big", "dream_big", "Bigger, fuller and strong everywhere"),
            ]
            OptionList {
                ForEach(items, id: \.0) { item in
                    OptionRow(title: item.0, image: item.1, selected: answers.dreamBody == item.0) { answers.dreamBody = item.0 }
                }
            }
        }
    }

    private var energyScreen: some View {
        let level = Binding<Int>(
            get: { Int(answers.energy ?? "") ?? 5 },
            set: { answers.energy = String($0) }
        )
        return VStack(spacing: 0) {
            header()
            Headline("How's *your* **energy**\nduring the day?", size: 31)
                .padding(.horizontal, 28)
                .padding(.top, 22)
            Spacer()
            VStack(spacing: 6) {
                HStack(alignment: .lastTextBaseline, spacing: 6) {
                    Text("\(level.wrappedValue)").font(.serif(84))
                        .contentTransition(.numericText(value: Double(level.wrappedValue)))
                    Text("/ 10").font(.serif(26, italic: true)).foregroundStyle(Theme.muted)
                }
                .foregroundStyle(Theme.ink)
            }
            .animation(.snappy, value: level.wrappedValue)
            RulerPicker(value: level, range: 1...10, tickSpacing: 34)
                .padding(.top, 40)
            HStack {
                Text("DRAINED").font(.system(size: 10, weight: .semibold)).tracking(2)
                Spacer()
                Text("ENERGIZED").font(.system(size: 10, weight: .semibold)).tracking(2)
            }
            .foregroundStyle(Theme.muted)
            .padding(.horizontal, 32).padding(.top, 10)
            Spacer()
            Spacer()
            ContinueBar(enabled: true) {
                if answers.energy == nil { answers.energy = "5" }
                next()
            }
        }
    }

    // MARK: Habits

    private var sleepScreen: some View {
        let hours = answers.sleep.flatMap { Double($0.replacingOccurrences(of: " hours", with: "")) }
        func label(_ h: Double) -> String { h.truncatingRemainder(dividingBy: 1) == 0 ? String(Int(h)) : String(format: "%.1f", h) }
        return VStack(spacing: 0) {
            header()
            Headline("How much do\n*you* **sleep?**", size: 31)
                .frame(maxWidth: .infinity)
                .multilineTextAlignment(.center)
                .padding(.top, 22)
            Spacer(minLength: 0)
            SleepSlider(hours: hours) { h in
                let str = "\(label(h)) hours"
                if answers.sleep != str { Haptics.select(); answers.sleep = str }
            }
            .padding(.horizontal, 28)
            VStack(spacing: 4) {
                if let hours {
                    HStack(alignment: .lastTextBaseline, spacing: 6) {
                        Text(label(hours)).font(.serif(44))
                        Text("hours").font(.serif(20, italic: true))
                    }
                    .foregroundStyle(Theme.ink)
                    .contentTransition(.numericText())
                }
            }
            .frame(height: 64)
            .padding(.top, 18)
            Spacer(minLength: 0)
            Spacer(minLength: 0)
        }
        .background {
            ZStack {
                PhotoView(name: "sleep_couch", fallback: "sleep_hero")
                LinearGradient(colors: [Theme.canvas.opacity(0.75), .clear, Theme.canvas.opacity(0.35)], startPoint: .top, endPoint: .bottom)
            }
            .ignoresSafeArea()
        }
        .overlay(alignment: .bottom) {
            ContinueBar(enabled: answers.sleep != nil, action: next)
        }
    }

    private var dietScreen: some View {
        QuestionScreen(header: header(), headline: "Do *you* follow a\nspecific **diet?**", continueEnabled: answers.diet != nil, onContinue: next) {
            let items: [(String, String, String)] = [
                ("Classic", "diet_classic", "meal_chicken_rice"), ("High-protein", "diet_highprotein", "meal_steak_eggs"),
                ("Vegetarian", "diet_veg", "meal_egg_wrap"), ("Pescatarian", "diet_pescatarian", "meal_salmon_greens"), ("Other", "", ""),
            ]
            OptionList {
                ForEach(items, id: \.0) { item in
                    OptionRow(title: item.0, image: item.1.isEmpty ? nil : item.1, fallback: item.2.isEmpty ? nil : item.2, symbol: item.1.isEmpty ? "ellipsis" : nil,
                              selected: answers.diet == item.0) {
                        answers.diet = item.0
                    }
                }
            }
        }
    }

    // MARK: Your profile

    private var nameScreen: some View {
        VStack(spacing: 0) {
            header()
            Headline("What should we\n**call** *you*?", size: 31)
                .padding(.top, 22)
            TextField("", text: $answers.name, prompt: Text("Your first name").foregroundStyle(Theme.muted.opacity(0.6)))
                .font(.serif(30, italic: true))
                .multilineTextAlignment(.center)
                .textInputAutocapitalization(.words)
                .autocorrectionDisabled()
                .submitLabel(.continue)
                .onSubmit { if !trimmedName.isEmpty { next() } }
                .padding(.vertical, 18)
                .padding(.horizontal, 24)
                .cardStyle(radius: 22)
                .padding(.horizontal, 30)
                .padding(.top, 50)
            Spacer()
            ContinueBar(enabled: !trimmedName.isEmpty) {
                answers.name = trimmedName
                next()
            }
        }
    }

    private var trimmedName: String { answers.name.trimmingCharacters(in: .whitespaces) }

    private var ageScreen: some View {
        VStack(spacing: 0) {
            header()
            Headline("How **old**\nare *you*?", size: 31)
                .padding(.top, 22)
            Spacer()
            Text("\(answers.age) years")
                .font(.system(size: 26, weight: .semibold))
                .foregroundStyle(Theme.ink)
                .contentTransition(.numericText())
                .padding(.horizontal, 22).padding(.vertical, 12)
                .background(RoundedRectangle(cornerRadius: 18, style: .continuous).fill(Theme.card))
                .shadow(color: .black.opacity(0.06), radius: 10, y: 3)
                .animation(.snappy, value: answers.age)
            VerticalRulerPicker(value: $answers.age, range: 9...100)
                .padding(.top, 22)
            Spacer()
            Spacer().frame(height: 80)
        }
        .overlay(alignment: .bottom) { ContinueBar(enabled: true, action: next) }
    }

    private var heightScreen: some View {
        VStack(spacing: 0) {
            header()
            Headline("How **tall**\nare *you*?", size: 31)
                .padding(.top, 22)
            Spacer()
            Text(heightLabel)
                .font(.system(size: 26, weight: .semibold))
                .foregroundStyle(Theme.ink)
                .contentTransition(.numericText())
                .padding(.horizontal, 22).padding(.vertical, 12)
                .background(RoundedRectangle(cornerRadius: 18, style: .continuous).fill(Theme.card))
                .shadow(color: .black.opacity(0.06), radius: 10, y: 3)
                .animation(.snappy, value: answers.heightCm)
            RulerPicker(value: $answers.heightCm, range: 140...220)
                .padding(.top, 22)
            UnitToggle(left: "cm", right: "ft", rightSelected: $answers.usesImperialHeight)
                .padding(.top, 14)
            Spacer()
            Spacer().frame(height: 80)
        }
        .background(alignment: .bottomTrailing) {
            CutoutView(name: "tall_man", fallback: nil)
                .frame(width: 200, height: 300)
                .offset(x: 30)
                .ignoresSafeArea()
        }
        .overlay(alignment: .bottom) {
            ContinueBar(enabled: true, action: next)
        }
    }

    private var heightLabel: String {
        if answers.usesImperialHeight {
            let inches = Int((Double(answers.heightCm) / 2.54).rounded())
            return "\(inches / 12) ft \(inches % 12) in"
        }
        return "\(answers.heightCm) cm"
    }

    private func weightScreen(current: Bool) -> some View {
        let kg = current ? answers.weightKg : answers.goalWeightKg
        let binding = current ? $answers.weightKg : $answers.goalWeightKg
        return VStack(spacing: 0) {
            header()
            Headline(current ? "What's *your*\ncurrent **weight?**" : "What's *your*\ngoal **weight?**", size: 31)
                .padding(.top, 22)
            Spacer()
            Text(answers.usesImperialWeight ? "\(Int((Double(kg) * 2.20462).rounded())) lbs" : "\(kg) kg")
                .font(.system(size: 26, weight: .semibold))
                .foregroundStyle(Theme.ink)
                .contentTransition(.numericText())
                .padding(.horizontal, 22).padding(.vertical, 12)
                .background(RoundedRectangle(cornerRadius: 18, style: .continuous).fill(Theme.card))
                .shadow(color: .black.opacity(0.06), radius: 10, y: 3)
                .animation(.snappy, value: kg)
            RulerPicker(value: binding, range: 45...160)
                .padding(.top, 22)
            UnitToggle(left: "kg", right: "lbs", rightSelected: $answers.usesImperialWeight)
                .padding(.top, 14)
            Spacer()
            Spacer().frame(height: 80)
            ContinueBar(enabled: true, action: next)
        }
    }

    // MARK: Your plan

    private var speedScreen: some View {
        ZStack {
            PhotoView(name: "fast_gym").ignoresSafeArea()
            Color.black.opacity(0.3).ignoresSafeArea()
            VStack(spacing: 0) {
                header(dark: true)
                Headline("How fast do *you*\nwant **results?**", size: 31, color: .white)
                    .padding(.top, 22)
                Spacer()
                Text(paceLabel)
                    .font(.serif(34, italic: true))
                    .foregroundStyle(.white)
                    .contentTransition(.opacity)
                    .animation(.easeInOut, value: paceLabel)
                TickSlider(value: $answers.pace)
                    .padding(.horizontal, 50)
                    .padding(.top, 12)
                HStack {
                    Text("SLOWER"); Spacer(); Text("FASTER")
                }
                .font(.system(size: 10, weight: .semibold))
                .tracking(1.5)
                .foregroundStyle(.white.opacity(0.7))
                .padding(.horizontal, 54)
                .padding(.top, 6)
                Spacer()
                Spacer().frame(height: 90)
                ContinueBar(enabled: true, action: next)
            }
        }
    }

    private var paceLabel: String {
        switch answers.pace {
        case ..<0.25: "Gently"
        case ..<0.6: "Steadily"
        case ..<0.85: "Quickly"
        default: "All in"
        }
    }

    private var specialScreen: some View {
        QuestionScreen(header: header(), headline: "Getting ready for\nsomething *special?*", continueEnabled: answers.special != nil, onContinue: next) {
            LazyVGrid(columns: twoColumns, spacing: 10) {
                specialTile("A trip", "sp_trip", 190)
                specialTile("Beach vacation", "sp_beach", 190)
                specialTile("A wedding", "sp_wedding", 190)
                specialTile("A night out", "sp_party", 190)
            }
            .padding(.horizontal, 14)
        }
    }

    private func specialTile(_ title: String, _ image: String, _ height: CGFloat) -> some View {
        PhotoTile(title: title, image: image, height: height, selected: answers.special == title) {
            answers.special = title
        }
    }

    private var twoColumns: [GridItem] {
        [GridItem(.flexible(), spacing: 14), GridItem(.flexible(), spacing: 14)]
    }
}

/// The focus body: black-and-white figure with glowing selected zones and checkbox labels around it.
private struct FocusBody: View {
    @Binding var selected: Set<FocusArea>

    private let zones: [(FocusArea, CGPoint, CGPoint)] = [
        // area, glow position, label position (unit space)
        (.shoulders, CGPoint(x: 0.36, y: 0.24), CGPoint(x: 0.17, y: 0.18)),
        (.chest, CGPoint(x: 0.5, y: 0.3), CGPoint(x: 0.84, y: 0.24)),
        (.arms, CGPoint(x: 0.3, y: 0.4), CGPoint(x: 0.14, y: 0.40)),
        (.abs, CGPoint(x: 0.5, y: 0.45), CGPoint(x: 0.86, y: 0.44)),
        (.back, CGPoint(x: 0.62, y: 0.3), CGPoint(x: 0.86, y: 0.64)),
        (.legs, CGPoint(x: 0.47, y: 0.72), CGPoint(x: 0.15, y: 0.70)),
    ]

    var body: some View {
        GeometryReader { geo in
            let w = geo.size.width, h = geo.size.height
            ZStack {
                CutoutView(name: "focus_body", fallback: "mood_kitchen", grayscale: true, fallbackRadius: 30)
                    .frame(width: w * 0.62, height: h * 0.98)
                    .position(x: w * 0.5, y: h * 0.5)
                ForEach(zones, id: \.0) { zone in
                    let on = selected.contains(zone.0)
                    Circle()
                        .fill(RadialGradient(colors: [Theme.glow.opacity(0.75), Theme.glow.opacity(0)], center: .center, startRadius: 0, endRadius: 46))
                        .frame(width: 92, height: 92)
                        .blendMode(.multiply)
                        .position(x: w * zone.1.x, y: h * zone.1.y)
                        .opacity(on ? 1 : 0)
                        .scaleEffect(on ? 1 : 0.4)
                        .allowsHitTesting(false)
                    Button {
                        Haptics.select()
                        selected.formSymmetricDifference([zone.0])
                    } label: {
                        HStack(spacing: 8) {
                            CheckCircle(checked: on, size: 24)
                            Text(zone.0.title)
                                .font(.system(size: 14, weight: .medium))
                                .foregroundStyle(Theme.ink)
                        }
                        .padding(.horizontal, 8).padding(.vertical, 6)
                        .background(Capsule().fill(Theme.card.opacity(0.92)))
                    }
                    .buttonStyle(PressableStyle())
                    .position(x: w * zone.2.x, y: h * zone.2.y)
                }
            }
            .animation(.spring(duration: 0.4), value: selected)
        }
        .frame(height: 470)
    }
}

/// White tick slider used on the dark "how fast" screen.
private struct TickSlider: View {
    @Binding var value: Double
    private let ticks = 25

    var body: some View {
        GeometryReader { geo in
            let w = geo.size.width
            HStack(alignment: .bottom, spacing: 0) {
                ForEach(0..<ticks, id: \.self) { i in
                    let t = Double(i) / Double(ticks - 1)
                    let distance = abs(t - value)
                    Capsule()
                        .fill(.white.opacity(distance < 0.03 ? 1 : 0.6))
                        .frame(width: distance < 0.03 ? 2.5 : 1.3, height: 14 + max(0, 30 * (1 - distance * 4)))
                        .frame(maxWidth: .infinity)
                }
            }
            .frame(height: 50, alignment: .bottom)
            .contentShape(Rectangle())
            .gesture(DragGesture(minimumDistance: 0).onChanged { g in
                let new = min(1, max(0, g.location.x / w))
                let stepped = (new * Double(ticks - 1)).rounded() / Double(ticks - 1)
                if stepped != value { Haptics.select() }
                value = stepped
            })
            .animation(.spring(duration: 0.25), value: value)
        }
        .frame(height: 50)
    }
}

/// Thick pill slider for the sleep screen with a vibrant bouncing silver-gray glow that intensifies toward the right.
private struct SleepSlider: View {
    let hours: Double?
    let onChange: (Double) -> Void
    @State private var dragging = false

    private var frac: Double {
        guard let hours else { return 0 }
        return max(0, min(1, (hours - 4) / 6))
    }

    var body: some View {
        TimelineView(.animation(minimumInterval: 1.0 / 60.0)) { ctx in
            let t = ctx.date.timeIntervalSinceReferenceDate
            let intensity = frac
            let speed = 2.2 + intensity * 3.4
            let bounce = (sin(t * speed) + 1) / 2
            let pulse = (sin(t * (speed * 1.45) + 1.1) + 1) / 2
            let flow = (t * (0.55 + intensity * 0.95)).truncatingRemainder(dividingBy: 1)
            let sweepX = -0.45 + flow * 1.9

            GeometryReader { geo in
                let w = geo.size.width
                let trackH: CGFloat = 24
                let thumbD: CGFloat = 34
                let fillW = max(trackH, w * intensity)

                ZStack(alignment: .leading) {
                    Capsule()
                        .fill(Color.white.opacity(0.16))
                        .overlay(Capsule().stroke(Color.white.opacity(0.22), lineWidth: 1))
                        .frame(height: trackH)

                    Capsule()
                        .fill(
                            LinearGradient(
                                stops: [
                                    .init(color: Color(white: 0.96), location: 0),
                                    .init(color: Color(white: 0.56 + 0.28 * intensity * bounce), location: 0.55),
                                    .init(color: Color(white: 0.34 + 0.52 * intensity * (0.45 + 0.55 * pulse)), location: 1)
                                ],
                                startPoint: .bottomLeading,
                                endPoint: .topTrailing
                            )
                        )
                        .overlay {
                            Capsule()
                                .fill(
                                    LinearGradient(
                                        colors: [
                                            .clear,
                                            Color.white.opacity(0.22 + 0.58 * intensity * (0.6 + 0.4 * bounce)),
                                            .clear
                                        ],
                                        startPoint: UnitPoint(x: sweepX, y: 1.0),
                                        endPoint: UnitPoint(x: sweepX + 0.35, y: 0.0)
                                    )
                                )
                                .blendMode(.plusLighter)
                        }
                        .overlay(
                            Capsule()
                                .stroke(Color.white.opacity(0.25 + 0.45 * intensity * pulse), lineWidth: 1)
                        )
                        .frame(width: fillW, height: trackH)
                        .scaleEffect(y: 1 + (dragging ? 0.08 : 0) + 0.06 * intensity * bounce, anchor: .center)
                        .shadow(
                            color: Color(white: 0.72 + 0.28 * bounce).opacity(0.18 + 0.62 * intensity),
                            radius: 6 + 16 * intensity * (0.65 + 0.35 * bounce)
                        )

                    Circle()
                        .fill(
                            RadialGradient(
                                colors: [Color.white, Color(white: 0.86 - 0.14 * intensity * (1 - bounce))],
                                center: .topLeading,
                                startRadius: 2,
                                endRadius: thumbD
                            )
                        )
                        .overlay(Circle().stroke(Color.white.opacity(0.85), lineWidth: 1.5))
                        .frame(width: thumbD, height: thumbD)
                        .scaleEffect(dragging ? 1.12 : (1 + 0.05 * intensity * bounce))
                        .shadow(color: .black.opacity(0.35), radius: 6, y: 2)
                        .shadow(color: Color.white.opacity(0.2 + 0.55 * intensity * pulse), radius: 8 + 8 * intensity)
                        .offset(x: max(0, min(w - thumbD, w * intensity - thumbD / 2)))
                        .opacity(hours == nil ? 0.55 : 1)
                }
                .frame(height: 44)
                .contentShape(Rectangle())
                .gesture(
                    DragGesture(minimumDistance: 0)
                        .onChanged { v in
                            if !dragging { dragging = true }
                            let f = max(0, min(1, v.location.x / w))
                            let h = 4 + (f * 6 * 2).rounded() / 2
                            onChange(h)
                        }
                        .onEnded { _ in
                            dragging = false
                        }
                )
            }
            .frame(height: 44)
            .animation(.spring(response: 0.34, dampingFraction: 0.55), value: hours)
            .animation(.spring(response: 0.28, dampingFraction: 0.52), value: dragging)
        }
    }
}
