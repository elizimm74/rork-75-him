import SwiftUI

/// Calories left, with a thin ring and protein / carbs / fat bars. Used on Home and in the log.
struct CalorieSummary: View {
    var date: Date = .now
    var compact = false
    @Environment(AppStore.self) private var store
    @Environment(FoodStore.self) private var foods

    var body: some View {
        let t = foods.totals(on: date)
        let goal = FoodStore.targets(for: store.data.answers)
        let left = goal.kcal - t.kcal
        let progress = min(1, Double(t.kcal) / Double(max(goal.kcal, 1)))
        HStack(spacing: compact ? 18 : 24) {
            ZStack {
                Circle().stroke(Color.white.opacity(0.1), lineWidth: 5)
                Circle().trim(from: 0, to: progress)
                    .stroke(left < 0 ? Color(red: 0.88, green: 0.32, blue: 0.30) : Theme.ink, style: StrokeStyle(lineWidth: 5, lineCap: .round))
                    .rotationEffect(.degrees(-90))
                VStack(spacing: 0) {
                    Text("\(abs(left))").font(.serif(compact ? 22 : 28, weight: .light)).foregroundStyle(Theme.ink)
                        .contentTransition(.numericText(value: Double(left)))
                    Text(left < 0 ? "over" : "left").font(.serif(11, italic: true)).foregroundStyle(Theme.muted)
                }
            }
            .frame(width: compact ? 82 : 104, height: compact ? 82 : 104)
            .animation(.spring(duration: 0.6), value: t.kcal)

            VStack(spacing: compact ? 9 : 12) {
                bar("protein", t.protein, goal.protein)
                bar("carbs", t.carbs, goal.carbs)
                bar("fat", t.fat, goal.fat)
            }
        }
    }

    private func bar(_ name: String, _ v: Double, _ g: Int) -> some View {
        VStack(spacing: 5) {
            HStack {
                Text(name).font(.serif(13)).foregroundStyle(Theme.ink)
                Spacer()
                Text("\(Int(v.rounded())) / \(g)g").font(.serif(12)).foregroundStyle(Theme.muted)
            }
            GeometryReader { geo in
                ZStack(alignment: .leading) {
                    Capsule().fill(Color.white.opacity(0.1))
                    Capsule().fill(Theme.ink.opacity(0.85)).frame(width: geo.size.width * min(1, v / Double(max(g, 1))))
                }
            }
            .frame(height: 3)
            .animation(.spring(duration: 0.6), value: v)
        }
    }
}

