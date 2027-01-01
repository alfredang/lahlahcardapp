import SwiftUI
import UIKit

/// Forces the latest App Store version. When the store has a newer one, the app
/// stays shut behind "Update required" until it is installed. If the store can't
/// be asked, the app opens as usual, unless an update was already known about.
@MainActor @Observable
final class UpdateChecker {
    struct Release: Codable, Equatable {
        var version: String
        var minimumOsVersion: String?
        var trackViewUrl: URL?
    }

    static let storageKey = "tapcard.requiredUpdate"
    private static let appStoreURL = URL(string: "https://apps.apple.com/app/id6780261599")!

    private(set) var release: Release?
    /// Set while a signed-out person is partway through a card, which the update
    /// screen would throw away.
    var isHeld = false
    private let installed: String
    private let system: String

    init(installed: String = Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "0",
         system: String = UIDevice.current.systemVersion) {
        self.installed = installed
        self.system = system
        // What was found last time still applies when offline.
        if let data = UserDefaults.standard.data(forKey: Self.storageKey),
           let saved = try? JSONDecoder().decode(Release.self, from: data),
           Self.mustUpdate(to: saved, installed: installed, system: system) {
            release = saved
        }
        #if DEBUG
        if ProcessInfo.processInfo.environment["TAPCARD_DEMO_UPDATE"] == "1" {
            release = Release(version: "99.0", minimumOsVersion: nil, trackViewUrl: nil)
        }
        #endif
    }

    var isRequired: Bool { release != nil && !isHeld }
    var storeURL: URL { release?.trackViewUrl ?? Self.appStoreURL }

    /// True when `release` is newer than what's installed and this iPhone can run it.
    nonisolated static func mustUpdate(to release: Release, installed: String, system: String) -> Bool {
        func older(_ a: String, than b: String) -> Bool { a.compare(b, options: .numeric) == .orderedAscending }
        if let minimum = release.minimumOsVersion, older(system, than: minimum) { return false }
        return older(installed, than: release.version)
    }

    func check() async {
        #if DEBUG
        if ProcessInfo.processInfo.environment["TAPCARD_DEMO_UPDATE"] == "1" { return }
        #endif
        guard let latest = await Self.latestRelease() else { return }
        if Self.mustUpdate(to: latest, installed: installed, system: system) {
            release = latest
            UserDefaults.standard.set(try? JSONEncoder().encode(latest), forKey: Self.storageKey)
        } else {
            release = nil
            UserDefaults.standard.removeObject(forKey: Self.storageKey)
        }
    }

    /// The version on sale, from Apple's public lookup: the iPhone's own store
    /// first, then Singapore's.
    private nonisolated static func latestRelease() async -> Release? {
        struct Lookup: Decodable { var results: [Release] }
        let region = Locale.current.region?.identifier.lowercased() ?? "sg"
        for country in region == "sg" ? ["sg"] : [region, "sg"] {
            // The timestamp keeps Apple's cache from answering with an old version.
            let query = "bundleId=com.tertiaryinfotech.tapcard&country=\(country)&t=\(Int(Date().timeIntervalSince1970))"
            guard let url = URL(string: "https://itunes.apple.com/lookup?\(query)") else { continue }
            let request = URLRequest(url: url, cachePolicy: .reloadIgnoringLocalCacheData, timeoutInterval: 10)
            guard let (data, _) = try? await URLSession.shared.data(for: request),
                  let found = try? JSONDecoder().decode(Lookup.self, from: data).results.first
            else { continue }
            return found
        }
        return nil
    }
}
