import SwiftUI

/// The moment the card goes live: the card, its QR code, and the next two
/// things to do with it — share it, and save a card someone gave you.
struct CardResultView: View {
    let result: ScanViewModel.OnboardResult
    let card: BusinessCard
    let onScanContact: () -> Void
    var onDone: () -> Void

    @Environment(AccountStore.self) private var account
    @State private var showShare = false

    var body: some View {
        ScrollView {
            VStack(spacing: 24) {
                VStack(spacing: 8) {
                    Text("Your card is live!")
                        .font(.system(.largeTitle, design: .rounded, weight: .heavy))
                        .foregroundStyle(Theme.foreground)
                        .accessibilityAddTraits(.isHeader)
                    Text("Anyone who scans this code can save your details.")
                        .font(.subheadline)
                        .foregroundStyle(Theme.mutedForeground)
                }
                .multilineTextAlignment(.center)

                qrCard

                CardPreviewView(card: card) { showShare = true }

                Button(action: onScanContact) { nextStep }
                    .buttonStyle(.plain)
                    .accessibilityIdentifier("nextScanContact")
            }
            .padding(20)
            .readableWidth(560)
        }
        .background(Theme.background)
        .overlay(alignment: .top) { Confetti().allowsHitTesting(false) }
        .safeAreaInset(edge: .bottom) {
            HStack(spacing: 12) {
                Button("Done", action: onDone).buttonStyle(OutlineButtonStyle())
                Button { showShare = true } label: { Label("Share", systemImage: "square.and.arrow.up") }
                    .buttonStyle(EmberButtonStyle())
            }
            .padding(.horizontal, 20)
            .padding(.vertical, 12)
            .readableWidth(520)
            .background(.bar)
        }
        .sensoryFeedback(.success, trigger: result, condition: { _, _ in true })
        .sheet(isPresented: $showShare) { ShareSheet(items: shareItems) }
    }

    private var qrCard: some View {
        VStack(spacing: 12) {
            if let qr = QRGenerator.image(for: result.card.url) {
                Image(uiImage: qr)
                    .interpolation(.none)
                    .resizable()
                    .scaledToFit()
                    .frame(width: 184, height: 184)
                    .padding(12)
                    .background(.white, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
                    .accessibilityLabel("QR code for your card")
            }
            Text(result.card.url.replacingOccurrences(of: "https://", with: ""))
                .font(.footnote)
                .foregroundStyle(Theme.mutedForeground)
                .multilineTextAlignment(.center)
                .textSelection(.enabled)
        }
        .padding(20)
        .frame(maxWidth: .infinity)
        .surfaceCard()
    }

    private var nextStep: some View {
        HStack(spacing: 16) {
            Image(systemName: "person.crop.circle.badge.plus")
                .font(.title2)
                .foregroundStyle(Theme.primary)
                .frame(width: 48, height: 48)
                .background(Theme.ember.opacity(0.14), in: Circle())
            VStack(alignment: .leading, spacing: 4) {
                Text("Now save a card you were given")
                    .font(.headline)
                    .foregroundStyle(Theme.foreground)
                Text("Take a photo and it goes into your Contacts.")
                    .font(.subheadline)
                    .foregroundStyle(Theme.mutedForeground)
            }
            .multilineTextAlignment(.leading)
            Spacer(minLength: 0)
            Image(systemName: "chevron.right").foregroundStyle(.tertiary)
        }
        .padding(16)
        .frame(maxWidth: .infinity)
        .surfaceCard()
        .contentShape(Rectangle())
    }

    private var shareItems: [Any] {
        var items: [Any] = [URL(string: result.card.url) ?? result.card.url as Any]
        if let vcf = VCard.file(for: card, publicURL: result.card.url,
                                countryCode: account.preferences.countryCode) { items.append(vcf) }
        if let qr = QRGenerator.image(for: result.card.url) { items.append(qr) }
        return items
    }
}

/// One short burst of paper in the brand's warm colours. Nothing when Reduce
/// Motion is on.
private struct Confetti: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var start = Date()
    @State private var finished = false
    private static let length = 2.6
    private static let colours = ["#E8743B", "#F2B155", "#B24A18", "#259D65", "#F3AE86"].map { Color(hex: $0) }

    var body: some View {
        if !reduceMotion, !finished {
            TimelineView(.animation) { timeline in
                Canvas { context, size in
                    let t = timeline.date.timeIntervalSince(start)
                    for i in 0..<70 {
                        // Fixed per piece, so each keeps its own path.
                        let a = Double((i * 73) % 100) / 100, b = Double((i * 37) % 100) / 100
                        let c = Double((i * 59) % 100) / 100
                        let fall = t - b * 0.5
                        guard fall > 0 else { continue }
                        let x = size.width * a + sin(fall * 3 + c * 6) * 18
                        let y = -20 + fall * (160 + c * 200) + fall * fall * 60
                        var piece = context
                        piece.opacity = max(0, 1 - t / Self.length)
                        piece.translateBy(x: x, y: y)
                        piece.rotate(by: .radians(fall * (2 + c * 5)))
                        piece.fill(Path(roundedRect: CGRect(x: -4, y: -6, width: 8, height: 12 * (0.5 + c / 2)), cornerRadius: 2),
                                   with: .color(Self.colours[i % Self.colours.count]))
                    }
                }
            }
            .ignoresSafeArea()
            .accessibilityHidden(true)
            .task {
                try? await Task.sleep(for: .seconds(Self.length))
                finished = true
            }
        }
    }
}
