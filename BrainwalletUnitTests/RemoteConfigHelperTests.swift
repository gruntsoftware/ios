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

	func testSeparateInstancesAreSafeWithoutFirebase() {
		XCTAssertEqual(RemoteConfigHelper().getString(key: RemoteConfigKeys.keyProdApiBaseurl.rawValue), "")
	}

	func testShopViewModelInitDoesNotNeedFirebase() {
		let viewModel = ShopBentoViewModel()
		XCTAssertFalse(viewModel.cardsAreLoaded)
	}
}
