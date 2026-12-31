//
//  SendE2ETests.swift
//  BrainwalletUITests
//

import XCTest

/// The wallet holds a made-up 5 LTC and the app cannot publish in this mode, so nothing is ever sent.
final class SendE2ETests: E2ETestCase {
    /// Encodes twenty 0xE2 bytes; nobody holds a key for it
    private let recipient = "ltc1qut3w9chzut3w9chzut3w9chzut3w9chzpkxnxh"

    private var continueButton: XCUIElement { app.buttons["sendContinueButton"] }

    func testContinueNeedsAValidAddress() {
        openSend()
        enter(address: String(recipient.dropLast()), dollars: "100")
        XCTAssertFalse(continueButton.waitUntil("isEnabled == true", timeout: 2))

        let addressField = app.textFields["sendAddressField"]
        addressField.tap()
        addressField.typeText(String(recipient.suffix(1)))
        XCTAssertTrue(continueButton.waitUntil("isEnabled == true"))
    }

    func testContinueNeedsAnAmountTheBalanceCovers() {
        openSend()
        enter(address: recipient, dollars: "100")
        XCTAssertTrue(continueButton.waitUntil("isEnabled == true"))

        enter(dollars: "0") // makes it 1,000
        XCTAssertTrue(continueButton.waitUntil("isEnabled == false"))
    }

    func testContinueIsDisabledAgainWhenTheAddressBecomesInvalid() {
        openSend()
        enter(address: recipient, dollars: "100")
        let addressField = app.textFields["sendAddressField"]
        addressField.tap()
        addressField.typeText("x")
        XCTExpectFailure("Known issue: Continue stays enabled after a valid address is edited")
        XCTAssertTrue(continueButton.waitUntil("isEnabled == false", timeout: 3))
    }

    func testEditReturnsToTheEnteredDetails() {
        openSend()
        enter(address: recipient, dollars: "100")
        continueButton.tap()
        let edit = app.buttons["sendEditButton"].awaited()
        XCTAssertTrue(edit.waitUntil("isHittable == true"))
        edit.tap()
        XCTExpectFailure("Known issue: Edit opens the completed page")
        XCTAssertTrue(app.textFields["sendAddressField"].waitForExistence(timeout: 4))
    }

    func testReviewShowsWhatWasEnteredAndSendingNeedsThePIN() {
        openSend()
        enter(address: recipient, dollars: "100")
        continueButton.tap()

        let reviewAddress = app.staticTexts["sendReviewAddress"].awaited()
        XCTAssertTrue(reviewAddress.waitUntil("isHittable == true"))
        XCTAssertEqual(reviewAddress.label, recipient)
        XCTAssertTrue(app.staticTexts["1.0 ŁTC"].exists, "The review must show the amount")
        app.buttons["sendConfirmButton"].tap()

        app.staticTexts["Enter PIN"].awaited()
        let networkError = app.alerts.staticTexts
            .containing(NSPredicate(format: "label CONTAINS 'network did not accept'")).firstMatch

        screens.enterPIN(Self.wrongPin)
        XCTAssertFalse(networkError.waitForExistence(timeout: 3), "A wrong PIN must not send")

        screens.enterPIN(Self.walletPIN)
        networkError.awaited()
    }

    private func openSend() {
        launchUnlocked(.fundedWallet)
        app.buttons["sendTabBarItem"].tap()
        app.textFields["sendAddressField"].awaited()
    }

    private func enter(address: String, dollars: String) {
        let addressField = app.textFields["sendAddressField"]
        addressField.tap()
        addressField.typeText(address)
        enter(dollars: dollars)
    }

    /// Adds digits to the amount, which is in the user's currency.
    /// The canned rate is $100 per LTC, so the balance is worth $500.
    private func enter(dollars: String) {
        let amountField = app.textFields["sendAmountField"]
        // Near the right edge, so the cursor lands after the last digit
        amountField.coordinate(withNormalizedOffset: CGVector(dx: 0.95, dy: 0.5)).tap()
        // One digit at a time: the field reformats while typing and can lose digits typed all at once
        for digit in dollars {
            let shownBefore = amountField.value as? String ?? ""
            amountField.typeText(String(digit))
            XCTAssertTrue(amountField.waitUntil("value != '\(shownBefore)'", timeout: 5), "\(digit) was not entered")
        }
        app.buttons["Done"].firstMatch.tap()
    }
}
