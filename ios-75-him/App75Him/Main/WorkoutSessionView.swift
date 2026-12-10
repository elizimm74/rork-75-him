import SwiftUI

/// One exercise at a time: full-bleed photo, big name, tap each set as you finish it.
struct WorkoutSessionView: View {
    let workout: WorkoutDay
    @Environment(AppStore.self) private var store
    @Environment(\.dismiss) private var dismiss
    @State private var startedAt = Date.now
    @State private var index = 0
    @State private var done: [String: Set<Int>] = [:]
    @State private var restEnds: Date?
    @State private var showFinish = false

    private var exercises: [Exercise] { workout.exercises }
    private var current: Exercise { exercises[min(index, exercises.count - 1)] }
    private var totalSets: Int { exercises.reduce(0) { $0 + $1.sets } }
    private var setsDone: Int { done.values.reduce(0) { $0 + $1.count } }
    private var currentDone: Int { done[current.id]?.count ?? 0 }
    private var isLast: Bool { index >= exercises.count - 1 }

    var body: some View {
        ZStack {
            Theme.canvas.ignoresSafeArea()
            VStack(spacing: 0) {
                hero
                details
            }
            .ignoresSafeArea(edges: .top)

            VStack(spacing: 0) {
                topBar
                Spacer()
            }
        }
        .overlay(alignment: .bottom) { bottomBar }
        .confirmationDialog("Finish this workout?", isPresented: $showFinish, titleVisibility: .visible) {
            Button("Save workout") { finish() }
            Button("Keep going", role: .cancel) {}
        }
        .fontDesign(.serif)
    }

    // MARK: Pieces

    private var topBar: some View {
        VStack(spacing: 14) {
            HStack(spacing: 5) {
                ForEach(0..<exercises.count, id: \.self) { i in
                    let ex = exercises[i]
                    let complete = (done[ex.id]?.count ?? 0) >= ex.sets
                    Capsule()
                        .fill(i == index ? Color.white : (complete ? Color.white.opacity(0.75) : Color.white.opacity(0.25)))
                        .frame(height: 3)
                }
            }
            HStack {
                TimelineView(.periodic(from: startedAt, by: 1)) { ctx in
                    Text(elapsed(ctx.date))
                        .font(.serif(15, weight: .medium).monospacedDigit())
                        .foregroundStyle(.white)
                }
                Spacer()
                Button { Haptics.tap(); dismiss() } label: {
                    Image(systemName: "xmark").font(.serif(15, weight: .medium))
                        .foregroundStyle(.white).frame(width: 36, height: 36)
                        .background(Circle().fill(.black.opacity(0.35)))
                }
                .buttonStyle(PressableStyle())
            }
        }
        .padding(.horizontal, 20).padding(.top, 58)
    }

    private var hero: some View {
        GeometryReader { geo in
            PhotoView(name: current.image)
                .frame(width: geo.size.width, height: geo.size.height).clipped()
                .id(current.id)
                .transition(.opacity)
        }
        .frame(height: 380)
        .overlay(LinearGradient(stops: [.init(color: .black.opacity(0.45), location: 0),
                                        .init(color: .clear, location: 0.3),
                                        .init(color: Theme.canvas.opacity(0.7), location: 0.85),
                                        .init(color: Theme.canvas, location: 1)],
                                startPoint: .top, endPoint: .bottom))
        .overlay(alignment: .bottomLeading) {
            VStack(alignment: .leading, spacing: 6) {
                Text("exercise \(index + 1) of \(exercises.count)")
                    .font(.serif(13)).foregroundStyle(Theme.muted)
                Text(current.name.lowercased())
                    .font(.serif(34)).foregroundStyle(Theme.ink)
                    .lineLimit(2).minimumScaleFactor(0.7)
            }
            .padding(.horizontal, 22).padding(.bottom, 6)
            .id(current.id)
        }
        .animation(.easeInOut(duration: 0.35), value: index)
    }

