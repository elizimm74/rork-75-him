import SwiftUI

struct OnboardingHeader: View {
    let title: String
    /// Section index 0...3 and progress inside the section 0...1.
    let section: Int
    let progress: Double
    var dark: Bool = false
    var onBack: () -> Void

    var body: some View {
        ZStack {
            HStack {
                Button(action: { Haptics.tap(); onBack() }) {
                    Image(systemName: "chevron.left")
                        .font(.system(size: 15, weight: .semibold))
                        .foregroundStyle(dark ? .white : Theme.ink)
                        .frame(width: 40, height: 40)
                        .background(Circle().fill(dark ? AnyShapeStyle(.ultraThinMaterial) : AnyShapeStyle(Theme.card)))
                        .shadow(color: .black.opacity(dark ? 0 : 0.08), radius: 8, y: 2)
                }
                .buttonStyle(PressableStyle())
                Spacer()
            }
            VStack(spacing: 8) {
                Text(title)
                    .font(.serif(19))
                    .foregroundStyle(dark ? .white : Theme.ink)
                let total = min(1, (Double(section) + max(0.05, progress)) / 5)
                GeometryReader { geo in
                    ZStack(alignment: .leading) {
                        Capsule().fill((dark ? Color.white : Theme.ink).opacity(0.12))
                        Capsule().fill(dark ? Color.white : Theme.ink)
                            .frame(width: geo.size.width * total)
                    }
                }
                .frame(width: 120, height: 3)
                .animation(.easeInOut(duration: 0.4), value: progress)
            }
        }
        .padding(.horizontal, 16)
        .padding(.top, 6)
    }
}

/// Continue button pinned at the bottom of a question screen.
struct ContinueBar: View {
    var title: String = "Continue"
    var enabled: Bool
    var light: Bool = false
    var action: () -> Void

    var body: some View {
        Button {
            guard enabled else { return }
            Haptics.tap()
            action()
        } label: {
            Text(title)
        }
        .buttonStyle(PrimaryButtonStyle(enabled: enabled, light: light))
        .animation(.easeInOut(duration: 0.2), value: enabled)
        .padding(.bottom, 12)
    }
}

/// White card with a cut-out photo on top and a radio label at the bottom (goal, plan, body, dream, diet).
struct CutoutOptionCard: View {
    let title: String
    let image: String
    var fallback: String? = nil
    var symbol: String? = nil
    var grayscale = false
    var height: CGFloat = 200
    var imageInset: CGFloat = 8
    let selected: Bool
    var action: () -> Void

    var body: some View {
        Button {
            Haptics.select()
            action()
        } label: {
            HStack(spacing: 14) {
                CutoutView(name: image, fallback: fallback, symbol: symbol, grayscale: grayscale, fallbackRadius: 14)
                    .frame(width: 76, height: 76)
                    .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
                Text(title)
                    .font(.system(size: 17, weight: selected ? .semibold : .medium))
                    .foregroundStyle(selected ? Theme.ink : Theme.ink.opacity(0.6))
                    .multilineTextAlignment(.leading)
                    .lineLimit(2)
                Spacer(minLength: 0)
                CheckCircle(checked: selected, size: 28)
            }
            .padding(.horizontal, 12)
            .frame(height: 96)
            .cardStyle(radius: 30, selected: selected)
        }
        .buttonStyle(PressableStyle())
    }
}

/// Full-bleed photo tile with a white label and a small check (workouts, day, special).
struct PhotoTile: View {
    let title: String
    let image: String
    var height: CGFloat
    let selected: Bool
    var action: () -> Void

    var body: some View {
        Button {
            Haptics.select()
            action()
        } label: {
            PhotoView(name: image)
                .frame(height: height)
                .overlay(alignment: .bottom) {
                    LinearGradient(colors: [.clear, .black.opacity(0.55)], startPoint: .center, endPoint: .bottom)
                }
                .overlay(alignment: .bottomLeading) {
                    Text(title)
                        .font(.system(size: 14, weight: .medium))
                        .foregroundStyle(.white)
                        .padding(12)
                }
                .overlay(alignment: .topTrailing) {
                    ZStack {
                        Circle().fill(.white.opacity(selected ? 0.95 : 0.25))
                        Circle().strokeBorder(.white.opacity(0.7), lineWidth: 1)
                        Image(systemName: "checkmark")
                            .font(.system(size: 11, weight: .bold))
                            .foregroundStyle(Theme.onInk)
                            .opacity(selected ? 1 : 0)
                    }
                    .frame(width: 24, height: 24)
                    .padding(10)
                    .scaleEffect(selected ? 1.08 : 1)
                    .animation(.spring(duration: 0.3, bounce: 0.5), value: selected)
                }
                .clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: 20, style: .continuous)
                        .strokeBorder(Theme.ink, lineWidth: selected ? 2.5 : 0)
                )
                .shadow(color: .black.opacity(0.08), radius: 8, y: 4)
        }
        .buttonStyle(PressableStyle())
    }
}

