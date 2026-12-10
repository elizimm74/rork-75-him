import Combine
import SwiftUI

// MARK: - 1. Welcome

struct WelcomeScreen: View {
    var onNext: () -> Void
    @State private var appeared = false
    @State private var page = 0
    @State private var lastTouch = Date.distantPast
    private let timer = Timer.publish(every: 3, on: .main, in: .common).autoconnect()

    var body: some View {
        VStack(spacing: 0) {
            PhoneMockup(page: $page)
                .padding(.horizontal, 34)
                .padding(.top, 74)
                .ignoresSafeArea(edges: .top)
                .mask(
                    LinearGradient(stops: [.init(color: .black, location: 0), .init(color: .black, location: 0.72), .init(color: .clear, location: 1)],
                                   startPoint: .top, endPoint: .bottom)
                )
                .offset(y: appeared ? 0 : 40)
                .opacity(appeared ? 1 : 0)
            VStack(spacing: 0) {
                Headline("**Your 75 days,**", size: 40, alignment: .center)
                Headline("*your best self*", size: 40, alignment: .center)
            }
            .frame(maxWidth: .infinity)
            .padding(.top, -40)
            HStack(spacing: 7) {
                ForEach(0..<4, id: \.self) { i in
                    Capsule().fill(Theme.ink.opacity(i == page ? 0.95 : 0.25))
                        .frame(width: i == page ? 22 : 7, height: 7)
                        .animation(.spring(duration: 0.35), value: page)
                }
            }
            .padding(.top, 20)
            Button("Next") { Haptics.tap(); onNext() }
                .buttonStyle(PrimaryButtonStyle())
                .padding(.top, 16)
                .padding(.bottom, 12)
        }
        .onChange(of: page) { lastTouch = .now }
        .onReceive(timer) { _ in
            guard Date.now.timeIntervalSince(lastTouch) > 3.5 else { return }
            withAnimation(.easeInOut(duration: 0.7)) { page = (page + 1) % 4 }
        }
        .onAppear { withAnimation(.spring(duration: 0.9, bounce: 0.2)) { appeared = true } }
    }
}

private struct PhoneMockup: View {
    @Binding var page: Int

    var body: some View {
        ZStack(alignment: .top) {
            RoundedRectangle(cornerRadius: 48, style: .continuous)
                .fill(Color(white: 0.16))
            RoundedRectangle(cornerRadius: 40, style: .continuous)
                .fill(Theme.canvas)
                .padding(3)
            GeometryReader { geo in
                TabView(selection: $page) {
                    livePage(HomeView()).tag(0)
                    livePage(WorkoutView()).tag(1)
                    livePage(MealsView()).tag(2)
                    livePage(ProfileView()).tag(3)
                }
                .tabViewStyle(.page(indexDisplayMode: .never))
                .frame(width: geo.size.width, height: geo.size.height)
                .ignoresSafeArea()
            }
            .clipShape(RoundedRectangle(cornerRadius: 44, style: .continuous))
            .padding(3)
            HStack {
                Text("9:41").font(.system(size: 12, weight: .semibold))
                Spacer()
                Capsule().fill(Color.black).frame(width: 70, height: 20)
                Spacer()
                Image(systemName: "battery.75percent").font(.system(size: 12))
            }
            .foregroundStyle(Theme.ink)
            .padding(.horizontal, 30).padding(.top, 21)
        }
        .aspectRatio(0.55, contentMode: .fit)
        .shadow(color: .black.opacity(0.35), radius: 24, y: 10)
    }

    private func livePage<V: View>(_ v: V) -> some View {
        GeometryReader { geo in
            let scale = geo.size.width / 390
            v.ignoresSafeArea()
                .padding(.top, 34)
                .frame(width: 390, height: geo.size.height / scale, alignment: .top)
                .scaleEffect(scale, anchor: .topLeading)
                .frame(width: geo.size.width, height: geo.size.height, alignment: .topLeading)
                .clipped()
                .allowsHitTesting(false)
        }
    }

    private func label(_ t: String) -> some View {
        Text(t).font(.system(size: 8, weight: .semibold)).tracking(1.6).foregroundStyle(Theme.muted)
    }

