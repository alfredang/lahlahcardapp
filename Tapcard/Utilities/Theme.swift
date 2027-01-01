import SwiftUI

/// LahLah Ember, the look the LahLah apps share: warm paper, white cards, dark ink and one ember
/// accent, with a warm dark version. Which one shows follows Settings → Appearance.
/// The 20 card designs are not part of it: they are the owner's published look (see `CardTheme`).
enum Theme {
    // Neutrals
    static let background = Color(light: "#F3F1EB", dark: "#1C1B19")
    static let surface = Color(light: "#FFFFFF", dark: "#2D2B28")
    static let surface2 = Color(light: "#FCFBF8", dark: "#383530")
    static let foreground = Color(light: "#1C1B19", dark: "#F3F1EB")
    static let mutedForeground = Color(light: "#6B6961", dark: "#B3AFA5")
    static let border = Color(light: "#E4E0D6", dark: "#45423D")

    // Brand
    /// Ember for text, icons and controls: deeper in light, so it stays readable when small.
    static let primary = Color(light: "#B24A18", dark: "#F2935F")
    /// The brand ember, for fills, with `onEmber` text. The same in light and dark.
    static let ember = Color(hex: "#E8743B")
    static let onEmber = Color(hex: "#1C1B19")
    /// A deep ember fill that carries white text in light and dark.
    static let solid = Color(hex: "#B24A18")
    static let success = Color(light: "#259D65", dark: "#3BC283")

    /// The light palette, fixed. Card designs are the owner's published look
    /// and must not change with the app's appearance.
    enum Light {
        static let foreground = Color(hex: "#19112D")
        static let mutedForeground = Color(hex: "#655C7A")
        static let border = Color(hex: "#E4DDEE")
    }

    /// Ember banner for full-width artwork with large white text.
    static let banner = LinearGradient(
        colors: [Color(hex: "#D9632B"), Color(hex: "#9E3D0F")],
        startPoint: .topLeading, endPoint: .bottomTrailing
    )

    /// The default corner radius.
    static let radius: CGFloat = 14
}

// ─── Reusable chrome ─────────────────────────────────────────────

/// A raised card: white, hairline border, soft shadow.
struct SurfaceCard: ViewModifier {
    func body(content: Content) -> some View {
        content
            .background(Theme.surface,
                        in: RoundedRectangle(cornerRadius: Theme.radius, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: Theme.radius, style: .continuous)
                    .stroke(Theme.border, lineWidth: 1)
            )
            .shadow(color: .black.opacity(0.05), radius: 10, y: 4)
    }
}

/// The main action: ember fill with dark ink text, as in every LahLah app.
struct EmberButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.headline)
            .foregroundStyle(Theme.onEmber)
            .frame(maxWidth: .infinity)
            .frame(height: 50)
            .background(Theme.ember,
                        in: RoundedRectangle(cornerRadius: Theme.radius, style: .continuous))
            .opacity(configuration.isPressed ? 0.9 : 1)
    }
}

/// The second action: white with a hairline border.
struct OutlineButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.headline)
            .foregroundStyle(Theme.foreground)
            .frame(maxWidth: .infinity)
            .frame(height: 50)
            .background(configuration.isPressed ? Theme.surface2 : Theme.surface,
                        in: RoundedRectangle(cornerRadius: Theme.radius, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: Theme.radius, style: .continuous)
                    .stroke(Theme.border, lineWidth: 1)
            )
    }
}

extension View {
    /// Wrap in a raised card.
    func surfaceCard() -> some View { modifier(SurfaceCard()) }

    /// The page backdrop for the welcome and sign-in screens.
    func tapcardBackground() -> some View {
        background(Theme.background.ignoresSafeArea())
    }

    func emberList() -> some View { modifier(EmberList()) }

    /// Keeps content a comfortable width and centred on iPad. No effect on iPhone.
    func readableWidth(_ width: CGFloat = 700) -> some View {
        frame(maxWidth: width).frame(maxWidth: .infinity)
    }
}

/// A list or form on warm paper, kept to a comfortable width and centred on iPad.
private struct EmberList: ViewModifier {
    @State private var width: CGFloat = 0
    @Environment(\.horizontalSizeClass) private var sizeClass

    func body(content: Content) -> some View {
        content
            .contentMargins(.horizontal, sizeClass == .regular ? max(20, (width - 700) / 2) : nil, for: .scrollContent)
            .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { width = $0 }
            .scrollContentBackground(.hidden)
            .background(Theme.background)
    }
}

/// "LahLah Card" wordmark.
struct Wordmark: View {
    let text: String
    var font: Font = .system(size: 40, weight: .bold, design: .rounded)

    var body: some View {
        Text(text)
            .font(font)
            .foregroundStyle(Theme.foreground)
    }
}

extension Color {
    /// A colour that follows the app's appearance.
    init(light: String, dark: String) {
        self.init(uiColor: UIColor { traits in
            UIColor(Color(hex: traits.userInterfaceStyle == .dark ? dark : light))
        })
    }
}

/// Settings → Appearance. Kept on the device; "System" follows the iPhone.
enum AppAppearance: String, CaseIterable, Identifiable {
    case system, light, dark

    static let storageKey = "tapcard.appearance"
    /// What anyone who never chose sees.
    static let standard = AppAppearance.light

    var id: Self { self }

    var label: String {
        switch self {
        case .system: "System"
        case .light: "Light"
        case .dark: "Dark"
        }
    }

    /// What to show now. The welcome and sign-in screens are light unless the
    /// user picked Dark; "System" follows the iPhone only once signed in.
    func shown(signedOut: Bool) -> AppAppearance {
        self == .system && signedOut ? .light : self
    }

    var colorScheme: ColorScheme? {
        switch self {
        case .system: nil
        case .light: .light
        case .dark: .dark
        }
    }

    var interfaceStyle: UIUserInterfaceStyle {
        switch self {
        case .system: .unspecified
        case .light: .light
        case .dark: .dark
        }
    }

    /// Sheets and full-screen covers follow the window, so set it there too.
    @MainActor
    func applyToWindows() {
        for scene in UIApplication.shared.connectedScenes {
            guard let windowScene = scene as? UIWindowScene else { continue }
            for window in windowScene.windows { window.overrideUserInterfaceStyle = interfaceStyle }
        }
    }
}