struct FoodLogView: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(AppStore.self) private var store
    @Environment(FoodStore.self) private var foods
    @State private var dayOffset = 0
    @State private var showScan = false
    @State private var showSearch = false
    @State private var openEntry: FoodEntry?

    private var date: Date { Calendar.current.date(byAdding: .day, value: dayOffset, to: .now) ?? .now }

    var body: some View {
        let list = foods.entries(on: date)
        VStack(spacing: 0) {
            HStack {
                Button { Haptics.select(); dayOffset -= 1 } label: { Image(systemName: "chevron.left").frame(width: 40, height: 40) }
                Spacer()
                Text(dayOffset == 0 ? "today" : dayOffset == -1 ? "yesterday" : date.formatted(.dateTime.weekday(.wide).month(.abbreviated).day()).lowercased())
                    .font(.serif(24)).foregroundStyle(Theme.ink)
                Spacer()
                Button { Haptics.select(); dayOffset = min(0, dayOffset + 1) } label: { Image(systemName: "chevron.right").frame(width: 40, height: 40) }
                    .opacity(dayOffset == 0 ? 0.25 : 1).disabled(dayOffset == 0)
            }
            .font(.serif(16, weight: .semibold)).foregroundStyle(Theme.ink)
            .padding(.horizontal, 16).padding(.top, 20)

            CalorieSummary(date: date).padding(.horizontal, 24).padding(.top, 18)

            HStack(spacing: 10) {
                action("camera.viewfinder", "scan") { showScan = true }
                action("magnifyingglass", "search") { showSearch = true }
            }
            .padding(.horizontal, 20).padding(.top, 22)

            if list.isEmpty {
                VStack(spacing: 8) {
                    Text("nothing logged").font(.serif(22)).foregroundStyle(Theme.ink)
                    Text("scan a meal or search a food.").font(.serif(14, italic: true)).foregroundStyle(Theme.muted)
                }
                .frame(maxHeight: .infinity)
            } else {
                List {
                    ForEach(list) { e in
                        Button { openEntry = e } label: { row(e) }
                            .buttonStyle(.plain)
                            .listRowBackground(Color.clear).listRowSeparatorTint(Theme.hairline)
                            .listRowInsets(EdgeInsets(top: 0, leading: 20, bottom: 0, trailing: 20))
                            .swipeActions { Button(role: .destructive) { withAnimation { foods.remove(e) } } label: { Label("Delete", systemImage: "trash") } }
                    }
                }
                .listStyle(.plain).scrollContentBackground(.hidden).padding(.top, 8)
            }
        }
        .background(Theme.canvas.ignoresSafeArea())
        .fullScreenCover(isPresented: $showScan) { FoodScanView() }
        .sheet(isPresented: $showSearch) { FoodSearchView().presentationDetents([.large]) }
        .sheet(item: $openEntry) { e in EntryDetail(entry: e).presentationDetents([.medium, .large]) }
    }

    private func action(_ icon: String, _ title: String, _ run: @escaping () -> Void) -> some View {
        Button { Haptics.tap(); run() } label: {
            HStack(spacing: 8) { Image(systemName: icon); Text(title) }
                .font(.serif(16, weight: .medium)).foregroundStyle(Theme.ink)
                .frame(maxWidth: .infinity).frame(height: 50)
                .background(Capsule().fill(Theme.card))
        }
        .buttonStyle(PressableStyle())
    }

    private func row(_ e: FoodEntry) -> some View {
        HStack(spacing: 14) {
            if let img = FoodStore.photo(e.photoFile) {
                Image(uiImage: img).resizable().scaledToFill().frame(width: 52, height: 52)
                    .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
            }
            VStack(alignment: .leading, spacing: 4) {
                Text(e.title).font(.serif(17)).foregroundStyle(Theme.ink).lineLimit(1)
                Text("\(Int(e.protein.rounded()))P  \(Int(e.carbs.rounded()))C  \(Int(e.fat.rounded()))F · \(e.date.formatted(date: .omitted, time: .shortened).lowercased())")
                    .font(.serif(12)).foregroundStyle(Theme.muted)
            }
            Spacer()
            Text("\(e.kcal)").font(.serif(20)).foregroundStyle(Theme.ink)
        }
        .padding(.vertical, 12).contentShape(Rectangle())
    }
}

private struct EntryDetail: View {
    let entry: FoodEntry
    @Environment(\.dismiss) private var dismiss
    @Environment(FoodStore.self) private var foods

    var body: some View {
        VStack(spacing: 14) {
            Text(entry.title).font(.serif(26)).foregroundStyle(Theme.ink).padding(.top, 28)
            Text("\(entry.kcal) calories").font(.serif(16, italic: true)).foregroundStyle(Theme.muted)
            VStack(spacing: 0) {
                ForEach(entry.items) { i in
                    HStack {
                        Text(i.name).font(.serif(15)).foregroundStyle(Theme.ink).lineLimit(2)
                        Spacer()
                        Text("\(Int(i.grams))g · \(i.kcal)").font(.serif(14)).foregroundStyle(Theme.muted)
                    }
                    .padding(.vertical, 10)
                    Rectangle().fill(Theme.hairline).frame(height: 0.5)
                }
            }
            Spacer()
            Button("Log again today") {
                var copy = entry; copy.id = UUID(); copy.date = .now; copy.photoFile = nil
                foods.entries.append(copy); Haptics.success(); dismiss()
            }
            .buttonStyle(PrimaryButtonStyle())
        }
        .padding(.horizontal, 24).padding(.bottom, 20)
        .background(Theme.canvas.ignoresSafeArea())
    }
}

// MARK: Search