    private var homePage: some View {
        let g = Color(red: 0.36, green: 0.78, blue: 0.45)
        let y = Color(red: 0.96, green: 0.78, blue: 0.25)
        let r = Color(red: 0.88, green: 0.32, blue: 0.30)
        let ticks: [Color] = (0..<75).map { i in i < 6 ? [g, g, y, g, r, g][i] : (i == 6 ? .white : Color.white.opacity(0.14)) }
        return ZStack(alignment: .top) {
            Image("home_runner").resizable().scaledToFill()
                .frame(height: 170).clipped().opacity(0.7)
                .mask(LinearGradient(colors: [.black, .black.opacity(0.6), .clear], startPoint: .top, endPoint: .bottom))
            VStack(alignment: .leading, spacing: 0) {
                HStack {
                    Text("75 him").font(.system(size: 9, weight: .medium))
                    Spacer()
                    HStack(spacing: 3) {
                        Image(systemName: "flame.fill")
                        Text("12")
                    }
                    .font(.system(size: 8, weight: .medium)).foregroundStyle(.orange)
                }
                .foregroundStyle(Theme.ink)
                Text("sunday · dec 7").font(.system(size: 7)).foregroundStyle(Theme.muted).padding(.top, 14)
                VStack(alignment: .leading, spacing: 0) {
                    Text("good morning, alex.").foregroundStyle(Theme.ink)
                    Text("you're becoming him.").foregroundStyle(Theme.muted)
                }
                .font(.system(size: 13)).padding(.top, 3)
                HStack(alignment: .lastTextBaseline, spacing: 4) {
                    Text("63").font(.system(size: 34, weight: .ultraLight)).foregroundStyle(Theme.ink)
                    Text("days to go").font(.system(size: 8)).foregroundStyle(Theme.muted)
                    Spacer()
                    Text("day 12 of 75").font(.system(size: 6)).foregroundStyle(Theme.muted)
                }
                .padding(.top, 12)
                HStack(alignment: .bottom, spacing: 0) {
                    ForEach(0..<75, id: \.self) { i in
                        Capsule().fill(ticks[i])
                            .frame(width: i == 6 ? 1.2 : 0.8, height: i == 6 ? 24 : (i % 5 == 0 ? 15 : 10))
                            .frame(maxWidth: .infinity)
                    }
                }
                .frame(height: 24).padding(.top, 8)
                HStack {
                    Text("start"); Spacer(); Text("25"); Spacer(); Text("50"); Spacer(); Text("finish")
                }
                .font(.system(size: 5)).foregroundStyle(Theme.muted).padding(.top, 4)
                HStack(spacing: 0) {
                    ForEach(Array(zip(["S","M","T","W","T","F","S"], [g, g, y, g, r, g, Color.white.opacity(0.08)]).enumerated()), id: \.offset) { _, p in
                        VStack(spacing: 4) {
                            Text(p.0).font(.system(size: 6)).foregroundStyle(Theme.muted)
                            Circle().fill(p.1).frame(width: 10, height: 10)
                        }
                        .frame(maxWidth: .infinity)
                    }
                }
                .padding(.top, 12)
                HStack(spacing: 0) {
                    ForEach([("flame.fill", "12", "perfect-day streak", Color.orange), ("checkmark.seal.fill", "9", "perfect days", g), ("bolt.fill", "+70", "points today", y)], id: \.2) { t in
                        VStack(alignment: .leading, spacing: 3) {
                            Image(systemName: t.0).font(.system(size: 7)).foregroundStyle(t.3)
                            Text(t.1).font(.system(size: 13, weight: .light)).foregroundStyle(Theme.ink)
                            Text(t.2).font(.system(size: 5)).foregroundStyle(Theme.muted).lineLimit(1).minimumScaleFactor(0.7)
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                    }
                }
                .padding(.top, 12)
                VStack(spacing: 0) {
                    HStack {
                        Text("today's lock-in").font(.system(size: 10)).foregroundStyle(Theme.ink)
                        Spacer()
                        Text("2 left").font(.system(size: 7)).foregroundStyle(Theme.muted)
                    }
                    HStack(spacing: 3) {
                        ForEach(0..<4, id: \.self) { i in
                            Capsule().fill(i < 2 ? g : Color.white.opacity(0.12)).frame(height: 2)
                        }
                    }
                    .padding(.top, 6)
                    ForEach([("Workout 1", true), ("Gallon of water", true), ("Follow your diet", false), ("Read 10 pages", false)], id: \.0) { h in
                        HStack {
                            Text(h.0).font(.system(size: 8)).foregroundStyle(h.1 ? Theme.ink.opacity(0.5) : Theme.ink)
                            Spacer()
                            Image(systemName: h.1 ? "checkmark.circle.fill" : "circle")
                                .font(.system(size: 10)).foregroundStyle(h.1 ? g : Theme.muted)
                        }
                        .padding(.top, 8)
                    }
                }
                .padding(.top, 14)
                Spacer(minLength: 0)
            }
            .fontDesign(.serif)
            .padding(.horizontal, 16).padding(.top, 10)
        }
    }

    private func stat(_ v: String, _ l: String) -> some View {
        VStack(spacing: 1) {
            Text(v).font(.serif(16)).foregroundStyle(Theme.ink)
            Text(l).font(.system(size: 6, weight: .semibold)).tracking(1).foregroundStyle(Theme.muted)
        }.frame(maxWidth: .infinity)
    }

    private var workoutPage: some View {
        VStack(alignment: .leading, spacing: 10) {
            label("DAY 12 OF 75")
            Headline("**Push** *day*", size: 24)
            PhotoView(name: "mood_city").frame(height: 90)
                .overlay(alignment: .bottomLeading) {
                    Text("52 min").font(.system(size: 10, weight: .semibold)).foregroundStyle(.white).padding(10)
                }
                .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
            ForEach([("Bench press", "4 × 8"), ("Incline dumbbell", "3 × 10"), ("Overhead press", "3 × 8"), ("Triceps pushdown", "3 × 12")], id: \.0) { e in
                HStack {
                    VStack(alignment: .leading, spacing: 1) {
                        Text(e.0).font(.system(size: 11, weight: .semibold)).foregroundStyle(Theme.ink)
                        Text(e.1).font(.system(size: 9)).foregroundStyle(Theme.muted)
                    }
                    Spacer()
                }
                .padding(.horizontal, 12).frame(height: 38).cardStyle(radius: 18)
            }
            Text("Start workout").font(.system(size: 11, weight: .semibold)).foregroundStyle(Theme.onInk)
                .frame(maxWidth: .infinity).frame(height: 34).background(Capsule().fill(Theme.ink))
            Spacer(minLength: 0)
        }
        .padding(.horizontal, 16).padding(.top, 10)
    }

    private var mealsPage: some View {
        let meals = [("meal_steak_eggs", "Steak & eggs"), ("meal_protein_oats", "Protein oats"),
                     ("meal_chicken_rice", "Chicken bowl"), ("meal_salmon_greens", "Salmon & greens"),
                     ("meal_steak_rice", "Steak & rice"), ("meal_yogurt_bowl", "Yogurt bowl")]
        return VStack(alignment: .leading, spacing: 10) {
            label("HIGH-PROTEIN")
            Headline("**Meals**", size: 24)
            LazyVGrid(columns: [GridItem(.flexible(), spacing: 8), GridItem(.flexible(), spacing: 8)], spacing: 8) {
                ForEach(meals, id: \.0) { m in
                    PhotoView(name: m.0).frame(height: 96)
                        .overlay(alignment: .bottomLeading) {
                            Text(m.1).font(.system(size: 9, weight: .semibold)).foregroundStyle(.white).shadow(radius: 3).padding(7)
                        }
                        .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                }
            }
            Spacer(minLength: 0)
        }
        .padding(.horizontal, 16).padding(.top, 10)
    }

    private var friendsPage: some View {
        VStack(alignment: .leading, spacing: 10) {
            label("LIVE")
            Headline("*Do it* with **your boys**", size: 22)
            ForEach([("Marcus", "Day 14", "4/5", "21"), ("Dre", "Day 9", "3/5", "9"), ("Jay", "Day 12", "5/5", "12")], id: \.0) { f in
                VStack(alignment: .leading, spacing: 6) {
                    HStack {
                        Text(f.0).font(.serif(14)).foregroundStyle(Theme.ink)
                        Spacer()
                        label(f.1.uppercased())
                    }
                    HStack(spacing: 14) {
                        Text("\(f.3) streak").font(.system(size: 9)).foregroundStyle(Theme.muted)
                        Text("\(f.2) today").font(.system(size: 9)).foregroundStyle(Theme.muted)
                    }
                    ProgressView(value: Double(f.2.prefix(1))! / 5).tint(Theme.ink)
                }
                .padding(12).frame(maxWidth: .infinity, alignment: .leading).cardStyle(radius: 18)
            }
            Spacer(minLength: 0)
        }
        .padding(.horizontal, 16).padding(.top, 10)
    }
}

// MARK: - Social proof avatars

struct JoinedCluster: View {
    var count: Int
    var body: some View {
        VStack(spacing: 8) {
            HStack(spacing: -12) {
                avatar("avatar_1", fallback: "mood_pool")
                avatar("avatar_2", fallback: "sp_trip")
                ZStack {
                    Circle().fill(Theme.card)
                    Text("75").font(.serif(26))
                        .foregroundStyle(Theme.ink)
                }
                .frame(width: 62, height: 62)
                .zIndex(1)
                avatar("avatar_3", fallback: "mood_balcony")
                avatar("avatar_4", fallback: "day_walk")
            }
            Text("+\(count.formatted(.number)) joined")
                .font(.system(size: 14, weight: .semibold))
                .foregroundStyle(.white)
                .contentTransition(.numericText(value: Double(count)))
                .padding(.horizontal, 14).padding(.vertical, 7)
                .background(Capsule().fill(.black.opacity(0.75)))
        }
    }

