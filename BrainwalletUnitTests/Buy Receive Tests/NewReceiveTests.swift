//
// NewReceiveViewModelTests
//  brainwallet
//
//  Created by Kerry Washington on 01/06/2025.
//  Copyright © 2025 Grunt Software, LTD. All rights reserved.

import XCTest
@testable import brainwallet

@MainActor
class NewReceiveViewModelTests: XCTestCase {
    var mockWalletManager: WalletManager!
    
    override func setUp() {
        super.setUp()
        guard let tempWalletManager = try? WalletManager(store: Store(), dbPath: nil) else {
            assertionFailure("WalletManager no initialized")
            return
        }
        mockWalletManager = tempWalletManager
    }
    
    // MARK: - Currency Selection Tests
    
    func testCurrencyFromCode() {
        // Test the from(code:) method if it exists on SupportedFiatCurrencies
        let usdCurrency = SupportedFiatCurrency.from(code: "USD")
        let invalidCurrency = SupportedFiatCurrency.from(code: "INVALID")
        
        XCTAssertEqual(usdCurrency, .USD)
        XCTAssertNil(invalidCurrency)
    }
    
    // MARK: - IP Address Tests

    func testBuildUnsignedMoonPayUrlUsesCachedIPAddress() {
        let spy = PublicIPAddressFetchingSpy()
        spy.providedIPAddress = "198.51.100.7"

        let viewModelWithSpy = NewReceiveViewModel(store: Store(),
                                                    walletManager: mockWalletManager,
                                                    canUserBuy: false,
                                                    ipAddressFetcher: spy)

        let expectation = expectation(description: "signingData reflects the cached IP")
        DispatchQueue.main.async {
            let signingData = viewModelWithSpy.buildUnsignedMoonPayUrl()
            XCTAssertEqual(signingData.ipAddress, "198.51.100.7")
            expectation.fulfill()
        }
        waitForExpectations(timeout: 1.0)
    }

    func testSignAndFetchMoonPayUrlResolvesIPBeforeSigningWhenNotYetCached() {
        let spy = PublicIPAddressFetchingSpy()
        spy.providedIPAddress = "198.51.100.7"

        let viewModelWithSpy = NewReceiveViewModel(store: Store(),
                                                    walletManager: mockWalletManager,
                                                    canUserBuy: false,
                                                    ipAddressFetcher: spy)

        // The init-time prefetch's completion is queued on the main run loop
        // but hasn't run yet, so this is still deterministically empty here.
        XCTAssertEqual(viewModelWithSpy.cachedIPAddress, "")

        viewModelWithSpy.signAndFetchMoonPayUrl()

        let expectation = expectation(description: "cachedIPAddress resolved before signing")
        DispatchQueue.main.async {
            XCTAssertEqual(viewModelWithSpy.cachedIPAddress, "198.51.100.7")
            XCTAssertEqual(spy.fetchCallCount, 2, "one fetch from init, one from signAndFetchMoonPayUrl")
            expectation.fulfill()
        }
        waitForExpectations(timeout: 1.0)
    }

    func testSignAndFetchMoonPayUrlReusesCachedIPAddressWithoutRefetching() {
        let spy = PublicIPAddressFetchingSpy()
        spy.providedIPAddress = "198.51.100.7"

        let viewModelWithSpy = NewReceiveViewModel(store: Store(),
                                                    walletManager: mockWalletManager,
                                                    canUserBuy: false,
                                                    ipAddressFetcher: spy)

        let readyExpectation = expectation(description: "init-time prefetch settles")
        DispatchQueue.main.async {
            readyExpectation.fulfill()
        }
        waitForExpectations(timeout: 1.0)

        XCTAssertEqual(viewModelWithSpy.cachedIPAddress, "198.51.100.7")
        XCTAssertEqual(spy.fetchCallCount, 1)

        viewModelWithSpy.signAndFetchMoonPayUrl()

        XCTAssertEqual(spy.fetchCallCount, 1, "should reuse the cached IP instead of fetching again")
    }
}

// MARK: - Test Doubles

final class PublicIPAddressFetchingSpy: PublicIPAddressFetching {
    var providedIPAddress: String = ""
    private(set) var fetchCallCount = 0

    func fetchPublicIPAddress(completion: @escaping (String) -> Void) {
        fetchCallCount += 1
        completion(providedIPAddress)
    }
}
