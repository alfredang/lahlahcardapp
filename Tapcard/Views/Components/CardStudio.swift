import SwiftUI
import PhotosUI

/// Writes the short bio with AI into a card being edited, as on Android:
/// from the name, job title and company, by the backend.
@MainActor
@Observable
final class BioWriter {
    private(set) var isWriting = false
    var errorMessage: String?

    /// `signIn` is asked first when nobody is signed in; it says whether to go on.
    func write(into card: Binding<BusinessCard>, account: AccountStore,
               signIn: () async -> Bool = { false }) async {
        guard !isWriting else { return }
        guard !card.wrappedValue.fullName.trimmed.isEmpty else {
            errorMessage = "Add your name first, so the AI has something to write from."
            return
        }
        if !account.isSignedIn { guard await signIn() else { return } }
        guard let token = account.token else { return }
        isWriting = true
        defer { isWriting = false }
        do { card.wrappedValue.bio = try await TapcardAPI.writeBio(token: token, for: card.wrappedValue) }
        catch { errorMessage = error.localizedDescription }
    }
}

/// "Make it yours": the four things that turn plain details into a card worth
/// sharing, one tap each. Photo and banner can be drawn by Apple Intelligence
/// on iPhones that have it.
struct CardStudio: View {
    @Binding var card: BusinessCard
    let isWritingBio: Bool
    let writeBio: () -> Void
    let chooseDesign: () -> Void

    @State private var target: CardImageKind = .avatar
    @State private var showPhotos = false
    @State private var showPlayground = false
    @State private var photo: PhotosPickerItem?
    @State private var photoFailed = false

    var body: some View {
        HStack(spacing: 8) {
            imageTile("Photo", icon: "person.crop.circle", done: !card.profilePhoto.isEmpty, kind: .avatar)
            imageTile("Banner", icon: "photo", done: !card.coverBanner.isEmpty, kind: .banner)
            Button(action: writeBio) {
                tile(isWritingBio ? "Writing…" : "AI bio", icon: "sparkles",
                     done: !card.bio.trimmed.isEmpty, busy: isWritingBio)
            }
            .disabled(isWritingBio)
            Button(action: chooseDesign) { tile("Design", icon: "paintpalette", done: false) }
        }
        .buttonStyle(.plain)
        .photosPicker(isPresented: $showPhotos, selection: $photo, matching: .images)
        .appleIntelligenceImageSheet(
            isPresented: $showPlayground,
            sourceImage: target == .avatar ? CardImageView.decode(card.profilePhoto) : nil
        ) { use($0) }
        .onChange(of: photo) { _, item in
            guard let item else { return }
            photo = nil
            Task {
                guard let data = try? await item.loadTransferable(type: Data.self),
                      let image = UIImage(data: data) else { photoFailed = true; return }
                use(image)
            }
        }
        .alert("Couldn't use that photo", isPresented: $photoFailed) {
            Button("OK", role: .cancel) {}
        } message: {
            Text("Choose another photo and try again.")
        }
    }

    private func use(_ image: UIImage) {
        guard let url = target.dataURL(for: image) else { photoFailed = true; return }
        if target == .avatar { card.profilePhoto = url } else { card.coverBanner = url }
    }

    private func imageTile(_ title: String, icon: String, done: Bool, kind: CardImageKind) -> some View {
        Menu {
            IfImagePlaygroundSupported {
                Button {
                    target = kind
                    showPlayground = true
                } label: { Label("Create with Apple Intelligence", systemImage: "apple.intelligence") }
            }
            Button {
                target = kind
                showPhotos = true
            } label: { Label("Choose from Photos", systemImage: "photo.on.rectangle") }
            if done {
                Button(role: .destructive) {
                    if kind == .avatar { card.profilePhoto = "" } else { card.coverBanner = "" }
                } label: { Label("Remove", systemImage: "trash") }
            }
        } label: { tile(title, icon: icon, done: done) }
    }

    private func tile(_ title: String, icon: String, done: Bool, busy: Bool = false) -> some View {
        VStack(spacing: 8) {
            ZStack {
                if busy { ProgressView() } else {
                    Image(systemName: icon).font(.title3.weight(.medium)).foregroundStyle(Theme.primary)
                }
            }
            .frame(height: 24)
            Text(title)
                .font(.footnote.weight(.semibold))
                .foregroundStyle(Theme.foreground)
                .lineLimit(1)
                .minimumScaleFactor(0.8)
        }
        .frame(maxWidth: .infinity, minHeight: 76)
        .surfaceCard()
        .overlay(alignment: .topTrailing) {
            if done {
                Image(systemName: "checkmark.circle.fill")
                    .font(.footnote)
                    .foregroundStyle(.white, Theme.success)
                    .padding(6)
                    .accessibilityLabel("Added")
            }
        }
        .contentShape(Rectangle())
    }
}

/// "Write with AI", under the bio field.
struct AIWriteButton: View {
    let isWriting: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 6) {
                if isWriting { ProgressView().controlSize(.mini) } else { Image(systemName: "sparkles") }
                Text(isWriting ? "Writing…" : "Write with AI")
            }
            .font(.footnote.weight(.semibold))
            .foregroundStyle(Theme.primary)
            .padding(.horizontal, 12)
            .frame(minHeight: 36)
            .background(Theme.ember.opacity(0.14), in: Capsule())
        }
        .buttonStyle(.plain)
        .disabled(isWriting)
        .accessibilityIdentifier("writeBioWithAI")
    }
}

extension View {
    func bioWriterAlert(_ writer: BioWriter) -> some View {
        alert("Couldn't write your bio", isPresented: Binding(
            get: { writer.errorMessage != nil }, set: { if !$0 { writer.errorMessage = nil } })) {
            Button("OK", role: .cancel) {}
        } message: {
            Text(writer.errorMessage ?? "")
        }
    }
}
