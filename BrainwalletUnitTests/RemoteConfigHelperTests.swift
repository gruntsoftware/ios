import FirebaseCore
@testable import brainwallet
import XCTest

/// The unit test host returns early from didFinishLaunching, so Firebase is never configured here. Before the fix,
/// the first RemoteConfigHelper access raised "The default FirebaseApp instance must be configured" and took the
/// whole test run down.
final class RemoteConfigHelperTests: XCTestCase {
	func testTestHostHasNoFirebaseApp() {
		XCTAssertNil(FirebaseApp.app(), "these tests cover the unconfigured case")
	}

	func testGettersReturnDefaultsWithoutFirebase() {
		let helper = RemoteConfigHelper.sharedInstance
		let key = RemoteConfigKeys.pathShopContent.rawValue
		XCTAssertEqual(helper.getString(key: key), "")
		XCTAssertEqual(helper.getNumber(key: key), 0)
		XCTAssertFalse(helper.getBool(key: key))
	}

	func testBoolDefaultValueIsUsedWithoutFirebase() {
		let helper = RemoteConfigHelper.sharedInstance
		let key = RemoteConfigKeys.keyFeatureSelectedPeersEnabled.rawValue
		XCTAssertTrue(helper.getBool(key: key, defaultValue: true))
		XCTAssertFalse(helper.getBool(key: key, defaultValue: false))
	}

	func testShopViewModelInitDoesNotNeedFirebase() {
		let viewModel = ShopBentoViewModel()
		XCTAssertFalse(viewModel.cardsAreLoaded)
	}

	@MainActor
	func testBlankBuyTabLabelShowsTranslatedReceive() throws {
		let german = try germanBundle()
		for blank in ["", " \n\t "] {
			XCTAssertEqual(NewMainView.buyTabLabel(remoteValue: blank, bundle: german), "Empfangen Sie")
		}
	}

	@MainActor
	func testBuyTabLabelIsTranslatedWhenKnownAndOtherwiseShownAsWritten() throws {
		let german = try germanBundle()
		XCTAssertEqual(NewMainView.buyTabLabel(remoteValue: " Receive\n", bundle: german), "Empfangen Sie")
		XCTAssertEqual(NewMainView.buyTabLabel(remoteValue: "  Get LTC today \n", bundle: german), "Get LTC today")
	}

	/// The app's German strings, so the expected text does not depend on the simulator's language.
	private func germanBundle() throws -> Bundle {
		let path = try XCTUnwrap(Bundle.main.path(forResource: "de", ofType: "lproj"))
		return try XCTUnwrap(Bundle(path: path))
	}
}
