import SwiftUI
import GoogleSignIn

@main
struct TapcardApp: App {
    @State private var account = AccountStore()
    @State private var planner = PlannerStore()
    @State private var updates = UpdateChecker()
    @Environment(\.scenePhase) private var scenePhase
    @AppStorage(AppAppearance.storageKey) private var appearance: AppAppearance = .light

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
                .dynamicTypeSize(...DynamicTypeSize.xxxLarge)
                .environment(account)
                .environment(planner)
                .environment(VoiceLaunch.shared)
                .tint(Theme.primary)
                .onOpenURL { url in GIDSignIn.sharedInstance.handle(url) }
                // Settings → Appearance: System (the default), Light or Dark.
                .preferredColorScheme(shownAppearance.colorScheme)
                .onAppear { shownAppearance.applyToWindows() }
                .onChange(of: shownAppearance) { _, new in new.applyToWindows() }
        }
    }
}
