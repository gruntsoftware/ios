@testable import brainwallet
import XCTest

class SpendingLimitTests: XCTestCase {
	private let walletManager: WalletManager = try! WalletManager(store: Store(), dbPath: nil)

	override func setUp() {
		super.setUp()
		clearKeychain()
		_ = walletManager.setRandomSeedPhrase()
	}

	func testDefaultValue() {
		UserDefaults.standard.removeObject(forKey: "SPEND_LIMIT_AMOUNT")
		XCTAssertTrue(walletManager.spendingLimit == 0, "Default value should be 0")
	}
}
