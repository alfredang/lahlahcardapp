import SwiftUI

/// The card as people will see it, filled in from the scan. Every line on it
/// is typed in place; "Make it yours" adds the photo, banner, AI bio and
/// design; Save stays at the bottom of the screen.
struct ReviewCardView: View {
    @Environment(AccountStore.self) private var account
    @Bindable var model: ScanViewModel
    let gate: SignInGate
    let save: () async -> Void

    @State private var bio = BioWriter()
    @FocusState private var focusedField: CardField?

    var body: some View {
        ScrollViewReader { proxy in
            Form {
                Group {
                    Section {
                        CardPreviewView(editing: $model.card, ctaTitle: "Save Contact")
                            .listRowInsets(EdgeInsets())
                            .listRowBackground(Color.clear)
                    } footer: {
                        Text("Tap anything on the card to change it.")
                            .frame(maxWidth: .infinity)
                            .multilineTextAlignment(.center)
                    }

                    Section {
                        CardStudio(card: $model.card, isWritingBio: bio.isWriting, writeBio: writeBio) {
                            withAnimation { proxy.scrollTo(CardFormFields.designID, anchor: .top) }
                        }
                        .listRowInsets(EdgeInsets())
                        .listRowBackground(Color.clear)
                    } header: {
                        Text("Make it yours")
                    }

                    CardFormFields(card: $model.card, focus: $focusedField,
                                   isWritingBio: bio.isWriting, writeBio: writeBio)
                }
                .listRowBackground(Theme.surface)
            }
            .emberList()
            .scrollDismissesKeyboard(.interactively)
        }
        .safeAreaInset(edge: .bottom) { saveBar }
        .bioWriterAlert(bio)
        // Closing the app or the sign-in sheet never loses the card.
        .onChange(of: model.card, initial: true) { _, card in CardDraft.save(card) }
    }

    private var saveBar: some View {
        VStack(spacing: 8) {
            if let error = model.errorMessage {
                Label(error, systemImage: "exclamationmark.triangle.fill")
                    .font(.footnote.weight(.medium))
                    .foregroundStyle(.red)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
            Button {
                focusedField = nil
                if model.card.fullName.trimmed.isEmpty {
                    model.errorMessage = "Add your name first."
                    focusedField = .fullName
                } else {
                    model.errorMessage = nil
                    Task { await save() }
                }
            } label: {
                Text("Save my card")
            }
            .buttonStyle(EmberButtonStyle())
            .accessibilityIdentifier("saveMyCard")
        }
        .padding(.horizontal, 20)
        .padding(.vertical, 12)
        .readableWidth(520)
        .background(.bar)
    }

    private func writeBio() {
        Task {
            await bio.write(into: $model.card, account: account) { await gate.signIn(for: .writeBio, account) }
        }
    }
}