    private func avatar(_ name: String, fallback: String) -> some View {
        PhotoView(name: name, fallback: fallback)
            .frame(width: 46, height: 46)
            .clipShape(Circle())
            .overlay(Circle().strokeBorder(.white.opacity(0.6), lineWidth: 1))
    }
}

// MARK: - 2. Join

struct JoinScreen: View {
    var onJoin: () -> Void
    @State private var count = 1_050_893
    @State private var reveal = false

    var body: some View {
        ZStack {
            PhotoView(name: "join_hero").ignoresSafeArea()
            LinearGradient(colors: [.black.opacity(0.25), .clear, .black.opacity(0.35)], startPoint: .top, endPoint: .bottom)
                .ignoresSafeArea()
            VStack {
                Spacer()
                VStack(spacing: 0) {
                    Text("1M+ ").font(.serif(40)) + Text("men").font(.serif(40, italic: true))
                    Text("already").font(.serif(40))
                        .opacity(0.45)
                }
                .foregroundStyle(.white)
                .opacity(reveal ? 1 : 0)
                .offset(y: reveal ? 0 : 16)
                Spacer().frame(height: 70)
                Button {
                    Haptics.tap(); onJoin()
                } label: {
                    HStack(spacing: 8) {
                        Text("Join")
                        Image(systemName: "arrow.right").font(.system(size: 13, weight: .semibold))
                    }
                    .font(.system(size: 17, weight: .semibold))
                    .foregroundStyle(.white)
                    .padding(.horizontal, 34)
                    .frame(height: 52)
                    .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
                }
                .buttonStyle(PressableStyle())
                .opacity(reveal ? 1 : 0.4)
                .padding(.bottom, 14)
            }
        }
        .task {
            withAnimation(.easeOut(duration: 1.4).delay(0.3)) { reveal = true }
            while !Task.isCancelled {
                try? await Task.sleep(for: .seconds(Double.random(in: 0.8...1.8)))
                withAnimation(.snappy) { count += Int.random(in: 1...3) }
            }
        }
    }
}

// MARK: - 3. Become "that guy"

struct BecomeScreen: View {
    var onReady: () -> Void
    @State private var appeared = false

