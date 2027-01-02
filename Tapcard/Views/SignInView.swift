import SwiftUI

/// Why the app is asking to sign in; decides the sheet's wording.
enum SignInReason: String, Identifiable {
    case signIn, saveCard, saveContact, writeBio
    var id: String { rawValue }

    var title: String {
        switch self {
        case .signIn: "Welcome back"
        case .saveCard: "Save your card"
        case .saveContact: "Save this contact"
        case .writeBio: "Write your bio with AI"
        }
    }

    var subtitle: String {
        switch self {
        case .signIn: "Your cards and contacts are waiting for you."
        case .saveCard: "Sign in and your card goes live. It stays in your account, on any phone and on the web."
        case .saveContact: "Sign in to keep your contacts safe, on any phone and on the web."
        case .writeBio: "Sign in and we'll write it from your name, job and company."
        }
    }
}

/// Asks for sign-in only when something has to be saved, then lets the caller
/// carry on: `guard await gate.signIn(for: .saveCard, account) else { return }`.
@MainActor
@Observable
final class SignInGate {
    fileprivate var reason: SignInReason?
    @ObservationIgnored private var waiting: CheckedContinuation<Void, Never>?

    func signIn(for reason: SignInReason, _ account: AccountStore) async -> Bool {
        if account.isSignedIn { return true }
        guard waiting == nil else { return false }
        await withCheckedContinuation { continuation in
            waiting = continuation
            self.reason = reason
        }
        return account.isSignedIn
    }

    fileprivate func closed() {
        waiting?.resume()
        waiting = nil
    }
}

extension View {
    func signInGate(_ gate: SignInGate) -> some View { modifier(SignInGateSheet(gate: gate)) }
}

private struct SignInGateSheet: ViewModifier {
    @Bindable var gate: SignInGate

    func body(content: Content) -> some View {
        content.sheet(item: $gate.reason, onDismiss: gate.closed) { SignInView(reason: $0) }
    }
}

/// Sign-in and sign-up in one: every way in finds or creates the account.
/// In the order we prefer (user rule, 2 Jan 2027): Google, Apple, a code by
/// email, and a passkey last. A password is a backup only: it's asked for when
/// the server says a code can't be emailed (`APIError.codeUnavailable`). Face ID
/// comes before all of them, on the unlock screen (RootView).
struct SignInView: View {
    let reason: SignInReason

    @Environment(AccountStore.self) private var account
    @Environment(\.dismiss) private var dismiss

    private enum Way { case google, apple, email, passkey }
    private static let codeLength = 6

