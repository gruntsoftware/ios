@testable import brainwallet
import XCTest

/// Serves canned responses to a URLSession made with it, and records the requests it got.
private final class AppStoreLookupStub: URLProtocol {
	static var response: (status: Int, body: Data)?
	static var requests: [URLRequest] = []

	override class func canInit(with request: URLRequest) -> Bool { true }
	override class func canonicalRequest(for request: URLRequest) -> URLRequest { request }

	override func startLoading() {
		Self.requests.append(request)
		guard let response = Self.response, let url = request.url,
		      let http = HTTPURLResponse(url: url, statusCode: response.status, httpVersion: nil, headerFields: nil) else {
			client?.urlProtocol(self, didFailWithError: URLError(.notConnectedToInternet))
			return
		}
		client?.urlProtocol(self, didReceive: http, cacheStoragePolicy: .notAllowed)
		client?.urlProtocol(self, didLoad: response.body)
		client?.urlProtocolDidFinishLoading(self)
	}

	override func stopLoading() {}
}

final class AppStoreVersionLookupTests: XCTestCase {
	private var session: URLSession!

	override func setUp() {
		super.setUp()
		let configuration = URLSessionConfiguration.ephemeral
		configuration.protocolClasses = [AppStoreLookupStub.self]
		session = URLSession(configuration: configuration)
		AppStoreLookupStub.response = nil
		AppStoreLookupStub.requests = []
	}

	override func tearDown() {
		session.invalidateAndCancel()
		AppStoreLookupStub.response = nil
		AppStoreLookupStub.requests = []
		super.tearDown()
	}

	private func respond(_ json: String, status: Int = 200) {
		AppStoreLookupStub.response = (status, Data(json.utf8))
	}

	func testReturnsTheListedVersion() async throws {
		// trimmed from a real https://itunes.apple.com/lookup response, with fields the decoder ignores
		respond("""
		{"resultCount":1,"results":[{"trackId":6444157498,"version":"3.11.1","minimumOsVersion":"17.6",
		"trackViewUrl":"https://apps.apple.com/us/app/brainwallet/id6444157498?uo=4","releaseNotes":"Fixes"}]}
		""")
		let version = try await NewMainViewModel.appStoreVersion(country: "us", session: session)
		XCTAssertEqual(version, "3.11.1")
	}

	func testAsksForTheAppAndStorefront() async throws {
		respond(#"{"resultCount":0,"results":[]}"#)
		_ = try await NewMainViewModel.appStoreVersion(country: "gb", session: session)

		let url = try XCTUnwrap(AppStoreLookupStub.requests.first?.url)
		let items = URLComponents(url: url, resolvingAgainstBaseURL: false)?.queryItems ?? []
		XCTAssertEqual(url.host, "itunes.apple.com")
		XCTAssertEqual(url.path, "/lookup")
		XCTAssertEqual(items.first { $0.name == "id" }?.value, BrainwalletAppStore.adamIDString)
		XCTAssertEqual(items.first { $0.name == "country" }?.value, "gb")
		XCTAssertEqual(AppStoreLookupStub.requests.first?.cachePolicy, .reloadIgnoringLocalCacheData)
	}

	func testNilWhenTheAppIsNotListedInTheStorefront() async throws {
		respond(#"{"resultCount":0,"results":[]}"#)
		let version = try await NewMainViewModel.appStoreVersion(country: "kp", session: session)
		XCTAssertNil(version)
	}

	func testThrowsOnAnUnexpectedBody() async {
		respond("<html>Service Unavailable</html>", status: 503)
		do {
			_ = try await NewMainViewModel.appStoreVersion(country: "us", session: session)
			XCTFail("expected a decoding error")
		} catch {}
	}

	func testThrowsWhenOffline() async {
		AppStoreLookupStub.response = nil // the stub fails the request
		do {
			_ = try await NewMainViewModel.appStoreVersion(country: "us", session: session)
			XCTFail("expected a network error")
		} catch {}
	}
}

final class AppUpdatePromptTests: XCTestCase {
	func testComparesVersionsNumberByNumber() {
		XCTAssertTrue(NewMainViewModel.isVersion("3.9.1", olderThan: "3.12.0"))
		XCTAssertTrue(NewMainViewModel.isVersion("3.11.1", olderThan: "3.12.0"))
		XCTAssertTrue(NewMainViewModel.isVersion("3.12.0", olderThan: "3.12.1"))
		XCTAssertTrue(NewMainViewModel.isVersion("2.99.99", olderThan: "3.0.0"))
		XCTAssertFalse(NewMainViewModel.isVersion("3.12.0", olderThan: "3.9.1"))
		XCTAssertFalse(NewMainViewModel.isVersion("3.12.0", olderThan: "3.12.0"))
	}

	func testMissingPartsCountAsZero() {
		XCTAssertFalse(NewMainViewModel.isVersion("3.12", olderThan: "3.12.0"))
		XCTAssertFalse(NewMainViewModel.isVersion("3.12.0", olderThan: "3.12"))
		XCTAssertTrue(NewMainViewModel.isVersion("3.12", olderThan: "3.12.1"))
	}

	func testPromptsWhenTheStoreHasANewerVersion() {
		XCTAssertTrue(NewMainViewModel.shouldPromptUpgrade(installed: "3.11.1", storeVersion: "3.12.0", lastPrompted: nil))
	}

	func testPromptsAgainForTheNextVersion() {
		XCTAssertTrue(NewMainViewModel.shouldPromptUpgrade(installed: "3.11.1", storeVersion: "3.13.0",
		                                                   lastPrompted: "3.12.0"))
	}

	func testPromptsOncePerStoreVersion() {
		XCTAssertFalse(NewMainViewModel.shouldPromptUpgrade(installed: "3.11.1", storeVersion: "3.12.0",
		                                                    lastPrompted: "3.12.0"))
	}

	func testNoPromptWhenUpToDateOrAhead() {
		// up to date
		XCTAssertFalse(NewMainViewModel.shouldPromptUpgrade(installed: "3.12.0", storeVersion: "3.12.0", lastPrompted: nil))
		// TestFlight and Xcode builds are ahead of the App Store
		XCTAssertFalse(NewMainViewModel.shouldPromptUpgrade(installed: "3.13.0", storeVersion: "3.12.0", lastPrompted: nil))
	}
}

final class LastPromptedAppStoreVersionTests: XCTestCase {
	private var saved: String?

	override func setUp() {
		super.setUp()
		saved = UserDefaults.lastPromptedAppStoreVersion
	}

	override func tearDown() {
		UserDefaults.lastPromptedAppStoreVersion = saved
		super.tearDown()
	}

	func testStoresAndClearsTheVersion() {
		UserDefaults.lastPromptedAppStoreVersion = "3.12.0"
		XCTAssertEqual(UserDefaults.lastPromptedAppStoreVersion, "3.12.0")

		UserDefaults.lastPromptedAppStoreVersion = nil
		XCTAssertNil(UserDefaults.lastPromptedAppStoreVersion)
	}
}
