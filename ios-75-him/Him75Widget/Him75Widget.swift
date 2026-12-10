import WidgetKit
import SwiftUI
import AppIntents

// MARK: Palette (matches the app)
private let canvas = Color(red: 0.055, green: 0.055, blue: 0.06)
private let card = Color(red: 0.11, green: 0.11, blue: 0.115)
private let bone = Color(red: 0.91, green: 0.886, blue: 0.84)
private let muted = Color(red: 0.55, green: 0.54, blue: 0.52)

// MARK: Tick intent
struct ToggleHabitIntent: AppIntent {
    static let title: LocalizedStringResource = "Tick habit"
    @Parameter(title: "Habit") var habitID: String

    init() {}
    init(habitID: String) { self.habitID = habitID }

    func perform() async throws -> some IntentResult {
        if var snap = WidgetBridge.read(),
           let i = snap.tasks.firstIndex(where: { $0.id == habitID }), !snap.tasks[i].done {
            snap.tasks[i].done = true
            snap.pendingToggles.append(habitID)
            snap.pointsToday += 20
            snap.score += 20
            if snap.tasks.allSatisfy(\.done) { snap.pointsToday += 50; snap.score += 50; snap.streak += 1 }
            let day = max(0, min(74, Calendar.current.dateComponents([.day], from: Calendar.current.startOfDay(for: snap.startDate), to: .now).day ?? 0))
            snap.days[day] = snap.tasks.allSatisfy(\.done) ? 2 : 1
            WidgetBridge.write(snap)
        }
        return .result()
    }
}

// MARK: Timeline
nonisolated struct HabitEntry: TimelineEntry {
    let date: Date
    let snap: WidgetSnapshot?

    var dayNumber: Int {
        guard let s = snap else { return 1 }
        let d = Calendar.current.dateComponents([.day], from: Calendar.current.startOfDay(for: s.startDate), to: .now).day ?? 0
        return max(1, min(75, d + 1))
    }
    /// A new day starts with nothing ticked, even before the app is opened.
    var tasks: [WidgetTask] {
        guard let s = snap else { return [] }
        let f = DateFormatter(); f.dateFormat = "yyyy-MM-dd"
        if s.dayKey == f.string(from: .now) { return s.tasks }
        return s.tasks.map { var t = $0; t.done = false; return t }
    }
    var doneCount: Int { tasks.filter(\.done).count }
}

nonisolated struct Provider: TimelineProvider {
    private static let sample = WidgetSnapshot(
        startDate: Calendar.current.date(byAdding: .day, value: -11, to: .now) ?? .now, dayKey: "", streak: 11, score: 640, pointsToday: 70,
        tasks: [("Two workouts", "🏋️", true), ("Gallon of water", "💧", true), ("Follow your diet", "🥩", false), ("Read 10 pages", "📖", false), ("Progress photo", "📸", false)]
            .map { WidgetTask(id: $0.0, title: $0.0, emoji: $0.1, done: $0.2) },
        days: (0..<75).map { $0 < 11 ? 2 : 0 })

    func placeholder(in context: Context) -> HabitEntry { HabitEntry(date: .now, snap: Self.sample) }
    func getSnapshot(in context: Context, completion: @escaping (HabitEntry) -> Void) {
        completion(HabitEntry(date: .now, snap: WidgetBridge.read() ?? (context.isPreview ? Self.sample : nil)))
    }
    func getTimeline(in context: Context, completion: @escaping (Timeline<HabitEntry>) -> Void) {
        let midnight = Calendar.current.nextDate(after: .now, matching: DateComponents(hour: 0, minute: 1), matchingPolicy: .nextTime) ?? .now.addingTimeInterval(3600)
        completion(Timeline(entries: [HabitEntry(date: .now, snap: WidgetBridge.read())], policy: .after(midnight)))
    }
}

// MARK: Pieces
private struct Check: View {
    let task: WidgetTask
    var size: CGFloat = 22
    var body: some View {
        Button(intent: ToggleHabitIntent(habitID: task.id)) {
            ZStack {
                Circle().strokeBorder(task.done ? bone : muted.opacity(0.7), lineWidth: 1.5)
                if task.done { Circle().fill(bone); Image(systemName: "checkmark").font(.system(size: size * 0.45, weight: .heavy)).foregroundStyle(canvas) }
            }
            .frame(width: size, height: size)
        }
        .buttonStyle(.plain)
        .disabled(task.done)
    }
}

private struct HabitLine: View {
    let task: WidgetTask
    var body: some View {
        HStack(spacing: 10) {
            Check(task: task)
            Text(task.title)
                .font(.system(size: 14, weight: .medium))
                .foregroundStyle(task.done ? muted : bone)
                .strikethrough(task.done, color: muted)
                .lineLimit(1)
            Spacer(minLength: 0)
        }
    }
}

