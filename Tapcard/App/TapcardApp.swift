import SwiftUI
import GoogleSignIn

@main
struct TapcardApp: App {
    @State private var account = AccountStore()
    @State private var planner = PlannerStore()
    @State private var updates = UpdateChecker()
    @Environment(\.scenePhase) private var scenePhase
    @AppStorage(AppAppearance.storageKey) private var appearance: AppAppearance = .standard

    /// Matches RootView's routing: the welcome screen shows when neither holds.
    private var shownAppearance: AppAppearance {
        appearance.shown(signedOut: !account.isSignedIn && !account.needsBiometricUnlock)
    }

    var body: some Scene {
        WindowGroup {
            Group {
                if updates.isRequired {
                    UpdateRequiredView(storeURL: updates.storeURL)
                } else {
                    RootView()
                }
            }
                // A newer version on the App Store must be installed before use.
                .task(id: scenePhase) { if scenePhase == .active { await updates.check() } }
                // Very large text is capped so every screen still fits the iPhone.
                // The modifier stops at sheets; TextSizeCap covers those too.
                .dynamicTypeSize(...DynamicTypeSize.xxxLarge)
                .background(TextSizeCap())
                .environment(account)
                .environment(updates)
                .environment(planner)
                .environment(VoiceLaunch.shared)
                .tint(Theme.primary)
                .onOpenURL { url in GIDSignIn.sharedInstance.handle(url) }
                // Settings → Appearance: Light (the default), Dark or System.
                .preferredColorScheme(shownAppearance.colorScheme)
                .onAppear { shownAppearance.applyToWindows() }
                .onChange(of: shownAppearance) { _, new in new.applyToWindows() }
        }
    }
}

/// Caps Dynamic Type on the app's window scene, so sheets and full-screen
/// covers (sign in, card editor, contact form) get the same limit as the tabs.
/// SwiftUI's own modifier and the window's maximum both stop at a sheet.
private struct TextSizeCap: UIViewRepresentable {
    final class CapView: UIView {
        private static let limit = UIContentSizeCategory.extraExtraExtraLarge

        override init(frame: CGRect) {
            super.init(frame: frame)
            isUserInteractionEnabled = false
            NotificationCenter.default.addObserver(self, selector: #selector(apply),
                                                   name: UIContentSizeCategory.didChangeNotification, object: nil)
        }
        required init?(coder: NSCoder) { fatalError("init(coder:) is not used") }

        override func didMoveToWindow() {
            super.didMoveToWindow()
            apply()
        }

        /// Reads the iPhone's own setting, which the override doesn't change.
        @objc private func apply() {
            guard let scene = window?.windowScene else { return }
            if UIApplication.shared.preferredContentSizeCategory > Self.limit {
                scene.traitOverrides.preferredContentSizeCategory = Self.limit
            } else if scene.traitOverrides.contains(UITraitPreferredContentSizeCategory.self) {
                scene.traitOverrides.remove(UITraitPreferredContentSizeCategory.self)
            }
        }
    }
    func makeUIView(context: Context) -> CapView { CapView() }
    func updateUIView(_ uiView: CapView, context: Context) {}
}