/// Frosted pill row: selected is black with a check (sleep, water).
struct PillOption: View {
    let title: String
    let selected: Bool
    var action: () -> Void

    var body: some View {
        Button {
            Haptics.select()
            action()
        } label: {
            HStack {
                Text(title)
                    .font(.system(size: 15, weight: .medium))
                Spacer()
                if selected {
                    Image(systemName: "checkmark")
                        .font(.system(size: 13, weight: .semibold))
                        .transition(.scale.combined(with: .opacity))
                }
            }
            .foregroundStyle(selected ? Theme.onInk : Theme.ink)
            .padding(.horizontal, 18)
            .frame(height: 50)
            .background {
                RoundedRectangle(cornerRadius: 22, style: .continuous)
                    .fill(selected ? AnyShapeStyle(Theme.ink) : AnyShapeStyle(Theme.card))
            }
            .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 22, style: .continuous))
            .shadow(color: .black.opacity(0.06), radius: 8, y: 3)
        }
        .buttonStyle(PressableStyle())
        .animation(.easeInOut(duration: 0.2), value: selected)
    }
}

struct RadioRow: View {
    let title: String
    let selected: Bool
    var action: () -> Void

    var body: some View {
        Button {
            Haptics.select()
            action()
        } label: {
            HStack(spacing: 12) {
                CheckCircle(checked: selected, size: 26)
                Text(title)
                    .font(.system(size: 15, weight: selected ? .semibold : .regular))
                    .foregroundStyle(Theme.ink)
                Spacer()
            }
            .padding(.horizontal, 18)
            .frame(height: 50)
            .cardStyle(radius: 25, selected: selected)
        }
        .buttonStyle(PressableStyle())
        .animation(.spring(duration: 0.25), value: selected)
    }
}

/// Segmented unit toggle used under the rulers (cm / ft, kg / lbs).
struct UnitToggle: View {
    let left: String
    let right: String
    @Binding var rightSelected: Bool

    var body: some View {
        HStack(spacing: 2) {
            unit(left, selected: !rightSelected) { rightSelected = false }
            unit(right, selected: rightSelected) { rightSelected = true }
        }
        .padding(3)
        .background(Capsule().fill(Theme.card))
        .shadow(color: .black.opacity(0.06), radius: 8, y: 2)
    }

    private func unit(_ title: String, selected: Bool, action: @escaping () -> Void) -> some View {
        Button {
            Haptics.select()
            withAnimation(.spring(duration: 0.25)) { action() }
        } label: {
            Text(title)
                .font(.system(size: 13, weight: .semibold))
                .foregroundStyle(selected ? Theme.ink : Theme.muted)
                .frame(width: 44, height: 30)
                .background(Capsule().fill(selected ? Theme.canvas : .clear))
        }
        .buttonStyle(.plain)
    }
}

/// Horizontal tick ruler that snaps to integer values.
struct RulerPicker: View {
    @Binding var value: Int
    let range: ClosedRange<Int>
    var tickSpacing: CGFloat = 10

    @State private var scrolled: Int?

    var body: some View {
        GeometryReader { geo in
            ScrollView(.horizontal, showsIndicators: false) {
                LazyHStack(spacing: 0) {
                    ForEach(Array(range), id: \.self) { i in
                        Rectangle()
                            .fill(Theme.ink.opacity(i % 5 == 0 ? 0.9 : 0.35))
                            .frame(width: i % 5 == 0 ? 1.6 : 1, height: i % 5 == 0 ? 34 : 22)
                            .frame(width: tickSpacing, height: 44)
                            .id(i)
                    }
                }
                .scrollTargetLayout()
            }
            .contentMargins(.horizontal, geo.size.width / 2 - tickSpacing / 2, for: .scrollContent)
            .scrollTargetBehavior(.viewAligned)
            .scrollPosition(id: $scrolled, anchor: .center)
            .overlay {
                Capsule().fill(Theme.ink).frame(width: 3, height: 46)
                    .allowsHitTesting(false)
            }
            .mask(
                LinearGradient(stops: [.init(color: .clear, location: 0), .init(color: .black, location: 0.2),
                                       .init(color: .black, location: 0.8), .init(color: .clear, location: 1)],
                               startPoint: .leading, endPoint: .trailing)
            )
        }
        .frame(height: 50)
        .onAppear { scrolled = value }
        .onChange(of: scrolled) { _, new in
            if let new, new != value {
                value = new
                Haptics.select()
            }
        }
        .onChange(of: value) { _, new in
            if scrolled != new { scrolled = new }
        }
    }
}

