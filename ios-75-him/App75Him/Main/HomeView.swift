import SwiftUI

private let streakGreen = Color(red: 0.36, green: 0.78, blue: 0.45)
private let streakYellow = Color(red: 0.96, green: 0.78, blue: 0.25)
private let streakRed = Color(red: 0.88, green: 0.32, blue: 0.30)

/// 75 ticks, one per day. Past days are colored by how the day went, today is the tall white one.
private struct DayTicks: View {
    @Environment(AppStore.self) private var store

    private func tint(_ index: Int) -> Color {
        let cal = Calendar.current
        let start = cal.startOfDay(for: store.data.startDate)
        guard let date = cal.date(byAdding: .day, value: index, to: start) else { return .white.opacity(0.14) }
        let today = cal.startOfDay(for: .now)
        if date > today { return .white.opacity(0.14) }
        if date == today { return .white }
        let total = max(store.data.tasks.count, 1)
        let done = store.data.days[AppStore.key(for: date)]?.completed.count ?? 0
        if done >= total { return streakGreen }
        if done > 0 { return streakYellow }
        return streakRed
    }

    var body: some View {
        let day = store.dayNumber
        GeometryReader { geo in
            let w = geo.size.width
            let step = w / 75
            ZStack(alignment: .bottomLeading) {
                HStack(alignment: .bottom, spacing: 0) {
                    ForEach(0..<75, id: \.self) { i in
                        let isToday = i == day - 1
                        let major = i % 5 == 0
                        Capsule().fill(tint(i))
                            .frame(width: isToday ? 2.5 : 1.5, height: isToday ? 56 : (major ? 34 : 24))
                            .frame(width: step)
                    }
                }
                .frame(height: 56, alignment: .bottom)
            }
            .frame(maxHeight: .infinity, alignment: .bottom)
        }
        .frame(height: 60)
    }
}

private struct WeekRow: View {
    @Environment(AppStore.self) private var store
    @State private var page = 0

    private func weekView(_ offset: Int) -> some View {
        let cal = Calendar.current
        let today = cal.startOfDay(for: .now)
        let start = cal.startOfDay(for: store.data.startDate)
        let thisWeek = cal.dateInterval(of: .weekOfYear, for: today)?.start ?? today
        let weekStart = cal.date(byAdding: .weekOfYear, value: offset, to: thisWeek) ?? thisWeek
        let total = max(store.data.tasks.count, 1)
        return HStack(spacing: 0) {
            ForEach(0..<7, id: \.self) { i in
                let d = cal.date(byAdding: .day, value: i, to: weekStart) ?? today
                let done = store.data.days[AppStore.key(for: d)]?.completed.count ?? 0
                let c: Color = d < start || d > today ? .white.opacity(0.08)
                    : done >= total ? streakGreen : done > 0 ? streakYellow : (d == today ? .white.opacity(0.08) : streakRed)
                VStack(spacing: 8) {
                    Text(d.formatted(.dateTime.weekday(.narrow))).font(.serif(11)).foregroundStyle(d == today ? Theme.ink : Theme.muted)
                    Circle().fill(c).frame(width: 24, height: 24)
                        .overlay(Circle().stroke(Theme.ink.opacity(d == today ? 0.9 : 0), lineWidth: 1.5).padding(-3))
                    Text(d.formatted(.dateTime.day())).font(.serif(11)).foregroundStyle(Theme.muted)
                }
                .frame(maxWidth: .infinity)
            }
        }
    }

    var body: some View {
        TabView(selection: $page) {
            ForEach(-12...12, id: \.self) { w in
                weekView(w).tag(w)
            }
        }
        .tabViewStyle(.page(indexDisplayMode: .never))
        .frame(height: 70)
    }
}

struct HomeView: View {
    @Environment(AppStore.self) private var store
    @State private var editing = false
    @State private var showAdd = false
    @State private var newTask = ""
    @State private var showFood = false
    @State private var showScan = false
    @State private var scanBarcode = false
    @State private var showSearch = false