private struct DayGrid: View {
    let days: [Int]
    let today: Int
    var body: some View {
        let cols = 15
        VStack(spacing: 4) {
            ForEach(0..<5, id: \.self) { r in
                HStack(spacing: 4) {
                    ForEach(0..<cols, id: \.self) { c in
                        let i = r * cols + c
                        let s = i < days.count ? days[i] : 0
                        RoundedRectangle(cornerRadius: 2.5, style: .continuous)
                            .fill(s == 2 ? bone : s == 1 ? bone.opacity(0.4) : Color.white.opacity(0.08))
                            .overlay { if i + 1 == today { RoundedRectangle(cornerRadius: 2.5).strokeBorder(bone, lineWidth: 1.2) } }
                            .aspectRatio(1, contentMode: .fit)
                    }
                }
            }
        }
    }
}

private func serif(_ s: CGFloat, italic: Bool = false) -> Font {
    var f = Font.system(size: s, weight: .regular, design: .serif)
    if italic { f = f.italic() }
    return f
}

private struct Header: View {
    let e: HabitEntry
    var body: some View {
        HStack(alignment: .firstTextBaseline) {
            (Text("DAY ").font(.system(size: 11, weight: .semibold)).tracking(1.8).foregroundStyle(muted)
             + Text("\(e.dayNumber)").font(serif(26)).foregroundStyle(bone)
             + Text(" / 75").font(serif(15, italic: true)).foregroundStyle(muted))
            Spacer()
            HStack(spacing: 3) {
                Image(systemName: "flame.fill").foregroundStyle(.orange)
                Text("\(e.snap?.streak ?? 0)").font(serif(18)).foregroundStyle(bone)
            }
        }
    }
}

// MARK: Views
struct WidgetView: View {
    @Environment(\.widgetFamily) private var family
    let entry: HabitEntry

    var body: some View {
        switch family {
        case .systemSmall: small
        case .systemMedium: medium
        case .accessoryCircular: circular
        case .accessoryRectangular: rectangular
        default: large
        }
    }

    private var small: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: 3) {
                Image(systemName: "flame.fill").foregroundStyle(.orange).font(.system(size: 13))
                Text("\(entry.snap?.streak ?? 0) day streak").font(.system(size: 11, weight: .semibold)).foregroundStyle(muted)
            }
            Spacer()
            Text("\(entry.dayNumber)").font(serif(64)).foregroundStyle(bone).minimumScaleFactor(0.7)
            Text("of 75 days").font(serif(15, italic: true)).foregroundStyle(muted)
            Spacer().frame(height: 10)
            ProgressView(value: Double(entry.doneCount), total: Double(max(entry.tasks.count, 1))).tint(bone)
            Text("\(entry.doneCount)/\(entry.tasks.count) done today").font(.system(size: 10, weight: .medium)).foregroundStyle(muted).padding(.top, 4)
        }
    }

    private var medium: some View {
        VStack(alignment: .leading, spacing: 10) {
            Header(e: entry)
            VStack(spacing: 7) { ForEach(entry.tasks.prefix(4), id: \.id) { HabitLine(task: $0) } }
            Spacer(minLength: 0)
        }
    }

    private var large: some View {
        VStack(alignment: .leading, spacing: 12) {
            Header(e: entry)
            DayGrid(days: entry.snap?.days ?? [], today: entry.dayNumber)
            Rectangle().fill(Color.white.opacity(0.08)).frame(height: 1)
            VStack(spacing: 9) { ForEach(entry.tasks.prefix(6), id: \.id) { HabitLine(task: $0) } }
            Spacer(minLength: 0)
            HStack {
                Text("SCORE \(entry.snap?.score ?? 0)").font(.system(size: 10, weight: .semibold)).tracking(1.5).foregroundStyle(muted)
                Spacer()
                Text("+\(entry.snap?.pointsToday ?? 0) TODAY").font(.system(size: 10, weight: .semibold)).tracking(1.5).foregroundStyle(bone)
            }
        }
    }

    private var circular: some View {
        Gauge(value: Double(entry.doneCount), in: 0...Double(max(entry.tasks.count, 1))) {
            Image(systemName: "flame.fill")
        } currentValueLabel: {
            Text("\(entry.dayNumber)")
        }
        .gaugeStyle(.accessoryCircular)
    }

    private var rectangular: some View {
        VStack(alignment: .leading, spacing: 2) {
            Text("DAY \(entry.dayNumber) / 75").font(.system(size: 12, weight: .bold))
            Text("\(entry.doneCount)/\(entry.tasks.count) habits · \(entry.snap?.streak ?? 0) streak")
                .font(.system(size: 11))
            ProgressView(value: Double(entry.doneCount), total: Double(max(entry.tasks.count, 1)))
        }
    }
}

struct Him75Widget: Widget {
    let kind: String = "Him75Widget"

    var body: some WidgetConfiguration {
        StaticConfiguration(kind: kind, provider: Provider()) { entry in
            WidgetView(entry: entry)
                .containerBackground(for: .widget) {
                    LinearGradient(colors: [card, canvas], startPoint: .top, endPoint: .bottom)
                }
        }
        .configurationDisplayName("75 Him")
        .description("Your day count, streak and habits. Tap a circle to tick it off.")
        .supportedFamilies([.systemSmall, .systemMedium, .systemLarge, .accessoryCircular, .accessoryRectangular])
    }
}
