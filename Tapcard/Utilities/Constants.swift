import Foundation

/// App-wide constants. The backend base URL points at the LahLah Card web app /
/// API deployed on Coolify; everything the app persists lands in that same
/// Postgres database.
enum Constants {
    /// Production LahLah Card backend (Next.js on Coolify).
    static let apiBaseURL = URL(string: "https://lahlahcard.tertiaryinfotech.com")!

    /// Onboarding endpoint: account-setup + digital-card creation in one call.
    static let onboardPath = "/api/mobile/onboard"

    /// Account-deletion endpoint: deactivates + anonymizes the account so the
    /// user can no longer sign in (App Store Guideline 5.1.1(v)).
    static let deleteAccountPath = "/api/mobile/delete-account"

    /// Optional shared key sent as `x-tapcard-key`. Leave empty unless the
    /// backend sets `MOBILE_API_KEY`; the header is omitted when blank.
    static let mobileKey = ""

    static let supportURL = URL(string: "https://www.tertiaryinfotech.com")!
    /// Also set as the App Store listing's Privacy Policy URL.
    static let privacyPolicyURL = URL(string: "https://lahlahcard.tertiaryinfotech.com/privacy")!
    /// The company Terms page, linked by every LahLah app.
    static let termsURL = URL(string: "https://www.tertiaryinfotech.com/terms")!
}
