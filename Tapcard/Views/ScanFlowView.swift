import SwiftUI

/// Your own card, start to finish: scan (or type) → make it yours → save →
/// it's live. Nobody has to sign in until they save.
struct ScanFlowView: View {
    enum Start { case camera, typed, draft }

    @Environment(\.dismiss) private var dismiss
    @Environment(AccountStore.self) private var account
    var start: Start = .camera
    /// From the finished card: save a card someone gave you.
    var onScanContact: () -> Void = {}

    @State private var model = ScanViewModel()
    @State private var gate = SignInGate()
    @State private var showScanner = false
    @State private var started = false
    /// The account already has a card: update it, or publish another?
    @State private var existing: SavedCard?

    var body: some View {
        NavigationStack {
            Group {
                switch model.stage {
                case .idle:
                    startScreen
                case .recognizing:
                    progress("Reading your card…")
                case .review:
                    ReviewCardView(model: model, gate: gate) { await save() }
                case .submitting:
                    progress("Putting your card live…")
                case .done(let result):
                    CardResultView(result: result, card: model.card,
                                   onScanContact: { onScanContact(); dismiss() }) { dismiss() }
                }
            }
            .navigationTitle(title)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                if !isTerminal {
                    ToolbarItem(placement: .topBarLeading) {
                        Button("Cancel") { dismiss() }
                    }
                }
            }
            .fullScreenCover(isPresented: $showScanner) {
                CardScannerView(
                    onScan: { image in
                        showScanner = false
                        Task { await model.handleScanned(image: image) }
                    },
                    onCancel: { showScanner = false }
                )
                .ignoresSafeArea()
            }
        }
        .signInGate(gate)
        .interactiveDismissDisabled(model.stage == .submitting)
        .onAppear(perform: begin)
        .confirmationDialog("You already have a card", isPresented: Binding(
            get: { existing != nil }, set: { if !$0 { existing = nil } }), titleVisibility: .visible
        ) {
            if let card = existing {
                Button("Update my card") { Task { await model.update(card, in: account) } }
                Button("Make another card") { Task { await model.submit(into: account) } }
                Button("Cancel", role: .cancel) {}
            }
        } message: {
            Text("Your account has a card for \(existing?.fullName ?? ""). Update it with these details, or keep both?")
        }
    }

    private func begin() {
        guard !started else { return }
        started = true
        guard model.stage == .idle else { return }
        switch start {
        case .camera: showScanner = true
        case .typed: model.startManualEntry()
        case .draft: model.resumeDraft()
        }
    }

    private func save() async {
        let wasSignedOut = !account.isSignedIn
        guard await gate.signIn(for: .saveCard, account) else { return }
        // Their account's address, unless it's one of Apple's hidden ones.
        if model.card.email.trimmed.isEmpty, let email = account.email,
           !email.hasSuffix("@privaterelay.appleid.com") {
            model.card.email = email
        }
        if wasSignedOut, let card = await account.firstServerCard() {
            existing = card
            return
        }
        await model.submit(into: account)
    }

    private var title: String {
        switch model.stage {
        case .idle: "Make my card"
        case .recognizing: "Reading"
        case .review: "Your card"
        case .submitting: "Saving"
        case .done: ""
        }
    }

    private var isTerminal: Bool {
        if case .done = model.stage { return true }
        return false
    }

    /// Behind the camera: shown when it's closed without a photo.
    private var startScreen: some View {
        VStack(spacing: 24) {
            Spacer()
            MockBusinessCard(accent: Theme.solid)
                .rotationEffect(.degrees(-4))
                .overlay {
                    RoundedRectangle(cornerRadius: 20, style: .continuous)
                        .strokeBorder(Theme.ember, style: StrokeStyle(lineWidth: 2.5, dash: [10, 8]))
                        .padding(-20)
                }
                .padding(.bottom, 24)
                .accessibilityHidden(true)
            VStack(spacing: 8) {
                Text("Point your camera at your card")
                    .font(.title2.bold())
                Text("One photo is enough. It's read on your iPhone.")
                    .font(.subheadline)
                    .foregroundStyle(Theme.mutedForeground)
            }
            .multilineTextAlignment(.center)
            if let error = model.errorMessage {
                Label(error, systemImage: "exclamationmark.triangle.fill")
                    .font(.footnote).foregroundStyle(.red)
            }
            Spacer()
            VStack(spacing: 12) {
                Button { showScanner = true } label: { Label("Open camera", systemImage: "camera.viewfinder") }
                    .buttonStyle(EmberButtonStyle())
                Button { model.startManualEntry() } label: { Label("Type my details", systemImage: "keyboard") }
                    .buttonStyle(OutlineButtonStyle())
            }
        }
        .padding(24)
        .readableWidth(520)
        .background(Theme.background)
    }

    private func progress(_ message: String) -> some View {
        VStack(spacing: 18) {
            ProgressView().controlSize(.large)
            Text(message).font(.headline).foregroundStyle(Theme.mutedForeground)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Theme.background)
    }
}
