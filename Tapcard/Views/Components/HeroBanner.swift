import SwiftUI

/// Welcome-screen hero: a paper business card becoming a digital one, on the
/// brand ember. It fills the top of the screen, under the status bar.
struct HeroBanner: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var arrived = false
    @State private var floating = false

    var body: some View {
        // The artwork is an overlay: its rings are wider than the phone and
        // must not widen the page.
        Theme.banner
            .overlay {
                // Soft light behind the cards, so they lift off the ember.
                RadialGradient(colors: [Color(hex: "#F3AE86").opacity(0.75), .clear],
                               center: .init(x: 0.5, y: 0.58), startRadius: 10, endRadius: 260)
            }
            .overlay { artwork }
            .clipped()
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("A paper business card turned into a digital card with a QR code")
            .accessibilityIdentifier("heroBanner")
            .onAppear {
                guard !reduceMotion else { arrived = true; return }
                withAnimation(.spring(duration: 0.9, bounce: 0.25).delay(0.15)) { arrived = true }
                withAnimation(.easeInOut(duration: 3).repeatForever(autoreverses: true).delay(1)) { floating = true }
            }
    }

    private var artwork: some View {
        ZStack {
            Circle().stroke(.white.opacity(0.10), lineWidth: 1).frame(width: 430)
            Circle().stroke(.white.opacity(0.08), lineWidth: 1).frame(width: 580)

            MockBusinessCard(accent: Color(hex: "#B24A18"))
                .rotationEffect(.degrees(arrived ? -12 : -2))
                .offset(x: arrived ? -62 : 0, y: arrived ? 64 : 40)
                .offset(y: floating ? 4 : -4)

            MockDigitalCard()
                .rotationEffect(.degrees(arrived ? 5 : 0))
                .offset(x: arrived ? 54 : 0, y: arrived ? 6 : 30)
                .offset(y: floating ? -5 : 5)
                .opacity(arrived ? 1 : 0)
        }
        // Below the status bar and the top bar.
        .padding(.top, 72)
    }
}

/// The digital card people get: banner, photo, name, a line about them, and
/// the QR code to share it. Artwork, so its type sizes are fixed.
private struct MockDigitalCard: View {
    private static let ink = Color(hex: "#1C1B19")
    private static let muted = Color(hex: "#6B6961")

    var body: some View {
        VStack(spacing: 0) {
            LinearGradient(colors: [Color(hex: "#F2B155"), Color(hex: "#E8743B")],
                           startPoint: .topLeading, endPoint: .bottomTrailing)
                .frame(height: 58)
            MockPortrait()
                .frame(width: 58, height: 58)
                .overlay(Circle().stroke(.white, lineWidth: 3))
                .padding(.top, -30)
            Text("Jordan Avery")
                .font(.system(size: 15, weight: .bold, design: .rounded))
                .foregroundStyle(Self.ink)
                .padding(.top, 5)
            Text("Product Design Lead")
                .font(.system(size: 9.5, weight: .medium))
                .foregroundStyle(Self.muted)
            Image(systemName: "qrcode")
                .resizable()
                .scaledToFit()
                .frame(width: 62, height: 62)
                .foregroundStyle(Self.ink)
                .padding(.top, 10)
            Text("Save contact")
                .font(.system(size: 10, weight: .semibold))
                .foregroundStyle(Self.ink)
                .frame(maxWidth: .infinity)
                .frame(height: 24)
                .background(Color(hex: "#E8743B"), in: Capsule())
                .padding(12)
        }
        .frame(width: 158)
        .background(.white)
        .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
        .compositingGroup()
        .shadow(color: Color(hex: "#5C2611").opacity(0.45), radius: 18, y: 12)
    }
}

/// A drawn personal business card for a made-up person: portrait, name, job,
/// contact lines and a QR code. Artwork, so its type sizes are fixed.
struct MockBusinessCard: View {
    let accent: Color

    private static let ink = Color(hex: "#1C1B19")
    private static let muted = Color(hex: "#6B6961")

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: 10) {
                MockPortrait()
                    .frame(width: 46, height: 46)
                    .overlay(Circle().stroke(accent, lineWidth: 2))
                VStack(alignment: .leading, spacing: 1) {
                    Text("Jordan Avery")
                        .font(.system(size: 16, weight: .bold, design: .rounded))
                        .foregroundStyle(Self.ink)
                    Text("Product Design Lead")
                        .font(.system(size: 10.5, weight: .medium))
                        .foregroundStyle(Self.muted)
                    Text("Lumen Studio")
                        .font(.system(size: 10.5, weight: .semibold))
                        .foregroundStyle(accent)
                }
                .lineLimit(1)
                Spacer(minLength: 0)
            }
            Spacer(minLength: 0)
            HStack(alignment: .bottom) {
                VStack(alignment: .leading, spacing: 5) {
                    line("phone.fill", "+65 9123 4567")
                    line("envelope.fill", "jordan@lumen.studio")
                    line("globe", "lumen.studio")
                }
                Spacer(minLength: 0)
                Image(systemName: "qrcode")
                    .resizable()
                    .scaledToFit()
                    .frame(width: 40, height: 40)
                    .foregroundStyle(Self.ink)
            }
        }
        .padding(14)
        .frame(width: 228, height: 138)
        .background(.white)
        .overlay(alignment: .leading) { accent.frame(width: 5) }
        .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
        .compositingGroup()
        .shadow(color: .black.opacity(0.28), radius: 8, y: 5)
    }

    private func line(_ icon: String, _ text: String) -> some View {
        HStack(spacing: 5) {
            Image(systemName: icon)
                .font(.system(size: 8, weight: .semibold))
                .foregroundStyle(accent)
                .frame(width: 11)
            Text(verbatim: text)
                .font(.system(size: 9.5))
                .foregroundStyle(Self.muted)
                .lineLimit(1)
        }
    }
}

/// A stylised head and shoulders, so no real person's photo is used.
private struct MockPortrait: View {
    var body: some View {
        Canvas { context, size in
            let w = size.width, h = size.height
            func oval(_ x: CGFloat, _ y: CGFloat, _ ow: CGFloat, _ oh: CGFloat) -> Path {
                Path(ellipseIn: CGRect(x: w * x, y: h * y, width: w * ow, height: h * oh))
            }
            let hair = Color(hex: "#33241A")
            context.fill(Path(CGRect(origin: .zero, size: size)), with: .color(Color(hex: "#FBE6DB")))
            context.fill(oval(0.12, 0.72, 0.76, 0.6), with: .color(Color(hex: "#29385C")))
            context.fill(Path(CGRect(x: w * 0.42, y: h * 0.6, width: w * 0.16, height: h * 0.17)),
                         with: .color(Color(hex: "#E3B899")))
            context.fill(oval(0.28, 0.15, 0.44, 0.42), with: .color(hair))
            context.fill(oval(0.31, 0.24, 0.38, 0.42), with: .color(Color(hex: "#F2C7A6")))
            context.fill(oval(0.40, 0.42, 0.045, 0.045), with: .color(hair))
            context.fill(oval(0.555, 0.42, 0.045, 0.045), with: .color(hair))
        }
        .clipShape(Circle())
    }
}

#Preview {
    HeroBanner().frame(height: 380)
}
