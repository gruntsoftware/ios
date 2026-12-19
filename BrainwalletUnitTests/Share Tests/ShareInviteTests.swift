@testable import brainwallet
import XCTest

final class ShareInviteTests: XCTestCase {

    func testDefaultMessageContainsTheDownloadLink() {
        XCTAssertEqual(ShareInvite.downloadURL, "https://download.brainwallet.co")
        XCTAssertTrue(ShareInvite.defaultMessage.contains(ShareInvite.downloadURL))
    }

    func testShareMessageKeyMatchesAndroidAndTheDefaults() throws {
        let shareKey = RemoteConfigKeys.keyShareMessageContent.rawValue
        XCTAssertEqual(shareKey, "share_message_content")

        let defaultsURL = try XCTUnwrap(Bundle(for: RemoteConfigHelper.self)
            .url(forResource: "remote-config-defaults", withExtension: "plist"))
        let defaults = try XCTUnwrap(NSDictionary(contentsOf: defaultsURL) as? [String: Any])
        let bundledMessage = try XCTUnwrap(defaults[shareKey] as? String)
        XCTAssertTrue(bundledMessage.contains(ShareInvite.downloadURL))
    }

    func testMessageUsesTheRemoteConfigValueTrimmed() {
        XCTAssertEqual(
            ShareInvite.message(remoteValue: "  Try Brainwallet: https://download.brainwallet.co\n"),
            "Try Brainwallet: https://download.brainwallet.co"
        )
    }

    func testMessageFallsBackWhenRemoteConfigIsBlank() {
        XCTAssertEqual(ShareInvite.message(remoteValue: ""), ShareInvite.defaultMessage)
        XCTAssertEqual(ShareInvite.message(remoteValue: " \n\t"), ShareInvite.defaultMessage)
        // The test host has no Firebase app, so the live value falls back too.
        XCTAssertEqual(ShareInvite.message, ShareInvite.defaultMessage)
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
