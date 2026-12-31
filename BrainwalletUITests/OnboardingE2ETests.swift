//
//  OnboardingE2ETests.swift
//  BrainwalletUITests
//

import XCTest

final class OnboardingE2ETests: E2ETestCase {

    func testCreatingAWalletOpensItAndThenAsksForThePIN() {
        launch(.noWallet)
        screens.openNewWalletPasscode()
        screens.setAndConfirmPIN(Self.walletPIN)

        XCTAssertTrue(app.staticTexts["seedWord12"].awaited().waitUntil("label != ''"))
        let words = (1 ... 12).map { app.staticTexts["seedWord\($0)"].label }
        XCTAssertTrue(words.allSatisfy { !$0.isEmpty }, "Every seed word must be shown")
        app.buttons["seedWordsSavedButton"].tap()

        for (index, word) in words.enumerated() { place(word, inSlot: index + 1) }
        let done = app.buttons["proveSeedDoneButton"]
        XCTAssertTrue(done.waitUntil("label == 'Done'"))
        done.tap()
        screens.assertMainShown()

        relaunch()
        screens.assertLocked()
        screens.enterPIN(Self.walletPIN)
        screens.assertMainShown()
    }

    func testConfirmingWithADifferentPINDoesNotAdvance() {
        launch(.noWallet)
        screens.openNewWalletPasscode()
        app.staticTexts["Set app passcode"].awaited()
        screens.enterPIN(Self.walletPIN)
        app.staticTexts["Confirm passcode"].awaited()

        screens.enterPIN(Self.wrongPin)
        XCTAssertFalse(app.staticTexts["seedWord1"].waitForExistence(timeout: 2))

        screens.enterPIN(Self.walletPIN)
        app.staticTexts["seedWord1"].awaited()
    }

    func testRestoringAPhraseOpensThatWallet() {
        launch(.noWallet)
        screens.openRestorePasscode()
        screens.setAndConfirmPIN(Self.walletPIN)
        screens.enterSeedWords(Self.seedWords)

        let done = app.buttons["restoreDoneButton"].awaited()
        XCTAssertTrue(done.waitUntil("isEnabled == true"))
        done.tap()
        screens.assertMainShown()

        XCTAssertEqual(screens.receiveAddress(), Self.firstReceiveAddress)
    }

    func testAPhraseWithABadChecksumCannotBeRestored() {
        launch(.noWallet)
        screens.openRestorePasscode()
        screens.setAndConfirmPIN(Self.walletPIN)
        var words = Self.seedWords
        words.swapAt(0, 1)
        screens.enterSeedWords(words)

        let done = app.buttons["restoreDoneButton"].awaited()
        XCTAssertFalse(done.waitUntil("isEnabled == true", timeout: 2))
    }

    private func place(_ word: String, inSlot slot: Int) {
        let pile = app.staticTexts.matching(identifier: "draggableSeedWord")
        let source = pile.matching(NSPredicate(format: "label == %@", word)).firstMatch.awaited()
        let remaining = pile.count
        source.press(forDuration: 0.8, thenDragTo: app.staticTexts["wordBucket\(slot)"],
                     withVelocity: .default, thenHoldForDuration: 0.3)
        let placed = XCTNSPredicateExpectation(predicate: NSPredicate(format: "count == %d", remaining - 1), object: pile)
        XCTAssertEqual(XCTWaiter().wait(for: [placed], timeout: 5), .completed, "Word \(slot) was not placed")
    }
}