struct FoodSearchView: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(FoodStore.self) private var foods
    @State private var query = ""
    @State private var results: [FoodService.Product] = []
    @State private var loading = false
    @State private var review: ScanResult?
    @State private var estimating = false
    @State private var error: String?
    @FocusState private var focused: Bool

    var body: some View {
        VStack(spacing: 0) {
            HStack(spacing: 10) {
                Image(systemName: "magnifyingglass").foregroundStyle(Theme.muted)
                TextField("search foods, brands", text: $query).focused($focused).foregroundStyle(Theme.ink)
                    .submitLabel(.search).autocorrectionDisabled()
                    .onSubmit { Task { await run() } }
                if !query.isEmpty {
                    Button { query = ""; results = [] } label: { Image(systemName: "xmark.circle.fill").foregroundStyle(Theme.muted) }
                }
            }
            .padding(.horizontal, 16).frame(height: 48).background(Capsule().fill(Theme.card))
            .padding(.horizontal, 20).padding(.top, 24)

            ScrollView(showsIndicators: false) {
                LazyVStack(spacing: 0) {
                    if query.trimmingCharacters(in: .whitespaces).count >= 2 {
                        Button { estimate() } label: {
                            HStack(spacing: 10) {
                                if estimating { ProgressView().tint(Theme.ink) } else { Image(systemName: "sparkles") }
                                Text("estimate \"\(query)\" with AI")
                                Spacer()
                            }
                            .font(.serif(16)).foregroundStyle(Theme.ink).padding(.vertical, 14)
                        }
                        Rectangle().fill(Theme.hairline).frame(height: 0.5)
                    }
                    if let error { Text(error).font(.serif(13)).foregroundStyle(.red.opacity(0.85)).padding(.top, 10) }
                    if loading { ProgressView().tint(Theme.ink).padding(.top, 30) }
                    ForEach(results) { p in
                        Button { Haptics.select(); review = ScanResult(title: p.name, items: [p.item()], notes: "From the product label (Open Food Facts), per \(Int(p.servingGrams ?? 100)) g.") } label: {
                            HStack {
                                VStack(alignment: .leading, spacing: 3) {
                                    Text(p.name).font(.serif(16)).foregroundStyle(Theme.ink).lineLimit(2).multilineTextAlignment(.leading)
                                    Text(p.brand.isEmpty ? "per 100 g" : "\(p.brand) · per 100 g").font(.serif(12)).foregroundStyle(Theme.muted)
                                }
                                Spacer()
                                Text("\(Int(p.kcal100.rounded()))").font(.serif(18)).foregroundStyle(Theme.ink)
                            }
                            .padding(.vertical, 12).contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                        Rectangle().fill(Theme.hairline).frame(height: 0.5)
                    }
                    if results.isEmpty && !loading && query.count >= 2 && error == nil {
                        Text("press search, or let AI estimate it.").font(.serif(14, italic: true)).foregroundStyle(Theme.muted).padding(.top, 24)
                    }
                }
                .padding(.horizontal, 20)
            }
            .scrollDismissesKeyboard(.immediately)
        }
        .background(Theme.canvas.ignoresSafeArea())
        .onAppear { focused = true }
        .task(id: query) {
            guard query.trimmingCharacters(in: .whitespaces).count >= 2 else { return }
            try? await Task.sleep(for: .milliseconds(450))
            if !Task.isCancelled { await run() }
        }
        .fullScreenCover(item: Binding(get: { review.map { SearchBox(result: $0) } }, set: { if $0 == nil { review = nil } })) { box in
            FoodReviewView(result: box.result, photo: nil) { dismiss() }
        }
    }

    private func run() async {
        loading = true; error = nil
        let r = await FoodService.search(query)
        if !Task.isCancelled { results = r }
        loading = false
    }

    private func estimate() {
        estimating = true; error = nil; focused = false
        Task {
            do { review = try await FoodService.analyze(image: nil, text: query) }
            catch let e { error = e.localizedDescription }
            estimating = false
        }
    }
}

private struct SearchBox: Identifiable { let id = UUID(); let result: ScanResult }
