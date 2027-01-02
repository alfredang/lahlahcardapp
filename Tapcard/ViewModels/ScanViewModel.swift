import SwiftUI
import Observation
import UIKit

/// Drives the scan → review → publish flow.
@MainActor
@Observable
final class ScanViewModel {
    enum Stage: Equatable {
        case idle          // ready to scan
        case recognizing   // running OCR
        case review        // editable extracted fields
        case submitting    // posting to backend
        case done(OnboardResult)
    }

    struct OnboardResult: Equatable {
        let card: PublishedCard
    }

    var stage: Stage = .idle
    var card = BusinessCard()
    var errorMessage: String?
    /// Whether the Apple Intelligence pass ran on the last scan (vs the
    /// heuristic-only parse) — surfaced in the review screen.
    var parsedWithAI = false

    init() {
        // Screenshot/demo seam — inert unless the launch env var is set.
        if DemoSupport.startInDone {
            card = DemoSupport.demoCard
            stage = .done(OnboardResult(
                card: PublishedCard(id: "demo", slug: "jordan-avery",
                                    url: "https://lahlahcard.tertiaryinfotech.com/c/jordan-avery")))
        } else if DemoSupport.startInReview {
            card = DemoSupport.demoCard
            stage = .review
        }
    }

    /// OCR a freshly scanned card image and populate the editable fields.
    func handleScanned(image: UIImage) async {
        stage = .recognizing
        errorMessage = nil
        guard let cgImage = image.cgImage else {
            errorMessage = "Couldn't read that image. Try again."
            stage = .idle
            return
        }
        do {
            (card, parsedWithAI) = try await Self.read(cgImage)
            stage = .review
        } catch {
            errorMessage = "Text recognition failed. You can enter details manually."
            card = BusinessCard()
            stage = .review
        }
    }

    /// OCR a card image into its fields — shared by your own card and by
    /// scanning someone else's into Contacts. Returns whether the Apple
    /// Intelligence pass ran.
    static func read(_ cgImage: CGImage) async throws -> (BusinessCard, Bool) {
        let lines = try await OCRService.recognizeLines(in: cgImage)
        var parsed = ContactParser.parse(lines: lines)
        var usedAI = false
        // Apple Intelligence pass: the on-device model reads the card as a
        // whole and fixes what the line heuristics get wrong (person vs
        // company name, address vs slogan). Best-effort — any failure
        // just keeps the heuristic parse.
        if #available(iOS 26.0, *), AIContactExtractor.isAvailable {
            if let ai = try? await AIContactExtractor.extract(fromLines: lines) {
                parsed.refine(with: ai)
                usedAI = true
            }
        }
        parsed.decomposeAddressIfNeeded()
        parsed.fillWhatsAppFromMobile()
        return (parsed, usedAI)
    }

    /// Skip scanning and enter details by hand.
    func startManualEntry() {
        card = BusinessCard()
        stage = .review
    }

    /// Carry on with a card that wasn't saved yet.
    func resumeDraft() {
        card = CardDraft.load() ?? BusinessCard()
        stage = .review
    }

    /// Publish the card to the signed-in account.
    func submit(into account: AccountStore) async {
        guard ready() else { return }
        if DemoSupport.fakeSubmit {
            finish(PublishedCard(id: "demo", slug: "jordan-avery",
                                 url: "https://lahlahcard.tertiaryinfotech.com/c/jordan-avery"))
            return
        }
        do {
            guard let token = account.token else { throw APIError.sessionExpired }
            let response = try await TapcardAPI.onboard(card, token: token)
            account.record(response, card: card)
            finish(response.card)
        } catch { fail(error.localizedDescription) }
    }

    /// Put these details on a card the account already has. Fields left empty
    /// here keep what that card has.
    func update(_ saved: SavedCard, in account: AccountStore) async {
        guard ready() else { return }
        let original = saved.details ?? BusinessCard()
        let updated = original.applying(card, editedFrom: BusinessCard())
        if let error = await account.saveCard(saved.id, details: updated, editedFrom: original) {
            fail(error)
        } else {
            card = updated
            finish(PublishedCard(id: saved.id, slug: saved.slug, url: saved.url))
        }
    }

    private func ready() -> Bool {
        guard card.isValid else {
            fail(card.fullName.trimmed.isEmpty ? "Add your name first."
                                               : "Add an email address to your card, so people can reach you.")
            return false
        }
        errorMessage = nil
        stage = .submitting
        return true
    }

    private func finish(_ published: PublishedCard) {
        CardDraft.clear()
        stage = .done(OnboardResult(card: published))
    }

    private func fail(_ message: String) {
        errorMessage = message
        stage = .review
    }

    func reset() {
        card = BusinessCard()
        errorMessage = nil
        stage = .idle
    }
}
