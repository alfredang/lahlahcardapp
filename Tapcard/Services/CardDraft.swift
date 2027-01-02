import Foundation

/// The card being made, kept on the phone until it's saved to an account, so
/// closing the app or the sign-in sheet never loses it.
enum CardDraft {
    private static var file: URL {
        URL.applicationSupportDirectory.appending(path: "card-draft.json")
    }

    static func load() -> BusinessCard? {
        guard !DemoSupport.fakeSubmit, let data = try? Data(contentsOf: file) else { return nil }
        return try? JSONDecoder().decode(BusinessCard.self, from: data)
    }

    static func save(_ card: BusinessCard) {
        guard card != BusinessCard() else { return clear() }
        try? FileManager.default.createDirectory(at: .applicationSupportDirectory, withIntermediateDirectories: true)
        try? JSONEncoder().encode(card).write(to: file, options: [.atomic, .completeFileProtection])
    }

    static func clear() { try? FileManager.default.removeItem(at: file) }
}
