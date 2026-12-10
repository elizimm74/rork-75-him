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
                VStack(spacing: 0) {
                    HStack(spacing: 1) {
                        PhotoView(name: "potential_without", grayscale: true)
                            .frame(width: geo.size.width / 2, height: geo.size.height).clipped()
                            .overlay(Color.black.opacity(0.5))
                        PhotoView(name: "stakes_beach", grayscale: false)
                            .frame(width: geo.size.width / 2, height: geo.size.height).clipped()
                    }
                    Spacer(minLength: 0)
                }
                .ignoresSafeArea()
                LinearGradient(stops: [.init(color: .black.opacity(0.75), location: 0),
                                       .init(color: .clear, location: 0.22),
                                       .init(color: .black.opacity(0.1), location: 0.35),
                                       .init(color: .black.opacity(0.78), location: 0.6),
                                       .init(color: .black.opacity(0.92), location: 1)],
                               startPoint: .top, endPoint: .bottom)
                    .ignoresSafeArea()
            }
            VStack(spacing: 0) {
                VStack(spacing: 0) {
                    Group { Text("Day 75 ").font(.system(size: 38, weight: .bold)) + Text("comes").font(.system(size: 38, weight: .regular).italic()) + Text("\neither way.").font(.system(size: 38, weight: .bold)) }
                        .foregroundStyle(.white).multilineTextAlignment(.center).tracking(-0.8)
                        .shadow(color: .black.opacity(0.5), radius: 8)
                }
                .padding(.top, 22)
                Spacer(minLength: 0)
                HStack(alignment: .top, spacing: 0) {
                    column("WITHOUT", without, good: false)
                    Rectangle().fill(Theme.hairline).frame(width: 1, height: 270)
                    column("WITH 75 HIM", with, good: true)
                }
                .padding(.horizontal, 12)


                Spacer(minLength: 0)
                ContinueBar(title: "Start today", enabled: true, action: onContinue)
            }
        }
    }

    private func column(_ title: String, _ items: [String], good: Bool) -> some View {
        VStack(spacing: 18) {
            Text(title).font(.system(size: 14, weight: .heavy)).tracking(2.4)
                .foregroundStyle(good ? Theme.ink : Color(red: 1, green: 0.5, blue: 0.46))
                .shadow(color: .black.opacity(0.6), radius: 3)
            VStack(alignment: .leading, spacing: good ? 12 : 12) {
                ForEach(items, id: \.self) { item in
                    HStack(spacing: 9) {
                        Circle().fill(good ? Theme.ink : warn).frame(width: 6, height: 6)
                        Text(item).font(.serif(29, weight: .bold, italic: true))
                            .foregroundStyle(good ? .white : Color(red: 1, green: 0.42, blue: 0.38))
                            .minimumScaleFactor(0.7).lineLimit(1)
                            .shadow(color: .black.opacity(0.85), radius: 4)
                    }
                }
            }
        }
        .frame(maxWidth: .infinity)
    }
}
