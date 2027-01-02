import AuthenticationServices
import UIKit

/// Passkeys (Face ID instead of a password), saved in the person's own
/// password manager and shared with the website.
///
/// They belong to the website's host name, which vouches for this app at
/// `/.well-known/apple-app-site-association`; the app names that host in its
/// associated-domains entitlement.
@MainActor
final class PasskeyService: NSObject {
    private static var active: PasskeyService?
    private var continuation: CheckedContinuation<ASAuthorizationCredential, Error>?

    /// Signs in with a passkey saved on this iPhone. nil when the person closed the sheet.
    static func signIn() async throws -> AuthResult? {
        let start = try await TapcardAPI.passkeyOptions("/api/passkeys/login/options", token: nil)
        guard let challenge = Data(base64URL: start.options["challenge"] as? String),
              let host = start.options["rpId"] as? String else { throw APIError.invalidResponse }
        let request = ASAuthorizationPlatformPublicKeyCredentialProvider(relyingPartyIdentifier: host)
            .createCredentialAssertionRequest(challenge: challenge)
        request.userVerificationPreference = .required
        guard let key = try await perform(request) as? ASAuthorizationPlatformPublicKeyCredentialAssertion
        else { return nil }
        let id = key.credentialID.base64URL
        return try await TapcardAPI.passkeySignIn(id: start.id, response: [
            "id": id, "rawId": id, "type": "public-key",
            "clientExtensionResults": [String: Any](),
            "response": [
                "clientDataJSON": key.rawClientDataJSON.base64URL,
                "authenticatorData": key.rawAuthenticatorData.base64URL,
                "signature": key.signature.base64URL,
                "userHandle": key.userID.base64URL,
            ],
        ])
    }

    /// Adds a passkey to the signed-in account. False when the person closed the sheet.
    static func add(token: String) async throws -> Bool {
        let start = try await TapcardAPI.passkeyOptions("/api/passkeys/register/options", token: token)
        guard let challenge = Data(base64URL: start.options["challenge"] as? String),
              let host = (start.options["rp"] as? [String: Any])?["id"] as? String,
              let user = start.options["user"] as? [String: Any],
              let userID = Data(base64URL: user["id"] as? String),
              let name = user["name"] as? String else { throw APIError.invalidResponse }
        let request = ASAuthorizationPlatformPublicKeyCredentialProvider(relyingPartyIdentifier: host)
            .createCredentialRegistrationRequest(challenge: challenge, name: name, userID: userID)
        request.userVerificationPreference = .required
        guard let key = try await perform(request) as? ASAuthorizationPlatformPublicKeyCredentialRegistration
        else { return false }
        guard let attestation = key.rawAttestationObject else { throw APIError.invalidResponse }
        let id = key.credentialID.base64URL
        try await TapcardAPI.savePasskey(token: token, id: start.id, label: UIDevice.current.model, response: [
            "id": id, "rawId": id, "type": "public-key",
            "clientExtensionResults": [String: Any](),
            "response": [
                "clientDataJSON": key.rawClientDataJSON.base64URL,
                "attestationObject": attestation.base64URL,
            ],
        ])
        return true
    }

    private static func perform(_ request: ASAuthorizationRequest) async throws -> ASAuthorizationCredential? {
        let service = PasskeyService()
        active = service
        defer { active = nil }
        do {
            return try await withCheckedThrowingContinuation { continuation in
                service.continuation = continuation
                let controller = ASAuthorizationController(authorizationRequests: [request])
                controller.delegate = service
                controller.presentationContextProvider = service
                controller.performRequests()
            }
        } catch let error as ASAuthorizationError where error.code == .canceled {
            return nil
        } catch {
            throw APIError.server("That passkey didn't work. Try again, or sign in another way.")
        }
    }
}

extension PasskeyService: ASAuthorizationControllerDelegate, ASAuthorizationControllerPresentationContextProviding {
    func authorizationController(controller: ASAuthorizationController,
                                 didCompleteWithAuthorization authorization: ASAuthorization) {
        continuation?.resume(returning: authorization.credential)
        continuation = nil
    }

    func authorizationController(controller: ASAuthorizationController, didCompleteWithError error: Error) {
        continuation?.resume(throwing: error)
        continuation = nil
    }

    func presentationAnchor(for controller: ASAuthorizationController) -> ASPresentationAnchor {
        let scene = UIApplication.shared.connectedScenes
            .compactMap { $0 as? UIWindowScene }
            .first { $0.activationState == .foregroundActive }
        return scene?.keyWindow ?? scene?.windows.first ?? ASPresentationAnchor()
    }
}

// ─── Server side ────────────────────────────────────────────────────────────

extension TapcardAPI {
    /// The server's challenge: its id, and the WebAuthn options as JSON.
    static func passkeyOptions(_ path: String, token: String?) async throws -> (id: String, options: [String: Any]) {
        let data = try await request("POST", path, token: token, body: [:])
        guard let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
              let id = json["id"] as? String,
              let options = json["options"] as? [String: Any] else { throw APIError.invalidResponse }
        return (id, options)
    }

    static func passkeySignIn(id: String, response: [String: Any]) async throws -> AuthResult {
        try authResult(from: try await request("POST", "/api/mobile/passkey",
                                               body: ["id": id, "response": response]))
    }

    static func savePasskey(token: String, id: String, label: String, response: [String: Any]) async throws {
        _ = try await request("POST", "/api/passkeys/register/verify", token: token,
                              body: ["id": id, "label": label, "response": response])
    }
}

extension Data {
    /// Unpadded base64url, the encoding WebAuthn uses.
    var base64URL: String {
        base64EncodedString()
            .replacingOccurrences(of: "+", with: "-")
            .replacingOccurrences(of: "/", with: "_")
            .replacingOccurrences(of: "=", with: "")
    }

    init?(base64URL text: String?) {
        guard var text else { return nil }
        text = text.replacingOccurrences(of: "-", with: "+").replacingOccurrences(of: "_", with: "/")
        text += String(repeating: "=", count: (4 - text.count % 4) % 4)
        self.init(base64Encoded: text)
    }
}
