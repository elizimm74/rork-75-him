import SwiftUI

struct MainTabView: View {
    @State private var selection = 0
    @Environment(AppStore.self) private var store

    var body: some View {
        // Native tab bar: Apple's own Liquid Glass on iOS 26, system bar on older iOS.
        TabView(selection: $selection) {
            Tab("Workout", systemImage: "dumbbell", value: 1) { WorkoutView() }
            Tab("Recipes", systemImage: "fork.knife", value: 2) { MealsView() }
            Tab("Home", systemImage: "house", value: 0) { HomeView() }
            Tab("Chat", systemImage: "bubble.left.and.bubble.right", value: 3) { CommunityView() }
            Tab("Profile", systemImage: "person", value: 4) { ProfileView() }
        }
        .tint(Theme.ink)
        .toolbarVisibility(.hidden, for: .tabBar)
        .safeAreaInset(edge: .bottom, spacing: 0) { bar }
        .onChange(of: selection) { _, _ in Haptics.select() }
        .onChange(of: store.requestedTab) { _, t in
            if let t { selection = t; store.requestedTab = nil }
        }
    }
}

extension MainTabView {
    private var items: [(Int, String, String)] {
        [(1, "Workout", "dumbbell"), (2, "Recipes", "fork.knife"), (0, "Home", "house.fill"),
         (3, "Chat", "bubble.left.and.bubble.right"), (4, "Profile", "person")]
    }

    private var bar: some View {
        HStack(alignment: .center, spacing: 0) {
            ForEach(items, id: \.0) { tag, title, icon in
                Button {
                    withAnimation(.spring(duration: 0.3, bounce: 0.2)) { selection = tag }
                } label: {
                    if tag == 0 {
                        VStack(spacing: 3) {
                            Image(systemName: icon)
                                .font(.system(size: 23, weight: .semibold))
                                .foregroundStyle(Theme.onInk)
                                .frame(width: 58, height: 58)
                                .background(Circle().fill(Theme.ink))
                                .overlay(Circle().strokeBorder(Theme.canvas, lineWidth: 4))
                                .shadow(color: .black.opacity(0.25), radius: 10, y: 4)
                                .scaleEffect(selection == 0 ? 1.05 : 1)
                            Text(title).font(.system(size: 10, weight: .semibold))
                                .foregroundStyle(selection == 0 ? Theme.ink : Theme.muted)
                        }
                        .offset(y: -14)
                        .frame(maxWidth: .infinity)
                    } else {
                        VStack(spacing: 3) {
                            Image(systemName: icon).font(.system(size: 20)).frame(height: 24)
                            Text(title).font(.system(size: 10, weight: .semibold))
                        }
                        .foregroundStyle(selection == tag ? Theme.ink : Theme.muted)
                        .frame(maxWidth: .infinity)
                    }
                }
                .buttonStyle(.plain)
            }
        }
        .frame(height: 64)
        .glassCapsule()
        .shadow(color: .black.opacity(0.10), radius: 14, y: 4)
        .padding(.horizontal, 16)
        .padding(.top, 16)
        .padding(.bottom, 4)
    }
}

private extension View {
    @ViewBuilder func glassCapsule() -> some View {
        if #available(iOS 26.0, *) {
            self.glassEffect(.regular, in: Capsule())
        } else {
            self.background(.ultraThinMaterial, in: Capsule())
                .overlay(Capsule().stroke(Color.white.opacity(0.12), lineWidth: 0.5))
                .shadow(color: .black.opacity(0.3), radius: 10, y: 4)
        }
    }

    @ViewBuilder func glassCircle() -> some View {
        if #available(iOS 26.0, *) {
            self.glassEffect(.regular, in: Circle())
        } else {
            self.overlay(Circle().stroke(Color.white.opacity(0.2), lineWidth: 0.5))
        }
    }
}

struct RootView: View {
    @Environment(AppStore.self) private var store
    @Environment(\.scenePhase) private var scenePhase

    var body: some View {
        ZStack {
            if store.data.onboarded {
                MainTabView()
                    .transition(.opacity.combined(with: .scale(scale: 1.03)))
            } else {
                OnboardingFlow()
                    .transition(.opacity)
            }
        }
        .animation(.easeInOut(duration: 0.5), value: store.data.onboarded)
        .preferredColorScheme(.dark)
        .onChange(of: scenePhase, initial: true) { _, phase in
            if phase == .active { store.applyWidgetToggles(); store.syncWidget() }
        }
    }
}
