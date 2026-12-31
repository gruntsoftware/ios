//
//  UnlockE2ETests.swift
//  BrainwalletUITests
//

import XCTest

final class UnlockE2ETests: E2ETestCase {

    func testOnlyTheRightPINOpensTheWallet() {
        launch(.wallet)
        screens.assertLocked()
        screens.enterRefusedPIN(Self.wrongPin)

        screens.enterPIN(Self.walletPIN)
        screens.assertMainShown()
    }

    func testThreeWrongPINsLockTheWalletEvenAfterReopening() {
        launch(.wallet)
        screens.assertLocked()
        XCTAssertFalse(screens.lockoutMessage.exists)
        // Different PINs, because repeating one is not counted as a new guess
        for wrongPin in Self.wrongPins { screens.enterRefusedPIN(wrongPin) }
        screens.lockoutMessage.awaited()
        screens.enterRefusedPIN(Self.walletPIN)

        relaunch()
        screens.assertLocked()
        screens.lockoutMessage.awaited()
        screens.enterRefusedPIN(Self.walletPIN)
    }
}
