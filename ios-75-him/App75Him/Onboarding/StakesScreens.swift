import SwiftUI

private let warn = Color(red: 0.88, green: 0.32, blue: 0.30)

/// "If nothing changes": the cost of staying the same, with real public-health numbers.
struct DriftScreen: View {
    var onContinue: () -> Void
    @State private var shown = false

    private let facts: [(String, String, String)] = [
        ("Day 1", "You say you'll start on Monday.", ""),
        ("Day 30", "Same mirror. Same excuses. Same energy.", ""),
        ("Day 75", "Everyone else leveled up. You scrolled.", ""),
        ("1 year", "A year older and nothing changed.", "")
    ]

    var body: some View {
        ZStack {
            Color.black.ignoresSafeArea()
            GeometryReader { geo in
                PhotoView(name: "stakes_dark")
                    .frame(width: geo.size.width, height: geo.size.height).clipped()
            }
            .ignoresSafeArea()
            LinearGradient(stops: [.init(color: .black.opacity(0.35), location: 0),
                                   .init(color: .black.opacity(0.55), location: 0.35),
                                   .init(color: .black.opacity(0.92), location: 0.7),
                                   .init(color: .black, location: 1)],
                           startPoint: .top, endPoint: .bottom).ignoresSafeArea()
            VStack(spacing: 0) {
                Spacer(minLength: 0)
                Headline("If nothing *changes,*", size: 34, alignment: .center)
                Headline("**nothing will.**", size: 34, alignment: .center)
                Text("Here's what happens if you wait.").font(.serif(16, italic: true)).foregroundStyle(Theme.ink.opacity(0.85)).padding(.top, 10)
                VStack(spacing: 0) {
                    ForEach(Array(facts.enumerated()), id: \.offset) { i, f in
                        HStack(alignment: .firstTextBaseline, spacing: 16) {
                            Text(f.0).font(.serif(28)).foregroundStyle(warn)
                                .frame(width: 96, alignment: .leading)
                            VStack(alignment: .leading, spacing: 3) {
                                Text(f.1).font(.serif(14, weight: .medium)).foregroundStyle(Theme.ink)
                                    .fixedSize(horizontal: false, vertical: true)
                            }
                            Spacer(minLength: 0)
                        }
                        .padding(.vertical, 10)
                        .overlay(alignment: .bottom) { Rectangle().fill(Theme.hairline).frame(height: 0.5) }
                        .opacity(shown ? 1 : 0).offset(y: shown ? 0 : 14)
                        .animation(.spring(duration: 0.6).delay(0.25 + Double(i) * 0.25), value: shown)
                    }
                }
                .padding(.horizontal, 30).padding(.top, 14)
                Spacer(minLength: 12)
                ContinueBar(title: "I don't want that", enabled: true, action: onContinue)
            }
        }
        .onAppear { shown = true }
    }
}

/// Day 75 comes either way: same you versus him.
struct DayClockScreen: View {
    let name: String
    var onContinue: () -> Void


    private let without = ["Tired", "Depressed", "Fat", "Lazy", "Weak", "Insecure", "Stuck"]
    private let with = ["Happy", "Strong", "Motivated", "Energized", "Confident", "Disciplined", "Proud"]

    var body: some View {
        ZStack {
            Theme.canvas.ignoresSafeArea()
            GeometryReader { geo in
                HStack(spacing: 2) {
                    PhotoView(name: "potential_without", grayscale: false)
                        .frame(width: geo.size.width / 2, height: geo.size.height).clipped()
                    PhotoView(name: "dream_aesthetic", grayscale: false)
                        .frame(width: geo.size.width / 2, height: geo.size.height).clipped()
                }
            }
            .ignoresSafeArea()
            LinearGradient(stops: [.init(color: .black.opacity(0.7), location: 0),
                                   .init(color: .black.opacity(0.15), location: 0.25),
                                   .init(color: .black.opacity(0.52), location: 0.45),
                                   .init(color: .black.opacity(0.82), location: 0.68),
                                   .init(color: .black, location: 1)],
                           startPoint: .top, endPoint: .bottom)
                .ignoresSafeArea()
            VStack(spacing: 0) {
                Headline("Day 75 *comes*\n**either way.**", size: 34, color: .white, alignment: .center)
                    .shadow(color: .black.opacity(0.5), radius: 8)
                    .padding(.top, 52)
                Spacer(minLength: 0)
                HStack(alignment: .top, spacing: 12) {
                    column("IF NOTHING CHANGES", without, good: false)
                    column("WITH 75 HIM", with, good: true)
                }
                .padding(.horizontal, 20)

                Spacer(minLength: 0)

                ContinueBar(title: "Start today", enabled: true, action: onContinue)
            }
        }
    }

    private func column(_ title: String, _ items: [String], good: Bool) -> some View {
        VStack(alignment: .center, spacing: 10) {
            Text(title).font(.serif(12, weight: .bold)).tracking(1.4)
                .foregroundStyle(good ? Theme.ink : warn)
                .shadow(color: .black.opacity(0.6), radius: 3)
            ForEach(items, id: \.self) { item in
                HStack(alignment: .center, spacing: 7) {
                    Image(systemName: good ? "checkmark" : "xmark")
                        .font(.system(size: 11, weight: .semibold))
                        .foregroundStyle(good ? Theme.ink : Theme.ink.opacity(0.65))
                    Text(item).font(.serif(15, weight: .medium))
                        .foregroundStyle(good ? Theme.ink : Theme.ink.opacity(0.7))
                        .fixedSize(horizontal: false, vertical: true)
                        .multilineTextAlignment(.center)
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .center)
    }
}
