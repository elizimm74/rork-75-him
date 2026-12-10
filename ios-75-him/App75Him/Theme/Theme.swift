import SwiftUI
import CoreText

enum Theme {
    static let canvas = Color(red: 0.075, green: 0.075, blue: 0.08)
    static let card = Color(red: 0.125, green: 0.125, blue: 0.13)
    static let onInk = Color(red: 0.075, green: 0.075, blue: 0.08)
    static let ink = Color(red: 0.88, green: 0.87, blue: 0.84)
    static let muted = Color(red: 0.50, green: 0.50, blue: 0.49)
    static let hairline = Color.white.opacity(0.09)
    static let disabled = Color(red: 0.16, green: 0.16, blue: 0.165)
    static let sticky = Color(red: 0.72, green: 0.71, blue: 0.68)
    static let glow = Color(red: 0.93, green: 0.92, blue: 0.88)

    static func registerFonts() {
        for name in ["PlayfairDisplay", "PlayfairDisplay-Italic"] {
            guard let url = Bundle.main.url(forResource: name, withExtension: "ttf") else { continue }
            CTFontManagerRegisterFontsForURL(url as CFURL, .process, nil)
        }
    }
}

extension Font {
    /// The editorial serif used for every headline (Playfair Display).
    static func serif(_ size: CGFloat, weight: Font.Weight = .regular, italic: Bool = false) -> Font {
        var font = Font.system(size: size, weight: weight, design: .serif)
        if italic { font = font.italic() }
        return font
    }
}

/// Editorial headline: `*word*` is italic, `**word**` is bold.
/// Example: "What's *your* main **goal**?"
struct Headline: View {
    let text: String
    var size: CGFloat = 32
    var color: Color = Theme.ink
    var alignment: TextAlignment = .center

    init(_ text: String, size: CGFloat = 32, color: Color = Theme.ink, alignment: TextAlignment = .center) {
        self.text = text
        self.size = size
        self.color = color
        self.alignment = alignment
    }

    var body: some View {
        Headline.makeText(text, size: size)
            .foregroundStyle(color)
            .multilineTextAlignment(alignment)
            .lineSpacing(-2)
            .tracking(-0.6)
            .fixedSize(horizontal: false, vertical: true)
            .padding(.horizontal, 24)
            .frame(maxWidth: .infinity, alignment: alignment == .center ? .center : (alignment == .trailing ? .trailing : .leading))
    }

    static func makeText(_ text: String, size: CGFloat) -> Text {
        var result = Text(verbatim: "")
        var buffer = ""
        var bold = false
        var italic = false
        var chars = Array(text)
        var i = 0
        func flush() {
            guard !buffer.isEmpty else { return }
            let piece = Text(verbatim: buffer).font(.serif(size, weight: bold ? .bold : .regular, italic: italic))
            result = Text("\(result)\(piece)")
            buffer = ""
        }
        while i < chars.count {
            if chars[i] == "*" {
                flush()
                if i + 1 < chars.count && chars[i + 1] == "*" {
                    bold.toggle(); i += 2
                } else {
                    italic.toggle(); i += 1
                }
                continue
            }
            buffer.append(chars[i]); i += 1
        }
        flush()
        chars.removeAll()
        return result
    }
}

// MARK: - Buttons

struct PrimaryButtonStyle: ButtonStyle {
    var enabled: Bool = true
    var light: Bool = false
    var fullWidth: Bool = false

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.system(size: 17, weight: .semibold))
            .foregroundStyle(enabled ? Theme.onInk : Color.white.opacity(0.28))
            .padding(.horizontal, 32)
            .frame(maxWidth: fullWidth ? .infinity : nil)
            .frame(height: 54)
            .background {
                Capsule()
                    .fill(enabled
                          ? (light ? AnyShapeStyle(Theme.card)
                                   : AnyShapeStyle(LinearGradient(colors: [Color(white: 0.93), Color(white: 0.80)], startPoint: .top, endPoint: .bottom)))
                          : AnyShapeStyle(Theme.disabled))
            }
            .shadow(color: .black.opacity(0), radius: 0)
            .scaleEffect(configuration.isPressed ? 0.96 : 1)
            .animation(.spring(duration: 0.25), value: configuration.isPressed)
    }
}

struct PressableStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed ? 0.97 : 1)
            .animation(.spring(duration: 0.25), value: configuration.isPressed)
    }
}

struct CircleIconButton: View {
    let systemName: String
    var action: () -> Void
    var body: some View {
        Button(action: action) {
            Image(systemName: systemName)
                .font(.system(size: 15, weight: .semibold))
                .foregroundStyle(Theme.ink)
                .frame(width: 40, height: 40)
                .background(Circle().fill(Theme.card))
                .shadow(color: .black.opacity(0.08), radius: 8, y: 2)
        }
        .buttonStyle(PressableStyle())
    }
}

/// Black filled circle with a white check, or an empty grey ring.
struct CheckCircle: View {
    var checked: Bool
    var size: CGFloat = 26
    var body: some View {
        ZStack {
            Circle().strokeBorder(Color.white.opacity(0.18), lineWidth: 1.5)
                .background(Circle().fill(Theme.card))
                .opacity(checked ? 0 : 1)
            Circle().fill(Theme.ink).opacity(checked ? 1 : 0)
            Image(systemName: "checkmark")
                .font(.system(size: size * 0.45, weight: .bold))
                .foregroundStyle(Theme.onInk)
                .opacity(checked ? 1 : 0)
                .scaleEffect(checked ? 1 : 0.4)
        }
        .frame(width: size, height: size)
        .animation(.spring(duration: 0.3, bounce: 0.4), value: checked)
    }
}

extension View {
    func cardStyle(radius: CGFloat = 28, selected: Bool = false) -> some View {
        self
            .background(RoundedRectangle(cornerRadius: radius, style: .continuous).fill(Theme.card))
            .overlay(
                RoundedRectangle(cornerRadius: radius, style: .continuous)
                    .strokeBorder(selected ? Theme.ink.opacity(0.55) : Theme.hairline, lineWidth: selected ? 1.5 : 1)
            )
            .shadow(color: .black.opacity(0.03), radius: 6, y: 2)
    }
}

enum Haptics {
    static func tap() { UIImpactFeedbackGenerator(style: .light).impactOccurred() }
    static func select() { UISelectionFeedbackGenerator().selectionChanged() }
    static func success() { UINotificationFeedbackGenerator().notificationOccurred(.success) }
}