    @State private var email = ""
    @State private var code = ""
    @State private var codeSent = false
    @State private var usePassword = false
    @State private var password = ""
    @State private var busy: Way?
    @State private var errorMessage: String?
    @FocusState private var focus: Field?
    private enum Field { case email, code, password }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 24) {
                    header
                    if codeSent { codeStep } else { choices }
                    if let errorMessage {
                        Label(errorMessage, systemImage: "exclamationmark.triangle.fill")
                            .font(.footnote)
                            .foregroundStyle(.red)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .accessibilityIdentifier("signIn.error")
                    }
                    if !codeSent { terms }
                }
                .padding(.horizontal, 24)
                .padding(.bottom, 24)
                .readableWidth(480)
            }
            .scrollBounceBehavior(.basedOnSize)
            .scrollDismissesKeyboard(.interactively)
            .background(Theme.background)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button { dismiss() } label: { Image(systemName: "xmark") }
                        .tint(.primary)
                        .accessibilityLabel("Close")
                }
            }
        }
        .presentationDragIndicator(.visible)
        .interactiveDismissDisabled(busy != nil)
    }

    private var header: some View {
        VStack(spacing: 8) {
            if let icon = AboutView.appIconImage {
                Image(uiImage: icon)
                    .resizable()
                    .frame(width: 64, height: 64)
                    .clipShape(RoundedRectangle(cornerRadius: 15, style: .continuous))
                    .shadow(color: Theme.ember.opacity(0.25), radius: 12, y: 6)
                    .padding(.bottom, 8)
                    .accessibilityHidden(true)
            }
            Text(codeSent ? "Check your email" : reason.title)
                .font(.title.bold())
                .foregroundStyle(Theme.foreground)
                .accessibilityAddTraits(.isHeader)
            Text(codeSent ? "Enter the 6-digit code we sent to \(email.trimmed)." : reason.subtitle)
                .font(.subheadline)
                .foregroundStyle(Theme.mutedForeground)
        }
        .multilineTextAlignment(.center)
        .fixedSize(horizontal: false, vertical: true)
    }

    // ─── Ways in ────────────────────────────────────────────────────────────

    private var choices: some View {
        VStack(spacing: 12) {
            if GoogleAuthService.isConfigured {
                Button { social(.google) } label: {
                    label("Continue with Google", busy: busy == .google) { GoogleGlyph().frame(width: 18, height: 18) }
                }
                .buttonStyle(OutlineButtonStyle())
            }
            Button { social(.apple) } label: {
                label("Continue with Apple", busy: busy == .apple) { Image(systemName: "apple.logo").font(.title3) }
            }
            .buttonStyle(AppleButtonStyle())

            HStack(spacing: 12) {
                Rectangle().fill(Theme.border).frame(height: 1)
                Text("or use your email").font(.footnote).foregroundStyle(Theme.mutedForeground).fixedSize()
                Rectangle().fill(Theme.border).frame(height: 1)
            }
            .padding(.vertical, 8)

            emailFields

            Button { passkey() } label: {
                label("Use a passkey", busy: busy == .passkey) { Image(systemName: "person.badge.key") }
                    .font(.subheadline.weight(.medium))
                    .frame(maxWidth: .infinity, minHeight: 44)
            }
            .foregroundStyle(Theme.primary)
        }
        .disabled(busy != nil)
    }

    @ViewBuilder
    private var emailFields: some View {
        TextField("Email", text: $email, prompt: Text("you@company.com").foregroundStyle(Theme.mutedForeground))
            .textContentType(.emailAddress)
            .keyboardType(.emailAddress)
            .textInputAutocapitalization(.never)
            .autocorrectionDisabled()
            .submitLabel(.send)
            .focused($focus, equals: .email)
            .onSubmit(sendCode)
            .modifier(InputChrome())
            .accessibilityLabel("Email")
        if usePassword {
            SecureField("Password", text: $password)
                .textContentType(.password)
                .submitLabel(.go)
                .focused($focus, equals: .password)
                .onSubmit(signInWithPassword)
                .modifier(InputChrome())
        }
        Button {
            if usePassword { signInWithPassword() } else { sendCode() }
        } label: {
            label(usePassword ? "Sign in" : "Email me a code", busy: busy == .email) { EmptyView() }
        }
        .buttonStyle(OutlineButtonStyle())
    }

    private func label(_ title: String, busy: Bool, @ViewBuilder icon: () -> some View) -> some View {
        HStack(spacing: 10) {
            if busy { ProgressView() } else { icon() }
            Text(title)
        }
    }

    private var codeStep: some View {
        VStack(spacing: 16) {
            TextField("123456", text: $code)
                .textContentType(.oneTimeCode)
                .keyboardType(.numberPad)
                .font(.title.monospacedDigit().weight(.semibold))
                .multilineTextAlignment(.center)
                .focused($focus, equals: .code)
                .modifier(InputChrome())
                .accessibilityLabel("6-digit code")
                .onChange(of: code) { _, new in
                    let digits = String(new.filter(\.isNumber).prefix(Self.codeLength))
                    if digits != new { code = digits; return }
                    // The last digit signs in; no button to press.
                    if digits.count == Self.codeLength { verify() }
                }
                .onAppear { focus = .code }
                .disabled(busy != nil)
            if busy == .email { ProgressView() }
            Button("Send a new code or use another email") {
                codeSent = false
                code = ""
                errorMessage = nil
            }
            .font(.footnote)
            .frame(minHeight: 44)
            .disabled(busy != nil)
        }
    }

    private var terms: some View {
        Text("By continuing you agree to our [Terms](\(Constants.termsURL.absoluteString)) and [Privacy Policy](\(Constants.privacyPolicyURL.absoluteString)).")
            .font(.caption)
            .foregroundStyle(Theme.mutedForeground)
            .multilineTextAlignment(.center)
    }

    // ─── Actions ────────────────────────────────────────────────────────────

    private func run(_ way: Way, _ work: @escaping @MainActor () async throws -> Void) {
        errorMessage = nil
        busy = way
        Task {
            do { try await work() } catch { errorMessage = error.localizedDescription }
            busy = nil
        }
    }

    private func finish(_ result: AuthResult) {
        account.startSession(result)
        dismiss()
    }

    private func social(_ way: Way) {
        run(way) {
            let google = way == .google
            switch google ? await GoogleAuthService.signIn() : await AppleAuthService.signIn() {
            case .cancelled: break
            case .failure(let message): throw APIError.server(message)
            case .success(let token, let name):
                finish(google ? try await TapcardAPI.googleSignIn(idToken: token, name: name)
                              : try await TapcardAPI.appleSignIn(identityToken: token, name: name))
            }
        }
    }

    private func sendCode() {
        guard email.trimmed.isValidEmail else {
            errorMessage = "Enter a valid email address."
            focus = .email
            return
        }
        run(.email) {
            do {
                _ = try await TapcardAPI.requestOtp(email: email.trimmed.lowercased())
                code = ""
                codeSent = true
            } catch APIError.codeUnavailable(let message) {
                usePassword = true
                focus = .password
                throw APIError.server(message)
            }
        }
    }

    private func signInWithPassword() {
        guard !password.isEmpty else { focus = .password; return }
        run(.email) { finish(try await TapcardAPI.login(email: email.trimmed.lowercased(), password: password)) }
    }

    private func verify() {
        run(.email) {
            do {
                finish(try await TapcardAPI.verifyOtp(email: email.trimmed.lowercased(), code: code, name: nil))
            } catch {
                code = ""
                throw error
            }
        }
    }

    private func passkey() {
        run(.passkey) {
            if let result = try await PasskeyService.signIn() { finish(result) }
        }
    }
}

/// Apple's own button colours: black on light, white on dark.
private struct AppleButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.headline)
            .foregroundStyle(Color(light: "#FFFFFF", dark: "#000000"))
            .frame(maxWidth: .infinity)
            .frame(height: 50)
            .background(Color(light: "#000000", dark: "#FFFFFF"),
                        in: RoundedRectangle(cornerRadius: Theme.radius, style: .continuous))
            .opacity(configuration.isPressed ? 0.85 : 1)
    }
}

/// A white field with a hairline border.
private struct InputChrome: ViewModifier {
    func body(content: Content) -> some View {
        content
            .padding(14)
            .background(Theme.surface, in: RoundedRectangle(cornerRadius: Theme.radius, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: Theme.radius, style: .continuous).stroke(Theme.border, lineWidth: 1))
    }
}
