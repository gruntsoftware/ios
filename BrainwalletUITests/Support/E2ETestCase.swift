//
//  E2ETestCase.swift
//  BrainwalletUITests
//

import XCTest

/// Base class for the end-to-end tests. Each test starts from a state it chooses, with no live services.
/// See `E2ETestMode` in the app for what the launch environment does.
/// Launching erases the Brainwallet wallet stored on that simulator.
class E2ETestCase: XCTestCase {
    enum StartState {
        case noWallet
        case wallet
        case fundedWallet
    }

    /// What `E2ETestMode` seeds
    static let walletPIN = "2580"
    static let wrongPins = ["1379", "4680", "9731"]
    static var wrongPin: String { wrongPins[0] }
    static let seedWords = "kind butter gasp around unfair tape again suit else example toast orphan"
        .components(separatedBy: " ")
    /// The phrase's first receive address (m/0'/0/0), derived outside the app with a separate BIP32 implementation
    static let firstReceiveAddress = "LebqKWK9jCJeubpPvbKzQzZe5Zufr1RN3v"

    let app = XCUIApplication()
    var screens: Screens { Screens(app: app) }

    override func setUpWithError() throws {
        try super.setUpWithError()
        continueAfterFailure = false
        app.launchArguments = ["-AppleLanguages", "(en)", "-AppleLocale", "en_US"]
    }

    override func tearDownWithError() throws {
        app.terminate()
        try super.tearDownWithError()
    }

    func launch(_ state: StartState) {
        app.launchEnvironment = ["E2E_MODE": "1", "E2E_RESET": "1"]
        switch state {
        case .noWallet: break
        case .wallet: app.launchEnvironment["E2E_SEED"] = "wallet"
        case .fundedWallet: app.launchEnvironment["E2E_SEED"] = "funded"
        }
        app.launch()
    }

    /// Quits and opens the app again, keeping everything it stored.
    func relaunch() {
        app.terminate()
        app.launchEnvironment = ["E2E_MODE": "1"]
        app.launch()
    }

    func launchUnlocked(_ state: StartState = .wallet) {
        launch(state)
        screens.assertLocked()
        screens.enterPIN(Self.walletPIN)
        screens.assertMainShown()
    }
}
