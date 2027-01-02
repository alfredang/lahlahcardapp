import SwiftUI

/// Shown in place of the app while a newer version is waiting on the App Store.
struct UpdateRequiredView: View {
    let storeURL: URL
    @Environment(\.openURL) private var openURL

    var body: some View {
        ScrollView {
            VStack(spacing: 16) {
                if let icon = AboutView.appIconImage {
                    Image(uiImage: icon).resizable().scaledToFit()
                        .frame(width: 84, height: 84)
                        .clipShape(RoundedRectangle(cornerRadius: 19, style: .continuous))
                }
                Text("Update required").font(.title2.bold())
                Text("A new version of LahLah Card is available. Update to keep using the app.")
                    .foregroundStyle(Theme.mutedForeground)
                    .multilineTextAlignment(.center)
                Button("Update now") { openURL(storeURL) }
                    .buttonStyle(EmberButtonStyle())
                    .accessibilityIdentifier("update.now")
                Text("Your version: \(AboutView.appVersion)")
                    .font(.footnote)
                    .foregroundStyle(Theme.mutedForeground)
            }
            .padding(32)
            .frame(maxWidth: 460)
            .frame(maxWidth: .infinity)
            .containerRelativeFrame(.vertical, alignment: .center)
        }
        .tapcardBackground()
    }
}
