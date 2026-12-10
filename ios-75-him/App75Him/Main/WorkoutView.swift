import SwiftUI

struct WorkoutView: View {
    @Environment(AppStore.self) private var store
    @State private var selectedDay = WorkoutCatalog.todayIndex()
    @State private var session: WorkoutDay?
    @State private var showProfile = false

    private let dayLabels = ["Mon", "Tue", "Wed", "Thu", "Fri", "Sat", "Sun"]

    var body: some View {
        let week = WorkoutCatalog.week(for: store.data.answers)
        let workout = week[selectedDay]
        let isToday = selectedDay == WorkoutCatalog.todayIndex()
        let done = isToday && store.didTrainToday(workout.title)

        NavigationStack {
            ZStack(alignment: .bottom) {
                ScrollView(showsIndicators: false) {
                    VStack(alignment: .leading, spacing: 0) {
                        weekProgress(week).padding(.top, 10)

                        weekRow(week).padding(.top, 18)

                        Text(workout.isRest ? "Recovery day" : workout.title)
                            .font(.serif(40, weight: .semibold))
                            .foregroundStyle(Theme.ink)
                            .padding(.top, 30)
                            .id(workout.title)
                            .transition(.opacity)

                        Text(workout.isRest ? "Rest, walk, stretch. Growth happens today." : workout.subtitle)
                            .font(.serif(16)).foregroundStyle(Theme.muted)
                            .padding(.top, 4)

                        if !workout.isRest {
                            HStack(alignment: .top, spacing: 0) {
                                bigStat("\(workout.minutes)", "minutes")
                                bigStat("\(workout.exercises.reduce(0) { $0 + $1.sets })", "total sets")
                                bigStat("~\(workout.minutes * 7)", "kcal burned")
                            }
                            .padding(.top, 22)
                        }

                        if done {
                            meta("checkmark.circle.fill", "Done today. Nice work.").padding(.top, 16)
                        } else if isToday && !workout.isRest {
                            Text("Finish this and you stay on track for day \(min(max(store.dayNumber, 1), 75)).")
                                .font(.serif(14, italic: true)).foregroundStyle(Theme.muted).padding(.top, 16)
                        }

                        if !workout.exercises.isEmpty {
                            Text("YOUR \(workout.exercises.count) EXERCISES, IN ORDER")
                                .font(.system(size: 12, weight: .heavy)).tracking(1.6)
                                .foregroundStyle(Theme.muted)
                                .padding(.top, 34).padding(.bottom, 6)
                        }

                        VStack(spacing: 0) {
                            ForEach(Array(workout.exercises.enumerated()), id: \.element.id) { i, exercise in
                                ExerciseRow(index: i + 1, exercise: exercise)
                            }
                        }
                    }
                    .padding(.horizontal, 20)
                    .padding(.bottom, 100)
                }

                VStack {
                    Button {
                        Haptics.tap()
                        session = workout
                    } label: {
                        HStack(spacing: 10) {
                            Image(systemName: done ? "arrow.counterclockwise" : "play.fill").font(.system(size: 15, weight: .bold))
                            Text(done ? "Train again" : (workout.isRest ? "Do a light session" : "Start workout"))
                        }
                        .font(.system(size: 18, weight: .semibold))
                        .foregroundStyle(Theme.onInk)
                        .frame(maxWidth: .infinity).frame(height: 60)
                        .background(Capsule().fill(Theme.ink))
                        .shadow(color: .black.opacity(0.35), radius: 14, y: 6)
                    }
                    .buttonStyle(PressableStyle())
                }
                .padding(.horizontal, 20).padding(.bottom, 12)
            }
            .background(VibeBackdrop())
            .fontDesign(.serif)
            .toolbar(.hidden, for: .navigationBar)
            .animation(.snappy, value: selectedDay)
            .fullScreenCover(item: $session) { day in
                WorkoutSessionView(workout: day)
            }
        }
    }

    private func weekProgress(_ week: [WorkoutDay]) -> some View {
        let cal = Calendar.current
        let planned = max(week.filter { !$0.isRest }.count, 1)
        let thisWeek = store.data.workoutLogs.filter { cal.isDate($0.date, equalTo: .now, toGranularity: .weekOfYear) }
        let doneCount = min(Set(thisWeek.map { cal.startOfDay(for: $0.date) }).count, planned)
        return VStack(alignment: .leading, spacing: 10) {
            HStack(alignment: .firstTextBaseline) {
                Text("This week").font(.system(size: 17, weight: .bold)).foregroundStyle(Theme.ink)
                Text("\(doneCount) of \(planned) workouts").font(.system(size: 15)).foregroundStyle(Theme.muted)
                Spacer()
                Text("Day \(min(max(store.dayNumber, 1), 75)) / 75").font(.system(size: 13, weight: .semibold)).foregroundStyle(Theme.muted)
            }
            GeometryReader { g in
                ZStack(alignment: .leading) {
                    Capsule().fill(Theme.muted.opacity(0.25))
                    Capsule().fill(Theme.ink).frame(width: g.size.width * CGFloat(doneCount) / CGFloat(planned))
                }
            }
            .frame(height: 6)
            .animation(.spring(duration: 0.5), value: doneCount)
        }
    }