    /// Eight different photos, two columns, four rows, edge to edge with no gaps.
    private let photos = ["guy_kitchen", "become_1", "become_2", "guy_laptop", "mood_balcony", "become_3", "guy_jet", "mood_city", "guy_car", "mood_pool"]

    var body: some View {
        ZStack(alignment: .bottom) {
            GeometryReader { geo in
                let w = geo.size.width, h = geo.size.height
                let cw = w / 3, ch = h / 4
                let tw = cw * 1.22, th = ch * 1.22   // oversized so overlaps leave no blank space
                let tilt: [Double] = [-6, 5, -4, 7, -5, 6, -7, 4, 5, -5, 6, -6]
                ZStack {
                    ForEach(0..<12, id: \.self) { i in
                        let row = i / 3, col = i % 3
                        PhotoView(name: photos[i % photos.count])
                            .frame(width: tw, height: th)
                            .clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
                            .shadow(color: .black.opacity(0.5), radius: 10, y: 5)
                            .scaleEffect(appeared ? 1 : 0.5)
                            .rotationEffect(.degrees(appeared ? tilt[i] : 0))
                            .opacity(appeared ? 1 : 0)
                            .position(x: cw * (CGFloat(col) + 0.5), y: ch * (CGFloat(row) + 0.5))
                            .zIndex(Double(i))
                            .animation(.spring(duration: 0.6, bounce: 0.3).delay(Double(i) * 0.06), value: appeared)
                    }
                }
                .frame(width: geo.size.width, height: geo.size.height, alignment: .topLeading)
                .clipped()
            }
            .background(Theme.canvas)
            .ignoresSafeArea()

            LinearGradient(colors: [.clear, Theme.canvas.opacity(0.85), Theme.canvas], startPoint: .top, endPoint: .bottom)
                .frame(height: 330)
                .allowsHitTesting(false)
                .ignoresSafeArea(edges: .bottom)

            VStack(spacing: 18) {
                VStack(spacing: 0) {
                    Headline("**Become**", size: 44, alignment: .center)
                    Headline("\u{201C}*that guy*\u{201D}", size: 44, alignment: .center)
                }
                Button("I'm ready") { Haptics.tap(); onReady() }
                    .buttonStyle(PrimaryButtonStyle())
            }
            .padding(.bottom, 12)
        }
        .onAppear { appeared = true }
    }
}

// MARK: - 20. Creating your plan

struct CreatingPlanScreen: View {
    var onDone: () -> Void
    @State private var percent = 0
    @State private var count = 1_050_898

