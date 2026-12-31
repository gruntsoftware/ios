//
//  SettingsE2ETests.swift
//  BrainwalletUITests
//

import XCTest

final class SettingsE2ETests: E2ETestCase {

    func testLockingFromSettingsAsksForThePINAgain() {
        launchUnlocked()
        openSettings()
        app.buttons["settingsLockButton"].tap()

        screens.assertLocked()
        screens.enterRefusedPIN(Self.wrongPin)
        screens.enterPIN(Self.walletPIN)
        screens.assertMainShown()
    }

    func testSeedPhraseIsShownOnlyWithThePIN() {
        launchUnlocked()
        openSettings()
        app.buttons["settingsSecurityButton"].tap()
        let seedPhraseButton = app.buttons["settingsSeedPhraseButton"].awaited()
        XCTAssertTrue(seedPhraseButton.waitUntil("isHittable == true"))
        seedPhraseButton.tap()

        app.secureTextFields["seedPhrasePINField"].awaited().tap()
        submitPIN(Self.wrongPin)
        XCTAssertFalse(app.staticTexts["seedWord1"].waitForExistence(timeout: 2))

        submitPIN(Self.walletPIN)
        app.staticTexts["seedWord1"].awaited()
        XCTAssertEqual((1 ... 12).map { app.staticTexts["seedWord\($0)"].label }, Self.seedWords)
    }

    private func openSettings() {
        screens.settingsButton.tap()
        XCTAssertTrue(app.buttons["settingsLockButton"].awaited().waitUntil("isHittable == true"))
    }

    private func submitPIN(_ digits: String) {
        app.secureTextFields["seedPhrasePINField"].typeText(String(repeating: XCUIKeyboardKey.delete.rawValue, count: 4) + digits)
        app.buttons["Done"].firstMatch.awaited().tap()
    }
}