    private var greeting: String {
        let h = Calendar.current.component(.hour, from: .now)
        return h < 12 ? "good morning" : h < 18 ? "good afternoon" : "good evening"
    }

    var body: some View {
        let total = store.data.tasks.count
        let done = store.completedToday
        let left = total - done
        let name = store.data.profile.name.lowercased()
        let day = store.dayNumber
        ScrollView(showsIndicators: false) {
            VStack(alignment: .leading, spacing: 0) {
                HStack {
                    Text("75 him").font(.serif(17, weight: .medium)).foregroundStyle(Theme.ink)
                    Spacer()
                    HStack(spacing: 6) {
                        Image(systemName: "flame.fill").font(.serif(13))
                        Text("\(store.dayStreak)").font(.serif(15, weight: .medium)).contentTransition(.numericText())
                    }
                    .foregroundStyle(.orange)
                    .padding(.horizontal, 16).frame(height: 40)
                }
                .padding(.top, 8)

                Text(Date.now.formatted(.dateTime.weekday(.wide).month(.abbreviated).day()).lowercased().replacingOccurrences(of: ", ", with: " · "))
                    .font(.serif(15)).foregroundStyle(Theme.muted)
                    .padding(.top, 34)

                VStack(alignment: .leading, spacing: 0) {
                    Text("\(greeting), \(name).").foregroundStyle(Theme.ink)
                    Text("you're becoming him.").foregroundStyle(Theme.muted)
                }
                .font(.serif(34, weight: .regular))
                .padding(.top, 8)

                HStack(alignment: .lastTextBaseline, spacing: 10) {
                    Text("\(max(75 - day, 0))")
                        .font(.serif(76, weight: .ultraLight)).foregroundStyle(Theme.ink)
                        .contentTransition(.numericText(value: Double(day)))
                    Text("days to go").font(.serif(17)).foregroundStyle(Theme.muted)
                    Spacer()
                }
                .padding(.top, 34)

                DayTicks().padding(.top, 14)

                HStack {
                    Text("start"); Spacer(); Text("25"); Spacer(); Text("50"); Spacer(); Text("finish")
                }
                .font(.serif(13)).foregroundStyle(Theme.muted)
                .padding(.top, 10)

                WeekRow().padding(.top, 28)

                // Calories
                VStack(alignment: .leading, spacing: 14) {
                    HStack {
                        Text("today's fuel").font(.serif(20)).foregroundStyle(Theme.ink)
                        Spacer()
                    }
                    Button { Haptics.select(); showFood = true } label: {
                        CalorieSummary(compact: true).contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                }
                .padding(.top, 30)
                .zIndex(10)

                // Lock-in card
                VStack(alignment: .leading, spacing: 0) {
                    HStack {
                        Text("today's lock-in").font(.serif(20)).foregroundStyle(Theme.ink)
                        Spacer()
                        if editing {
                            Button { withAnimation(.spring(duration: 0.3)) { editing = false } } label: {
                                Text("done").font(.serif(14, weight: .medium)).foregroundStyle(Theme.ink)
                            }
                        } else {
                            Text(left <= 0 && total > 0 ? "all done" : "\(left) left")
                                .font(.serif(15)).foregroundStyle(Theme.muted)
                                .contentTransition(.numericText())
                        }
                    }
                    HStack(spacing: 6) {
                        ForEach(0..<max(total, 1), id: \.self) { i in
                            Capsule().fill(i < done ? streakGreen : Color.white.opacity(0.12)).frame(height: 4)
                        }
                    }
                    .padding(.top, 14)
                    .animation(.spring(duration: 0.4), value: done)

                    VStack(spacing: 0) {
                        ForEach(store.data.tasks) { task in
                            HabitRow(task: task, editing: editing)
                        }
                        if editing {
                            Button { showAdd = true } label: {
                                HStack(spacing: 8) { Image(systemName: "plus"); Text("add a habit") }
                                    .font(.serif(15)).foregroundStyle(Theme.muted)
                                    .frame(maxWidth: .infinity, alignment: .leading).frame(height: 52)
                            }
                            .buttonStyle(PressableStyle())
                        }
                    }
                    .padding(.top, 10)

                    if !editing {
                        Button { withAnimation(.spring(duration: 0.3)) { editing = true } } label: {
                            Text("edit habits").font(.serif(13)).foregroundStyle(Theme.muted.opacity(0.8))
                                .frame(maxWidth: .infinity).padding(.top, 10)
                        }
                    }
                }
                .padding(.vertical, 8)
                .padding(.top, 24)
                .padding(.bottom, 30)
            }
            .padding(.horizontal, 20)
        }
        .background(
            ZStack {
                Theme.canvas
                VStack(spacing: 0) {
                    Image("home_runner").resizable().scaledToFill()
                        .frame(height: 460).clipped()
                        .opacity(0.7)
                        .mask(LinearGradient(colors: [.black, .black.opacity(0.6), .clear], startPoint: .top, endPoint: .bottom))
                    Spacer()
                }
                RadialGradient(colors: [streakGreen.opacity(0.14), .clear], center: .topTrailing, startRadius: 0, endRadius: 380)
            }
            .ignoresSafeArea()
        )
        .overlay(alignment: .bottomTrailing) {
            FuelPlus(onScan: { scanBarcode = false; showScan = true },
                     onBarcode: { scanBarcode = true; showScan = true },
                     onSearch: { showSearch = true })
                .padding(.trailing, 22).padding(.bottom, 24)
        }
        .sheet(isPresented: $showFood) { FoodLogView().presentationDetents([.large]).presentationDragIndicator(.visible) }
        .fullScreenCover(isPresented: $showScan) { FoodScanView(startBarcode: scanBarcode) }
        .sheet(isPresented: $showSearch) { FoodSearchView().presentationDetents([.large]).presentationDragIndicator(.visible) }
        .sensoryFeedback(.success, trigger: total > 0 && done == total) { _, new in new }
        .alert("New habit", isPresented: $showAdd) {
            TextField("e.g. 10 minutes of cold exposure", text: $newTask)
            Button("Add") {
                let t = newTask.trimmingCharacters(in: .whitespaces)
                if !t.isEmpty { withAnimation { store.data.tasks.append(ChallengeTask(title: t, emoji: "✅")) } }
                newTask = ""
            }
            Button("Cancel", role: .cancel) { newTask = "" }
        }
    }
}

private struct HabitRow: View {
    let task: ChallengeTask
    let editing: Bool
    @Environment(AppStore.self) private var store
    @State private var renaming = false
    @State private var draft = ""

