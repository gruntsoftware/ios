@testable import brainwallet
import XCTest

class WalletAuthenticationTests: XCTestCase {
	private let walletManager: WalletManager = try! WalletManager(store: Store(), dbPath: nil)
	private let pin = "123456"
	/// Fixed clock for the lockout tests, so they never sleep
	private let base: TimeInterval = 1_800_000_000

	override func setUp() {
		super.setUp()
		clearKeychain()
		guard walletManager.noWallet else { XCTFail("Wallet should not exist"); return }
		guard walletManager.setRandomSeedPhrase() != nil else { XCTFail("Phrase should not be nil"); return }
		// Setting the first PIN also forgets wrong PINs remembered from earlier tests
		guard walletManager.forceSetPin(newPin: pin) else { XCTFail("Setting PIN should succeed"); return }
	}

	override func tearDown() {
		super.tearDown()
		clearKeychain()
	}

	func testAuthentication() {
		XCTAssert(walletManager.authenticate(pin: pin), "Authentication should succeed.")
	}

	// MARK: - PIN lockout

	func testThirdWrongPinLocksWalletAndRefusesCorrectPin() {
		XCTAssertFalse(walletManager.authenticate(pin: "654321", now: base))
		XCTAssertFalse(walletManager.authenticate(pin: "839405", now: base + 10))
		XCTAssertEqual(walletManager.walletDisabledUntil, 0, "Two wrong PINs should not lock the wallet")

		XCTAssertFalse(walletManager.authenticate(pin: "127345", now: base + 20))

		XCTAssertEqual(walletManager.walletDisabledUntil, base + 80, "The lockout is 60 s from the third wrong PIN")
		XCTAssertFalse(walletManager.authenticate(pin: pin, now: base + 21), "A locked wallet should refuse the correct PIN")
	}

	func testLockoutEndsAtExpiryAndCorrectPinResetsTheCount() {
		for wrongPin in ["654321", "839405", "127345"] {
			XCTAssertFalse(walletManager.authenticate(pin: wrongPin, now: base))
		}

		// Attempts while locked must neither count nor restart the wait
		XCTAssertFalse(walletManager.authenticate(pin: "555555", now: base + 30))
		XCTAssertFalse(walletManager.authenticate(pin: pin, now: base + 59))
		XCTAssertEqual(walletManager.walletDisabledUntil, base + 60)

		XCTAssertTrue(walletManager.authenticate(pin: pin, now: base + 60), "The correct PIN should work once the lockout expires")

		XCTAssertFalse(walletManager.authenticate(pin: "654321", now: base + 70))
		XCTAssertFalse(walletManager.authenticate(pin: "839405", now: base + 70))
		XCTAssertEqual(walletManager.walletDisabledUntil, 0, "A successful PIN should restart the count from zero")
	}

	func testLockoutGrowsSixfoldUpToTheEighthFailureWithoutWipingTheWallet() {
		XCTAssertFalse(walletManager.authenticate(pin: "000001", now: base))
		XCTAssertFalse(walletManager.authenticate(pin: "000002", now: base))

		// Seconds of lockout after the 3rd, 4th, ... 10th wrong PIN
		let waits: [TimeInterval] = [60, 360, 2160, 12960, 77760, 466_560, 466_560, 466_560]
		var now = base
		for (index, wait) in waits.enumerated() {
			XCTAssertFalse(walletManager.authenticate(pin: "00001\(index)", now: now))
			XCTAssertEqual(walletManager.walletDisabledUntil, now + wait, "Wrong lockout after failure \(index + 3)")
			now += wait
		}

		XCTAssertFalse(WalletManager.staticNoWallet, "Repeated failures must not wipe the wallet")
		XCTAssertTrue(walletManager.authenticate(pin: pin, now: now))
	}

	func testRepeatedAndWrongLengthPinsAreNotCounted() {
		for attempt in ["654321", "654321", "654321", "", "1234", "12345", "1234567", "839405"] {
			XCTAssertFalse(walletManager.authenticate(pin: attempt, now: base), "\"\(attempt)\" should be refused")
		}
		XCTAssertEqual(walletManager.walletDisabledUntil, 0, "Only two distinct guesses have been made")

		XCTAssertFalse(walletManager.authenticate(pin: "127345", now: base))
		XCTAssertEqual(walletManager.walletDisabledUntil, base + 60, "The third distinct guess should lock the wallet")
	}

	/// seedPhrase(pin:) uses the real clock
	func testWrongPinsThroughSeedPhraseLockTheWallet() {
		let start = Date().timeIntervalSince1970.rounded(.down)
		for wrongPin in ["654321", "839405", "127345"] {
			XCTAssertNil(walletManager.seedPhrase(pin: wrongPin))
		}
		let end = Date().timeIntervalSince1970

		XCTAssertGreaterThanOrEqual(walletManager.walletDisabledUntil, start + 60)
		XCTAssertLessThanOrEqual(walletManager.walletDisabledUntil, end + 60)
		XCTAssertNil(walletManager.seedPhrase(pin: pin), "A locked wallet should not reveal the seed phrase")
	}
}