    var body: some View {
        ZStack {
            PhotoView(name: "creating_bg").ignoresSafeArea()
                .blur(radius: 2)
            Color(red: 0.25, green: 0.2, blue: 0.05).opacity(0.35).ignoresSafeArea()
            VStack {
                Spacer()
                Text("CREATING YOUR PLAN")
                    .font(.system(size: 11, weight: .semibold))
                    .tracking(2.5)
                    .foregroundStyle(.white.opacity(0.85))
                HStack(alignment: .lastTextBaseline, spacing: 2) {
                    Text("\(percent)")
                        .font(.serif(64))
                        .contentTransition(.numericText(value: Double(percent)))
                    Text("%").font(.serif(30, italic: true))
                }
                .foregroundStyle(.white)
                .padding(.bottom, 90)
            }
        }
        .task {
            for p in stride(from: 0, through: 100, by: 1) {
                try? await Task.sleep(for: .milliseconds(p < 70 ? 38 : 70))
                if Task.isCancelled { return }
                withAnimation(.snappy(duration: 0.15)) { percent = p }
                if p % 9 == 0 { withAnimation(.snappy) { count += 1 } }
            }
            Haptics.success()
            try? await Task.sleep(for: .milliseconds(450))
            onDone()
        }
    }
}

// MARK: - 21. Plan ready

struct PlanReadyScreen: View {
    let answers: OnboardingAnswers
    var onGetPlan: () -> Void
    @State private var appeared = false