    private var isWorkoutTask: Bool { task.title.lowercased().contains("workout") }

    var body: some View {
        let done = store.isDone(task)
        let streak = store.streak(for: task)
        Button {
            if editing { draft = task.title; renaming = true; return }
            if isWorkoutTask && !done { Haptics.tap(); store.requestedTab = 1; return }
            done ? Haptics.tap() : Haptics.success()
            withAnimation(.spring(duration: 0.3, bounce: 0.35)) { store.toggle(task) }
        } label: {
            HStack(spacing: 14) {
                if editing {
                    Image(systemName: "pencil").font(.serif(14)).foregroundStyle(Theme.muted).frame(width: 24)
                } else {
                    CheckCircle(checked: done, size: 24)
                }
                Text(task.title)
                    .font(.serif(16))
                    .foregroundStyle(done && !editing ? Theme.ink.opacity(0.5) : Theme.ink)
                    .strikethrough(done && !editing, color: Theme.ink.opacity(0.4))
                    .underline(isWorkoutTask && !done && !editing, color: Theme.ink.opacity(0.6))
                    .lineLimit(1).minimumScaleFactor(0.8)
                Spacer(minLength: 8)
                if editing {
                    Button(role: .destructive) {
                        withAnimation { store.data.tasks.removeAll { $0.id == task.id } }
                    } label: {
                        Image(systemName: "minus.circle.fill").font(.serif(22)).foregroundStyle(.red.opacity(0.85))
                    }
                    .buttonStyle(PressableStyle())
                } else if streak > 0 {
                    HStack(spacing: 3) {
                        Image(systemName: "flame.fill").font(.serif(11)).foregroundStyle(.orange)
                        Text("\(streak)").font(.serif(13)).foregroundStyle(Theme.muted)
                            .contentTransition(.numericText())
                    }
                }
            }
            .frame(height: 54)
            .frame(maxWidth: .infinity)
            .contentShape(Rectangle())
        }
        .buttonStyle(PressableStyle())
        .alert("Rename habit", isPresented: $renaming) {
            TextField("Habit", text: $draft)
            Button("Save") {
                let t = draft.trimmingCharacters(in: .whitespaces)
                if let i = store.data.tasks.firstIndex(where: { $0.id == task.id }), !t.isEmpty { store.data.tasks[i].title = t }
            }
            Button("Cancel", role: .cancel) {}
        }
    }
}


/// Shared dark backdrop with a soft green glow, matching Home.
struct VibeBackdrop: View {
    var body: some View {
        ZStack {
            Theme.canvas
            RadialGradient(colors: [Color(red: 0.36, green: 0.78, blue: 0.45).opacity(0.12), .clear],
                           center: .topTrailing, startRadius: 0, endRadius: 380)
        }
        .ignoresSafeArea()
    }
}


/// Cal AI style plus: tap it and scan / barcode / search fan out toward it.
private struct FuelPlus: View {
    var onScan: () -> Void
    var onBarcode: () -> Void
    var onSearch: () -> Void
    @State private var open = false

