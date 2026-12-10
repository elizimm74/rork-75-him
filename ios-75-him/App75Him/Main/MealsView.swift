import SwiftUI

struct MealsView: View {
    @Environment(AppStore.self) private var store
    @State private var category: MealCategory = .mornings
    @State private var opened: Meal?
    @State private var showSaved = false
    @State private var showLog = false
    @State private var showScan = false
    @Namespace private var underline

    var body: some View {
        let meals = MealCatalog.meals(in: category)
        VStack(spacing: 0) {
            HStack(spacing: 18) {
                ForEach(MealCategory.allCases, id: \.self) { c in
                    Button {
                        Haptics.select()
                        withAnimation(.spring(duration: 0.35)) { category = c }
                    } label: {
                        VStack(spacing: 4) {
                            Text(c.rawValue.lowercased())
                                .font(.serif(16, weight: .regular))
                                .foregroundStyle(category == c ? Theme.ink : Theme.ink.opacity(0.75))
                            ZStack {
                                if category == c {
                                    Capsule().fill(Theme.ink).frame(height: 2)
                                        .matchedGeometryEffect(id: "line", in: underline)
                                } else {
                                    Color.clear.frame(height: 2)
                                }
                            }
                        }
                        .fixedSize()
                    }
                    .buttonStyle(.plain)
                }
                Spacer(minLength: 0)
            }
            .padding(.horizontal, 18)
            .padding(.top, 12)
            .padding(.bottom, 12)

            ScrollView(showsIndicators: false) {
                grid(meals)
                .padding(.horizontal, 12)
                .padding(.bottom, 24)
                .id(category)
                .transition(.opacity)
            }
        }
        .background(VibeBackdrop())
        .overlay(alignment: .bottomLeading) {
            HStack(spacing: 10) {
                Button { Haptics.tap(); showScan = true } label: {
                    Image(systemName: "camera.viewfinder").font(.serif(20, weight: .semibold)).foregroundStyle(Theme.onInk)
                        .frame(width: 56, height: 56).background(Circle().fill(Theme.ink))
                        .shadow(color: .black.opacity(0.15), radius: 12, y: 4)
                }
                .buttonStyle(PressableStyle())
                Button { Haptics.tap(); showLog = true } label: {
                    Image(systemName: "flame").font(.serif(18, weight: .semibold)).foregroundStyle(Theme.ink)
                        .frame(width: 56, height: 56).background(Circle().fill(Theme.card))
                        .shadow(color: .black.opacity(0.15), radius: 12, y: 4)
                }
                .buttonStyle(PressableStyle())
            }
            .padding(20)
        }
        .fullScreenCover(isPresented: $showScan) { FoodScanView() }
        .sheet(isPresented: $showLog) { FoodLogView().presentationDetents([.large]).presentationDragIndicator(.visible) }
        .overlay(alignment: .bottomTrailing) {
            Button {
                Haptics.tap(); showSaved = true
            } label: {
                Image(systemName: store.data.savedMeals.isEmpty ? "bookmark" : "bookmark.fill")
                    .font(.serif(18, weight: .semibold))
                    .foregroundStyle(Theme.ink)
                    .frame(width: 56, height: 56)
                    .background(Circle().fill(Theme.card))
                    .shadow(color: .black.opacity(0.15), radius: 12, y: 4)
            }
            .buttonStyle(PressableStyle())
            .padding(20)
        }
        .sheet(item: $opened) { meal in
            MealDetailView(meal: meal)
                .presentationDragIndicator(.visible)
        }
        .sheet(isPresented: $showSaved) {
            SavedMealsView { meal in
                showSaved = false
                Task { try? await Task.sleep(for: .milliseconds(400)); opened = meal }
            }
            .presentationDetents([.medium, .large])
        }
    }

    /// Even two-column grid: every card is the same height, so rows line up straight across.
    private func grid(_ meals: [Meal]) -> some View {
        LazyVGrid(columns: [GridItem(.flexible(), spacing: 10), GridItem(.flexible(), spacing: 10)], alignment: .leading, spacing: 16) {
            ForEach(meals) { meal in
                Button {
                    Haptics.tap(); opened = meal
                } label: {
                    VStack(alignment: .leading, spacing: 6) {
                        PhotoView(name: meal.image)
                            .frame(height: 210)
                            .overlay(alignment: .bottomLeading) {
                                Text("\(meal.minutes) min")
                                    .font(.serif(12, weight: .medium))
                                    .foregroundStyle(.white)
                                    .padding(.horizontal, 10).padding(.vertical, 5)
                                    .background(.ultraThinMaterial, in: Capsule())
                                    .environment(\.colorScheme, .dark)
                                    .padding(10)
                            }
                            .overlay(alignment: .topTrailing) {
                                if store.data.savedMeals.contains(meal.id) {
                                    Image(systemName: "bookmark.fill")
                                        .font(.serif(12, weight: .bold))
                                        .foregroundStyle(Theme.ink)
                                        .frame(width: 28, height: 28)
                                        .background(Circle().fill(Theme.card))
                                        .padding(10)
                                }
                            }
                            .clipShape(RoundedRectangle(cornerRadius: 22, style: .continuous))
                        Text(meal.title)
                            .font(.serif(15, weight: .medium))
                            .foregroundStyle(Theme.ink)
                            .lineLimit(2, reservesSpace: true)
                            .multilineTextAlignment(.leading)
                            .padding(.leading, 4)
                    }
                }
                .buttonStyle(PressableStyle())
            }
        }
    }
}

struct MealDetailView: View {
    let meal: Meal
    @Environment(AppStore.self) private var store

    var body: some View {
        let saved = store.data.savedMeals.contains(meal.id)
        ScrollView(showsIndicators: false) {
            VStack(alignment: .leading, spacing: 20) {
                PhotoView(name: meal.image)
                    .frame(height: 340)
                    .clipShape(RoundedRectangle(cornerRadius: 30, style: .continuous))
                    .padding(.horizontal, 10)
                    .padding(.top, 10)
                VStack(alignment: .leading, spacing: 20) {
                    HStack(alignment: .top) {
                        VStack(alignment: .leading, spacing: 4) {
                            Text(meal.title.capitalized).font(.serif(32, weight: .semibold))
                            Text("\(meal.minutes) min · \(meal.category.rawValue)")
                                .font(.serif(14)).foregroundStyle(Theme.muted)
                        }
                        Spacer()
                        Button {
                            Haptics.tap()
                            withAnimation(.spring(duration: 0.3, bounce: 0.5)) { store.toggleSaved(meal.id) }
                        } label: {
                            Image(systemName: saved ? "bookmark.fill" : "bookmark")
                                .font(.serif(17, weight: .semibold))
                                .foregroundStyle(saved ? Theme.onInk : Theme.ink)
                                .frame(width: 46, height: 46)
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
                ScrollView {
                    VStack(spacing: 10) {
                        ForEach(saved) { meal in
                            Button { onOpen(meal) } label: {
                                HStack(spacing: 14) {
                                    PhotoView(name: meal.image).frame(width: 64, height: 64)
                                        .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                                    VStack(alignment: .leading, spacing: 2) {
                                        Text(meal.title).font(.serif(16, weight: .semibold))
                                        Text("\(meal.minutes) min · \(meal.protein)g protein").font(.serif(13)).foregroundStyle(Theme.muted)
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
                }
            }
        }
        .padding(.horizontal, 20)
        .background(Theme.canvas)
    }
}