    var body: some View {
        ZStack {
            GeometryReader { geo in
                Image("ready_cliff").resizable().scaledToFill()
                    .frame(width: geo.size.width, height: geo.size.height).clipped()
            }
            .ignoresSafeArea()
            LinearGradient(colors: [.black.opacity(0.45), .clear, .black.opacity(0.25)], startPoint: .top, endPoint: .bottom)
                .ignoresSafeArea()
            VStack(spacing: 4) {
                Text("\((answers.name.isEmpty ? "YOU" : answers.name).uppercased()), YOUR PLAN")
                    .font(.system(size: 11, weight: .semibold))
                    .tracking(2.5)
                    .foregroundStyle(.white.opacity(0.8))
                Text("is ready")
                    .font(.serif(42, italic: true))
                    .foregroundStyle(.white)
                Spacer()
                VStack(spacing: 6) {
                    Text("You'll reach your goal in")
                        .font(.serif(18, italic: true))
                        .foregroundStyle(Theme.ink)
                    HStack(alignment: .lastTextBaseline, spacing: 6) {
                        Text("\(answers.daysToGoal)").font(.serif(78))
                        Text("days").font(.serif(32, italic: true))
                    }
                    .foregroundStyle(Theme.ink)
                    (Text("Ready by ").font(.system(size: 14))
                     + Text(answers.goalDate.formatted(.dateTime.weekday(.wide).month(.wide).day())).font(.serif(17, weight: .semibold, italic: true)))
                        .foregroundStyle(Theme.ink.opacity(0.8))
                    Button {
                        Haptics.success(); onGetPlan()
                    } label: {
                        HStack(spacing: 8) {
                            Text("Get my plan")
                            Image(systemName: "arrow.right").font(.system(size: 13, weight: .semibold))
                        }
                    }
                    .buttonStyle(PrimaryButtonStyle(fullWidth: true))
                    .padding(.top, 16)
                }
                .padding(22)
                .background(RoundedRectangle(cornerRadius: 34, style: .continuous).fill(Theme.card))
                .padding(.horizontal, 10)
                .offset(y: appeared ? 0 : 340)
            }
            .padding(.top, 20)
            .padding(.bottom, 4)
        }
        .onAppear {
            withAnimation(.spring(duration: 0.9, bounce: 0.2).delay(0.2)) { appeared = true }
        }
    }
}

private struct BalloonField: View {
    var rise: Bool
    private let balloons: [(x: CGFloat, y: CGFloat, size: CGFloat, delay: Double)] = [
        (0.08, 0.50, 70, 0.0), (0.27, 0.40, 48, 0.3), (0.45, 0.47, 38, 0.6), (0.64, 0.38, 74, 0.15),
        (0.80, 0.33, 50, 0.45), (0.90, 0.48, 64, 0.25), (0.55, 0.56, 44, 0.7),
    ]

    var body: some View {
        GeometryReader { geo in
            ForEach(Array(balloons.enumerated()), id: \.offset) { _, b in
                Balloon(size: b.size, delay: b.delay)
                    .position(x: geo.size.width * b.x, y: geo.size.height * b.y + (rise ? 0 : geo.size.height * 0.6))
                    .animation(.spring(duration: 2.2, bounce: 0.15).delay(b.delay), value: rise)
            }
        }
        .allowsHitTesting(false)
    }
}

private struct Balloon: View {
    let size: CGFloat
    let delay: Double
    @State private var bob = false

    var body: some View {
        VStack(spacing: 0) {
            Ellipse()
                .fill(RadialGradient(colors: [.white, Color(white: 0.9), Color(white: 0.78)], center: UnitPoint(x: 0.35, y: 0.3), startRadius: 1, endRadius: size * 0.75))
                .frame(width: size, height: size * 1.18)
                .shadow(color: .black.opacity(0.18), radius: 6, y: 4)
            Triangle().fill(Color(white: 0.82)).frame(width: 6, height: 5)
            StringShape()
                .stroke(.white.opacity(0.9), lineWidth: 0.8)
                .frame(width: 10, height: size * 1.6)
        }
        .offset(y: bob ? -6 : 6)
        .rotationEffect(.degrees(bob ? 2 : -2), anchor: .bottom)
        .onAppear {
            withAnimation(.easeInOut(duration: 2.4).repeatForever(autoreverses: true).delay(delay)) { bob = true }
        }
    }
}

private struct Triangle: Shape {
    func path(in rect: CGRect) -> Path {
        Path { p in
            p.move(to: CGPoint(x: rect.midX, y: rect.minY))
            p.addLine(to: CGPoint(x: rect.maxX, y: rect.maxY))
            p.addLine(to: CGPoint(x: rect.minX, y: rect.maxY))
            p.closeSubpath()
        }
    }
}

private struct StringShape: Shape {
    func path(in rect: CGRect) -> Path {
        Path { p in
            p.move(to: CGPoint(x: rect.midX, y: rect.minY))
            p.addCurve(to: CGPoint(x: rect.midX, y: rect.maxY),
                       control1: CGPoint(x: rect.maxX, y: rect.height * 0.33),
                       control2: CGPoint(x: rect.minX, y: rect.height * 0.66))
        }
    }
}