    private let options: [(icon: String, label: String, dx: CGFloat, dy: CGFloat)] = [
        ("camera.viewfinder", "scan food", -104, 4),
        ("barcode.viewfinder", "barcode", -74, -78),
        ("magnifyingglass", "search", -4, -106),
    ]

    var body: some View {
        ZStack {
            ForEach(Array(options.enumerated()), id: \.offset) { i, o in
                Button {
                    Haptics.tap()
                    withAnimation(.spring(duration: 0.3)) { open = false }
                    [onScan, onBarcode, onSearch][i]()
                } label: {
                    VStack(spacing: 3) {
                        Image(systemName: o.icon).font(.system(size: 22, weight: .medium)).foregroundStyle(Theme.ink)
                            .frame(width: 58, height: 58)
                            .background(Circle().fill(Theme.card))
                            .overlay(Circle().strokeBorder(Theme.hairline, lineWidth: 0.5))
                            .shadow(color: .black.opacity(0.35), radius: 8, y: 3)
                        Text(o.label).font(.system(size: 11, weight: .semibold)).foregroundStyle(Theme.ink)
                    }
                }
                .buttonStyle(PressableStyle())
                .offset(x: open ? o.dx : 0, y: open ? o.dy : 0)
                .scaleEffect(open ? 1 : 0.2)
                .opacity(open ? 1 : 0)
                .allowsHitTesting(open)
                .animation(.spring(duration: 0.38, bounce: 0.3).delay(open ? Double(i) * 0.04 : 0), value: open)
            }
            Button {
                Haptics.select()
                withAnimation(.spring(duration: 0.35, bounce: 0.25)) { open.toggle() }
            } label: {
                Image(systemName: "plus").font(.system(size: 26, weight: .bold)).foregroundStyle(Theme.onInk)
                    .rotationEffect(.degrees(open ? 135 : 0))
                    .frame(width: 64, height: 64).background(Circle().fill(Theme.ink))
                    .shadow(color: .black.opacity(0.3), radius: 8, y: 3)
            }
            .buttonStyle(PressableStyle())
        }
        .frame(width: 64, height: 64)
    }
}