    private func bigStat(_ value: String, _ label: String) -> some View {
        VStack(alignment: .leading, spacing: 3) {
            Text(value).font(.system(size: 30, weight: .bold)).foregroundStyle(Theme.ink)
            Text(label).font(.system(size: 13)).foregroundStyle(Theme.muted)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func meta(_ icon: String, _ text: String) -> some View {
        HStack(spacing: 7) {
            Image(systemName: icon).font(.system(size: 14, weight: .medium))
            Text(text).font(.system(size: 15, weight: .medium))
        }
        .foregroundStyle(Theme.ink.opacity(0.85))
    }

    private func weekRow(_ week: [WorkoutDay]) -> some View {
        HStack(spacing: 0) {
            ForEach(0..<7, id: \.self) { i in
                Button {
                    Haptics.select()
                    withAnimation(.spring(duration: 0.35)) { selectedDay = i }
                } label: {
                    VStack(spacing: 6) {
                        Text(String(dayLabels[i].prefix(1)))
                            .font(.system(size: 12, weight: .semibold))
                            .foregroundStyle(Theme.muted)
                        Text("\(i + 1)")
                            .font(.system(size: 14, weight: .bold))
                            .foregroundStyle(selectedDay == i ? Theme.onInk : Theme.ink)
                            .frame(width: 30, height: 30)
                            .background(Circle().fill(selectedDay == i ? Theme.ink : Color.clear))
                        Circle().fill(week[i].isRest ? Theme.muted.opacity(0.5) : Theme.ink)
                            .frame(width: 4, height: 4)
                            .opacity(i == WorkoutCatalog.todayIndex() || !week[i].isRest ? 1 : 0.4)
                    }
                    .padding(.vertical, 6)
                    .frame(maxWidth: .infinity)
                    .frame(maxWidth: .infinity)
                    .contentShape(Rectangle())
                }
                .buttonStyle(PressableStyle())
            }
        }
    }

    private var statsStrip: some View {
        let logs = store.data.workoutLogs
        let minutes = logs.reduce(0) { $0 + $1.minutes }
        return HStack(spacing: 10) {
            stat("\(logs.count)", "workouts")
            stat("\(minutes)", "minutes")
            stat("\(store.perfectDays)", "perfect days")
        }
    }

    private func stat(_ value: String, _ label: String) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(value).font(.serif(28, weight: .light)).foregroundStyle(Theme.ink)
            Text(label).font(.serif(12)).foregroundStyle(Theme.muted)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

struct ExerciseRow: View {
    var index: Int = 1
    let exercise: Exercise
    var body: some View {
        HStack(spacing: 14) {
            Text("\(index)").font(.system(size: 14, weight: .bold)).foregroundStyle(Theme.muted).frame(width: 18)
            PhotoView(name: exercise.image, grayscale: false)
                .frame(width: 58, height: 58)
                .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
            VStack(alignment: .leading, spacing: 3) {
                Text(exercise.name)
                    .font(.serif(15, weight: .semibold))
                    .foregroundStyle(Theme.ink)
                if !exercise.cue.isEmpty {
                    Text(exercise.cue)
                        .font(.serif(12))
                        .foregroundStyle(Theme.muted)
                        .lineLimit(1)
                }
            }
            Spacer()
            VStack(alignment: .trailing, spacing: 2) {
                Text("\(exercise.sets) × \(exercise.reps)")
                    .font(.system(size: 17, weight: .bold)).foregroundStyle(Theme.ink).monospacedDigit()
                Text("sets × reps").font(.system(size: 11)).foregroundStyle(Theme.muted)
            }
        }
        .padding(.vertical, 12)
    }
}

struct AvatarView: View {
    @Environment(AppStore.self) private var store
    var size: CGFloat

    var body: some View {
        Group {
            if let image = store.avatar {
                Image(uiImage: image).resizable().scaledToFill()
            } else {
                ZStack {
                    Circle().fill(Color(white: 0.2))
                    Image(systemName: "person.fill")
                        .resizable().scaledToFit()
                        .foregroundStyle(Theme.ink)
                        .padding(size * 0.22)
                        .offset(y: size * 0.08)
                }
            }
        }
        .frame(width: size, height: size)
        .clipShape(Circle())
        .overlay(Circle().strokeBorder(Theme.card, lineWidth: 2))
        .shadow(color: .black.opacity(0.1), radius: 6, y: 2)
    }
}
