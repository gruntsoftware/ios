@testable import brainwallet
import XCTest

final class ShareInviteTests: XCTestCase {

    func testDefaultMessageContainsTheDownloadLink() {
        XCTAssertEqual(ShareInvite.downloadURL, "https://download.brainwallet.co")
        XCTAssertTrue(ShareInvite.defaultMessage.contains(ShareInvite.downloadURL))
    }

    func testWhatsAppURLOpensTheSendScreen() throws {
        let url = try XCTUnwrap(ShareInvite.whatsAppURL(text: "Hi"))
        XCTAssertEqual(url.absoluteString, "whatsapp://send?text=Hi")
    }

    func testWhatsAppURLKeepsTheWholeMessage() throws {
        let message = "Litecoin & more? 1+1=2 #brainwallet https://download.brainwallet.co/ ✅"
        let url = try XCTUnwrap(ShareInvite.whatsAppURL(text: message))
        let components = try XCTUnwrap(URLComponents(url: url, resolvingAgainstBaseURL: false))

        XCTAssertEqual(components.scheme, "whatsapp")
        XCTAssertEqual(components.host, "send")
        XCTAssertEqual(components.queryItems?.count, 1)
        XCTAssertEqual(components.queryItems?.first?.name, "text")
        XCTAssertEqual(components.queryItems?.first?.value, message)
        XCTAssertNil(components.fragment)
        XCTAssertFalse(url.absoluteString.contains("+"))
    }

    func testWhatsAppURLEncodesTheDefaultMessage() throws {
        let url = try XCTUnwrap(ShareInvite.whatsAppURL(text: ShareInvite.defaultMessage))
        let components = try XCTUnwrap(URLComponents(url: url, resolvingAgainstBaseURL: false))
        XCTAssertEqual(components.queryItems?.first?.value, ShareInvite.defaultMessage)
    }

    func testIsWhatsAppInstalledAsksForTheWhatsAppScheme() {
        var askedFor: [URL] = []

        XCTAssertTrue(ShareInvite.isWhatsAppInstalled { url in
            askedFor.append(url)
            return true
        })
        XCTAssertFalse(ShareInvite.isWhatsAppInstalled { _ in false })
        XCTAssertEqual(askedFor.map(\.absoluteString), ["whatsapp://"])
    }
}
