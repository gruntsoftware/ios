//
//  Screens.swift
//  BrainwalletUITests
//

import XCTest

extension XCUIElement {
    /// Waits for the element, failing the test if it doesn't appear.
    @discardableResult
    func awaited(_ timeout: TimeInterval = 15, file: StaticString = #filePath, line: UInt = #line) -> XCUIElement {
        XCTAssertTrue(waitForExistence(timeout: timeout), "\(self) did not appear", file: file, line: line)
        return self
    }

    func waitUntil(_ condition: String, timeout: TimeInterval = 15) -> Bool {
        let expectation = XCTNSPredicateExpectation(predicate: NSPredicate(format: condition), object: self)
        return XCTWaiter().wait(for: [expectation], timeout: timeout) == .completed
    }
}

/// Steps shared by several tests, in terms of what a person does on each screen.
struct Screens {
    let app: XCUIApplication

    // MARK: - PIN

    func enterPIN(_ digits: String, file: StaticString = #filePath, line: UInt = #line) {
        for digit in digits {
            app.buttons["passcodeKey\(digit)"].firstMatch.awaited(file: file, line: line).tap()
        }
    }

    func assertLocked(file: StaticString = #filePath, line: UInt = #line) {
        let footer = lockScreenFooter.awaited(file: file, line: line)
        XCTAssertTrue(footer.waitUntil("isHittable == true"), "The lock screen is covered", file: file, line: line)
    }

    /// Enters a PIN that must not open the wallet. The wait also lets the keypad clear for the next attempt.
    func enterRefusedPIN(_ digits: String, file: StaticString = #filePath, line: UInt = #line) {
        enterPIN(digits, file: file, line: line)
        XCTAssertFalse(isMainShown(within: 4), "The wallet opened", file: file, line: line)
        assertLocked(file: file, line: line)
    }

    private var lockScreenFooter: XCUIElement {
        app.descendants(matching: .any)["Lock Screen Footer View"].firstMatch
    }

    var lockoutMessage: XCUIElement { app.staticTexts["walletDisabledMessage"] }

    // MARK: - Main

    var settingsButton: XCUIElement { app.buttons["settingsButton"] }

    func assertMainShown(file: StaticString = #filePath, line: UInt = #line) {
        XCTAssertTrue(isMainShown(within: 20), "The main screen did not open", file: file, line: line)
    }

    private func isMainShown(within timeout: TimeInterval) -> Bool {
        let settings = app.buttons["settingsButton"].firstMatch
        let shown = XCTNSPredicateExpectation(predicate: NSPredicate { _, _ in
            settings.exists && !lockScreenFooter.exists
        }, object: nil)
        return XCTWaiter().wait(for: [shown], timeout: timeout) == .completed
    }

    /// Opens the receive sheet and returns the address it shows.
    func receiveAddress(file: StaticString = #filePath, line: UInt = #line) -> String {
        app.buttons["buyReceiveTabBarItem"].tap()
        let button = app.buttons["receiveAddressButton"].firstMatch.awaited(file: file, line: line)
        XCTAssertTrue(button.waitUntil("label MATCHES '[LM][A-Za-z0-9]{25,}.*'"), "No address shown", file: file, line: line)
        return button.label.components(separatedBy: ",").first ?? ""
    }

    // MARK: - Onboarding

    func openNewWalletPasscode() {
        app.buttons["readyCreateNewBrainwalletButton"].awaited().tap()
        app.buttons["setupPasscodeButton"].awaited().tap()
    }

    func openRestorePasscode() {
        app.buttons["restoreYourBrainwalletButton"].awaited().tap()
        app.buttons["restorePasscodeButton"].awaited().tap()
    }

    func setAndConfirmPIN(_ digits: String) {
        app.staticTexts["Set app passcode"].awaited()
        enterPIN(digits)
        app.staticTexts["Confirm passcode"].awaited()
        enterPIN(digits)
    }

    func enterSeedWords(_ words: [String]) {
        for (index, word) in words.enumerated() {
            let field = app.textFields["restoreWordField\(index + 1)"].awaited()
            field.tap()
            field.typeText(word)
            app.buttons.matching(identifier: "restoreWordSuggestion")
                .matching(NSPredicate(format: "label == %@", word)).firstMatch.awaited().tap()
        }
    }
}
