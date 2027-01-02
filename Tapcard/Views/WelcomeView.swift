import SwiftUI

/// The first screen. People use the app straight away: scan their card or
/// type it in, see it finished, and sign in only when they save. Light by
/// default, see `AppAppearance.shown(signedOut:)`.
struct WelcomeView: View {
    @Environment(AccountStore.self) private var account
    /// Starts making a card or saving someone else's (RootView runs it, so it
    /// carries on when signing in replaces this screen).
    let start: (ScanKind) -> Void
    let signIn: () -> Void

    @State private var hasDraft = false

    var body: some View {
        VStack(spacing: 0) {
            HeroBanner()
                .overlay(alignment: .top) { topBar }
                .clipShape(UnevenRoundedRectangle(bottomLeadingRadius: 36, bottomTrailingRadius: 36,
                                                  style: .continuous))
                .ignoresSafeArea(edges: .top)
                .frame(minHeight: 180)

            VStack(spacing: 20) {
                if let notice = account.sessionNotice { noticeRow(notice) }
                pitch
                actions
            }
            .padding(.horizontal, 24)
            .padding(.top, 24)
            .padding(.bottom, 12)
            .readableWidth(520)
            .layoutPriority(1)
        }
        .background(Theme.background.ignoresSafeArea())
        .onAppear { hasDraft = CardDraft.load() != nil }
    }

    private var topBar: some View {
        HStack {
            Text("LahLah Card")
                .font(.system(.headline, design: .rounded, weight: .bold))
                .accessibilityAddTraits(.isHeader)
            Spacer()
            Button("Sign in", action: signIn)
                .font(.subheadline.weight(.semibold))
                .padding(.horizontal, 16)
                .frame(minHeight: 36)
                .background(.black.opacity(0.18), in: Capsule())
                .contentShape(Rectangle())
        }
        .foregroundStyle(.white)
        .padding(.horizontal, 24)
        .safeAreaPadding(.top)
        .padding(.top, 8)
    }

    private var pitch: some View {
        VStack(spacing: 8) {
            Text("Your business card,\nnow digital.")
                .font(.system(.largeTitle, design: .rounded, weight: .heavy))
                .foregroundStyle(Theme.foreground)
            Text("Point your camera at your card. We do the rest. It's free.")
                .font(.body)
                .foregroundStyle(Theme.mutedForeground)
        }
        .multilineTextAlignment(.center)
        .fixedSize(horizontal: false, vertical: true)
        .minimumScaleFactor(0.8)
    }

    private var actions: some View {
        VStack(spacing: 12) {
            Button { start(hasDraft ? .draft : .own) } label: {
                Label(hasDraft ? "Continue my card" : "Scan my business card",
                      systemImage: hasDraft ? "person.crop.rectangle" : "camera.viewfinder")
            }
            .buttonStyle(EmberButtonStyle())

            Button { start(.typed) } label: {
                Label("Type my details", systemImage: "keyboard")
            }
            .buttonStyle(OutlineButtonStyle())

            Button { start(.contact) } label: {
                Label("Save a card someone gave me", systemImage: "person.crop.circle.badge.plus")
                    .font(.subheadline.weight(.semibold))
                    .frame(maxWidth: .infinity, minHeight: 44)
            }
            .foregroundStyle(Theme.primary)
        }
    }

    private func noticeRow(_ notice: String) -> some View {
        Label(notice, systemImage: "lock.rotation")
            .font(.footnote.weight(.medium))
            .foregroundStyle(Theme.foreground)
            .padding(12)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(Theme.ember.opacity(0.16),
                        in: RoundedRectangle(cornerRadius: Theme.radius, style: .continuous))
    }
}
