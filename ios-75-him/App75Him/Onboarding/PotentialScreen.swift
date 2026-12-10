import SwiftUI

/// Day 75 comes either way: two photos side by side, then the without / with lists.
struct PotentialScreen: View {
    let weeks: Int
    var dream: String? = nil
    var onContinue: () -> Void
    @State private var shown = false

    private let without = ["Tired", "Depressed", "Fat", "Lazy", "Weak", "Insecure", "Stuck"]
    private let with = ["Happy", "Strong", "Motivated", "Energized", "Confident", "Disciplined", "Proud"]
    private let bad = Color(red: 0.86, green: 0.38, blue: 0.34)

    private var dreamImage: String {
        switch dream {
        case "Lean": "dream_lean"
        case "Shredded": "dream_shredded"
        case "Big": "dream_big"
        case "Skinny strong": "dream_skinnystrong"
        default: "dream_aesthetic"
        }
    }

    var body: some View {
        ZStack {
            Color.black.ignoresSafeArea()
            GeometryReader { geo in
                HStack(spacing: 2) {
                    photo("potential_without", size: CGSize(width: geo.size.width / 2, height: geo.size.height))
                    photo(dreamImage, size: CGSize(width: geo.size.width / 2, height: geo.size.height))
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
            content
        }
    }

    private func photo(_ name: String, size: CGSize) -> some View {
        Image(name).resizable().scaledToFill()
            .frame(width: size.width, height: size.height).clipped()
    }

    private var content: some View {
        VStack(spacing: 0) {
            Headline("Day 75 *comes*\n**either way.**", size: 34, color: .white, alignment: .center)
                .shadow(color: .black.opacity(0.5), radius: 8)
                .padding(.top, 52)

            Spacer(minLength: 0)

            HStack(alignment: .top, spacing: 12) {
                column(title: "IF NOTHING CHANGES", tag: "Day 75", items: without, good: false)
                column(title: "WITH 75 HIM", tag: "Day 75", items: with, good: true)
            }
            .padding(.horizontal, 20)
            .opacity(shown ? 1 : 0)
            .offset(y: shown ? 0 : 16)

            Spacer(minLength: 0)

            ContinueBar(title: "Show me my plan", enabled: true, action: onContinue)
        }
        .onAppear { withAnimation(.spring(duration: 0.7).delay(0.3)) { shown = true } }
    }

    private func column(title: String, tag: String, items: [String], good: Bool) -> some View {
        VStack(alignment: .center, spacing: 10) {
            Text(title).font(.serif(12, weight: .bold)).tracking(1.4)
                .foregroundStyle(good ? Theme.ink : bad)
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
