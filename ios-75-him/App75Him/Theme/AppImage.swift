import SwiftUI

/// Full-bleed photo from the asset catalog. Falls back to another asset, then to a deep charcoal tile
/// (keeps white text readable) until a real photo is added under this name.
struct PhotoView: View {
    let name: String
    var fallback: String? = nil
    var grayscale: Bool = false

    var body: some View {
        GeometryReader { geo in
            Group {
                if let ui = AssetLookup.image(name) ?? fallback.flatMap(AssetLookup.image) {
                    Image(uiImage: ui)
                        .resizable()
                        .scaledToFill()
                        .grayscale(grayscale ? 1 : 0)
                } else {
                    ZStack {
                        Color(white: 0.3)
                        Image(systemName: "ellipsis")
                            .font(.system(size: max(min(geo.size.width, geo.size.height) * 0.3, 18), weight: .regular))
                            .foregroundStyle(.white.opacity(0.55))
                    }
                }
            }
            .frame(width: geo.size.width, height: geo.size.height)
            .clipped()
        }
    }
}

/// A transparent cut-out (object or person on no background).
/// When the cut-out isn't available yet, it shows the fallback photo clipped to a rounded card.
struct CutoutView: View {
    let name: String
    var fallback: String? = nil
    var symbol: String? = nil
    var grayscale: Bool = false
    var fallbackRadius: CGFloat = 18

    var body: some View {
        if let ui = AssetLookup.image(name) {
            Image(uiImage: ui)
                .resizable()
                .scaledToFit()
                .grayscale(grayscale ? 1 : 0)
        } else if let fallback, AssetLookup.image(fallback) != nil {
            PhotoView(name: fallback, grayscale: grayscale)
                .clipShape(RoundedRectangle(cornerRadius: fallbackRadius, style: .continuous))
                .shadow(color: .black.opacity(0.15), radius: 10, y: 6)
        } else if let symbol {
            Image(systemName: symbol)
                .resizable()
                .scaledToFit()
                .foregroundStyle(Color(red: 0.84, green: 0.76, blue: 0.66))
                .padding(18)
        } else {
            Color.clear
        }
    }
}

enum AssetLookup {
    @MainActor private static var cache: [String: UIImage] = [:]
    @MainActor private static var missing: Set<String> = []

    @MainActor static func image(_ name: String) -> UIImage? {
        if let hit = cache[name] { return hit }
        if missing.contains(name) { return nil }
        if let ui = UIImage(named: name) {
            cache[name] = ui
            return ui
        }
        missing.insert(name)
        return nil
    }
}
