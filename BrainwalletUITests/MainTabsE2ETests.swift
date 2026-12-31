//
//  MainTabsE2ETests.swift
//  BrainwalletUITests
//

import XCTest

final class MainTabsE2ETests: E2ETestCase {

    func testReceiveAddressCanBeCopied() {
        launchUnlocked()
        XCTAssertEqual(screens.receiveAddress(), Self.firstReceiveAddress)
        app.buttons["receiveAddressButton"].firstMatch.tap()
        app.staticTexts["New address copied"].awaited()
    }

    func testShareMessageCanBeCopied() {
        launchUnlocked()
        app.buttons["shareBarItem"].tap()
        let message = app.textViews["shareMessage"].awaited()
        XCTAssertFalse((message.value as? String ?? "").isEmpty)
        app.buttons["buttonCopy"].tap()
        app.alerts["Copied to clipboard."].awaited()
    }

    func testHistoryShowsTheWalletsTransactions() {
        launchUnlocked(.fundedWallet)
        let history = app.buttons["historyHubTabBarItem"].awaited()
        XCTAssertTrue(history.waitUntil("isEnabled == true"))
        history.tap()
        app.descendants(matching: .any)["transactionDetailBentoView"].firstMatch.awaited()

        history.tap()
        XCTAssertTrue(app.descendants(matching: .any)["transactionDetailBentoView"].firstMatch
            .waitUntil("exists == false"))
    }
}
