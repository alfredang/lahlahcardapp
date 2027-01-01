import XCTest
@testable import Tapcard

/// The company on a printed card (tester feedback, 1 Jan 2027). Same cases as
/// Android `CardParserCompanyTest`.
final class CardCompanyTests: XCTestCase {
    private func parse(_ text: String) -> BusinessCard {
        ContactParser.parse(lines: text.components(separatedBy: "\n"))
    }

    /// "Chalrman & MD" (as OCR read it) must not take the company's place.
    func testUnknownJobTitleDoesNotTakeTheCompany() {
        let card = parse("""
        Prof Dr Ann Tan
        Chalrman & MD
        SG Innovation
        Harbour Education Institute Pte Ltd
        71 Ayer Rajah Crescent, #04-01, Singapore 139951
        9123 4567
        ann@example.com
        """)
        XCTAssertEqual(card.fullName, "Prof Dr Ann Tan")
        XCTAssertEqual(card.jobTitle, "Chalrman & MD")
        XCTAssertEqual(card.company, "Harbour Education Institute Pte Ltd")
        XCTAssertFalse(card.address.contains("Harbour"))
    }

    func testCompanyWithAJobWordInsideIt() {
        let coop = parse("Mr Ben Lim\nSeabright Cooperative Ltd\nTrainer\nben@gmail.com")
        XCTAssertEqual(coop.company, "Seabright Cooperative Ltd")
        XCTAssertEqual(coop.jobTitle, "Trainer")
        let marketing = parse("Ace Marketing Pte Ltd\nMs Cara Goh\nDirector")
        XCTAssertEqual(marketing.company, "Ace Marketing Pte Ltd")
        XCTAssertEqual(marketing.jobTitle, "Director")
    }

    func testLogoLineMatchesTheEmailDomain() {
        let card = parse("Merlion Tribe\nMs Ann Tan\nFounder\nann@merliontribe.com")
        XCTAssertEqual(card.fullName, "Ms Ann Tan")
        XCTAssertEqual(card.company, "Merlion Tribe")
    }

    func testLongCompanyNameWithoutACompanyWord() {
        let card = parse("Mr Ben Lim\nManager\nFriends of the Singapore River Valley\nben@gmail.com")
        XCTAssertEqual(card.company, "Friends of the Singapore River Valley")
    }

    func testCompanyFromTheWorkEmailWhenNothingElse() {
        XCTAssertEqual(parse("Mr Ben Lim\nManager\nben@merliontribe.com").company, "Merliontribe")
        XCTAssertEqual(parse("Mr Ben Lim\nManager\nben@ntuc.org.sg").company, "NTUC")
        XCTAssertEqual(parse("Mr Ben Lim\nManager\nben@gmail.com").company, "")
        XCTAssertEqual(parse("Mr Ben Lim\nManager\nben@yahoo.com.sg").company, "")
    }

    func testStreetIsNotACompany() {
        let card = parse("Mr Ben Lim\nManager\nWoods Square Tower\n12 Woodlands Square #07-85\nben@gmail.com")
        XCTAssertEqual(card.company, "")
        XCTAssertEqual(card.address, "Woods Square Tower, 12 Woodlands Square #07-85")
    }

    func testMisreadWebsiteEndingIsFixedFromTheEmail() {
        XCTAssertEqual(parse("Mr Ben Lim\nben@merliontribe.com\nwww.merliontribe.corm").website, "https://www.merliontribe.com")
        XCTAssertEqual(parse("Mr Ben Lim\nben@merliontribe.com\nwww.other.corm").website, "https://www.other.corm")
    }
}