/// Vertical tick ruler that snaps to integer values, with the number beside the centre mark.
struct VerticalRulerPicker: View {
    @Binding var value: Int
    let range: ClosedRange<Int>
    var height: CGFloat = 340
    var tickSpacing: CGFloat = 22

    @State private var scrolled: Int?

    var body: some View {
        ScrollView(.vertical, showsIndicators: false) {
            LazyVStack(spacing: 0) {
                ForEach(Array(range.reversed()), id: \.self) { i in
                    Rectangle()
                        .fill(Theme.ink.opacity(i % 5 == 0 ? 0.9 : 0.35))
                        .frame(width: i % 5 == 0 ? 46 : 28, height: i % 5 == 0 ? 1.6 : 1)
                        .frame(maxWidth: .infinity)
                        .overlay(alignment: .center) {
                            if i % 5 == 0 {
                                Text("\(i)").font(.system(size: 13, weight: .medium))
                                    .foregroundStyle(Theme.muted).offset(x: 52)
                            }
                        }
                    .frame(height: tickSpacing)
                    .id(i)
                }
            }
            .scrollTargetLayout()
        }
        .contentMargins(.vertical, height / 2 - tickSpacing / 2, for: .scrollContent)
        .scrollTargetBehavior(.viewAligned)
        .scrollPosition(id: $scrolled, anchor: .center)
        .frame(height: height)
        .overlay {
            Capsule().fill(Theme.ink).frame(width: 64, height: 3)
                .allowsHitTesting(false)
        }
        .mask(
            LinearGradient(stops: [.init(color: .clear, location: 0), .init(color: .black, location: 0.22),
                                   .init(color: .black, location: 0.78), .init(color: .clear, location: 1)],
                           startPoint: .top, endPoint: .bottom)
        )
        .onAppear { scrolled = value }
        .onChange(of: scrolled) { _, new in
            if let new, new != value {
                value = new
                Haptics.select()
            }
        }
        .onChange(of: value) { _, new in
            if scrolled != new { scrolled = new }
        }
    }
}

/// Scrollable question screen: header, headline, content, sticky Continue.
struct QuestionScreen<Content: View>: View {
    let header: OnboardingHeader
    let headline: String
    var continueEnabled: Bool
    var continueTitle = "Continue"
    var onContinue: () -> Void
    @ViewBuilder var content: () -> Content

    var body: some View {
        VStack(spacing: 0) {
            header
            ScrollView(showsIndicators: false) {
                VStack(spacing: 24) {
                    Headline(headline, size: 31)
                        .padding(.horizontal, 28)
                        .padding(.top, 22)
                    content()
                }
                .padding(.bottom, 110)
            }
        }
        .overlay(alignment: .bottom) {
            ContinueBar(title: continueTitle, enabled: continueEnabled, action: onContinue)
        }
    }
}


/// The one answer format used by every choice question: thumbnail, title, check circle.
struct OptionRow: View {
    let title: String
    var image: String? = nil
    var fallback: String? = nil
    var symbol: String? = nil
    var subtitle: String? = nil
    let selected: Bool
    var action: () -> Void

    var body: some View {
        Button {
            Haptics.select()
            action()
        } label: {
            HStack(spacing: 14) {
                thumb
                    .frame(width: 60, height: 60)
                    .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
                VStack(alignment: .leading, spacing: 3) {
                    Text(title)
                        .font(.system(size: 17, weight: selected ? .semibold : .medium))
                        .foregroundStyle(selected ? Theme.ink : Theme.ink.opacity(0.65))
                        .multilineTextAlignment(.leading)
                        .lineLimit(2)
                    if let subtitle {
                        Text(subtitle).font(.system(size: 12.5)).foregroundStyle(Theme.muted)
                            .multilineTextAlignment(.leading).lineLimit(2)
                    }
                }
                Spacer(minLength: 0)
                CheckCircle(checked: selected, size: 26)
            }
            .padding(.horizontal, 12)
            .frame(height: 80)
            .cardStyle(radius: 26, selected: selected)
        }
        .buttonStyle(PressableStyle())
    }

    @ViewBuilder private var thumb: some View {
        if let image, AssetLookup.image(image) != nil || (fallback.map { AssetLookup.image($0) != nil } ?? false) {
            PhotoView(name: image, fallback: fallback)
        } else {
            ZStack {
                Color.white.opacity(0.06)
                Image(systemName: symbol ?? "ellipsis")
                    .font(.system(size: 22, weight: .regular))
                    .foregroundStyle(Theme.muted)
            }
        }
    }
}

/// One shared layout for every choice question: list of identical rows.
struct OptionList<Content: View>: View {
    @ViewBuilder var content: () -> Content
    var body: some View {
        VStack(spacing: 10) { content() }
            .padding(.horizontal, 20)
    }
}