    private var details: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(alignment: .lastTextBaseline, spacing: 8) {
                Text("\(current.sets) × \(current.reps)")
                    .font(.serif(22, weight: .light)).foregroundStyle(Theme.ink)
                Spacer()
                Text("\(currentDone) of \(current.sets) done")
                    .font(.serif(14)).foregroundStyle(Theme.muted)
                    .contentTransition(.numericText())
            }
            if !current.cue.isEmpty {
                Text(current.cue).font(.system(size: 14, design: .serif).italic())
                    .foregroundStyle(Theme.muted).padding(.top, 6)
            }
            VStack(spacing: 0) {
                ForEach(0..<current.sets, id: \.self) { set in
                    let on = done[current.id, default: []].contains(set)
                    Button { toggle(current, set) } label: {
                        HStack(spacing: 14) {
                            CheckCircle(checked: on, size: 28)
                            Text("set \(set + 1)")
                                .font(.serif(18)).foregroundStyle(on ? Theme.ink.opacity(0.45) : Theme.ink)
                                .strikethrough(on, color: Theme.ink.opacity(0.4))
                            Spacer()
                            Text(current.reps).font(.serif(15)).foregroundStyle(Theme.muted)
                        }
                        .frame(height: 56).contentShape(Rectangle())
                    }
                    .buttonStyle(PressableStyle())
                }
            }
            .padding(.top, 14)
            Spacer(minLength: 0)
        }
        .padding(.horizontal, 22).padding(.top, 8)
        .padding(.bottom, 150)
    }

    private var bottomBar: some View {
        VStack(spacing: 10) {
            if let restEnds {
                TimelineView(.periodic(from: .now, by: 1)) { ctx in
                    let left = max(0, Int(restEnds.timeIntervalSince(ctx.date).rounded(.up)))
                    HStack {
                        Image(systemName: "timer")
                        Text(left > 0 ? "rest \(left)s" : "go: next set").monospacedDigit()
                        Spacer()
                        Button("skip") { withAnimation { self.restEnds = nil } }
                            .font(.serif(14, weight: .medium))
                    }
                    .font(.serif(15, weight: .medium)).foregroundStyle(Theme.ink)
                    .padding(.horizontal, 18).frame(height: 44)
                    .background(Capsule().fill(Color.white.opacity(0.1)))
                    .padding(.horizontal, 22)
                }
                .transition(.move(edge: .bottom).combined(with: .opacity))
            }
            HStack(spacing: 10) {
                if index > 0 {
                    Button { go(-1) } label: {
                        Image(systemName: "chevron.left").font(.serif(17, weight: .medium))
                            .foregroundStyle(Theme.ink).frame(width: 56, height: 56)
                            .background(Circle().fill(Color.white.opacity(0.1)))
                    }
                    .buttonStyle(PressableStyle())
                }
                if isLast {
                    Button(setsDone == 0 ? "finish workout" : "finish · \(setsDone) of \(totalSets) sets") { showFinish = true }
                        .buttonStyle(PrimaryButtonStyle(enabled: setsDone > 0))
                        .disabled(setsDone == 0)
                } else {
                    Button("next exercise") { go(1) }
                        .buttonStyle(PrimaryButtonStyle(enabled: true))
                }
            }
            .padding(.horizontal, index > 0 ? 22 : 0)
        }
        .padding(.top, 12).padding(.bottom, 8)
        .background(LinearGradient(colors: [.clear, Theme.canvas, Theme.canvas], startPoint: .top, endPoint: .bottom))
    }

    // MARK: Actions

    private func go(_ d: Int) {
        Haptics.tap()
        withAnimation(.easeInOut(duration: 0.35)) {
            index = max(0, min(exercises.count - 1, index + d))
            restEnds = nil
        }
    }

    private func toggle(_ exercise: Exercise, _ set: Int) {
        withAnimation(.spring(duration: 0.3)) {
            if done[exercise.id, default: []].contains(set) {
                Haptics.tap()
                done[exercise.id]?.remove(set)
            } else {
                done[exercise.id, default: []].insert(set)
                if (done[exercise.id]?.count ?? 0) >= exercise.sets {
                    Haptics.success(); restEnds = nil
                    if !isLast { DispatchQueue.main.asyncAfter(deadline: .now() + 0.6) { go(1) } }
                } else {
                    Haptics.tap(); restEnds = .now.addingTimeInterval(75)
                }
            }
        }
    }

    private func finish() {
        let minutes = max(1, Int(Date.now.timeIntervalSince(startedAt) / 60))
        store.logWorkout(WorkoutLog(date: .now, title: workout.title, minutes: minutes, setsDone: setsDone))
        Haptics.success()
        dismiss()
    }

    private func elapsed(_ now: Date) -> String {
        let s = Int(now.timeIntervalSince(startedAt))
        return String(format: "%02d:%02d", s / 60, s % 60)
    }
}
