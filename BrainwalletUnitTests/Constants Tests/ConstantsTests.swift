import XCTest
@testable import brainwallet

@MainActor
final class ConstantsTests: XCTestCase {
    // MARK: - Protocol / Domain Constants
    
    func testKPinDigitConstant() {
        XCTAssertEqual(kPinDigitConstant, 4)
    }
    
    func testKSeedPhraseLength() {
        XCTAssertEqual(kSeedPhraseLength, 12)
    }
    
    // MARK: - Dust Threshold
    
    /// The standard P2PKH dust limit is 546 litoshis.
    /// Derived from Litecoin Core: (34 output bytes + 148 input bytes) * 3 * minRelayFee(1 lit/byte)
    /// Any output below this value will be rejected by the network with error code -26 (dust).
    func testLitoshiDustThresholdIsStandardP2PKH() {
        XCTAssertEqual(litoshiDustThreshold, 546,
                       "Dust threshold must equal 546 litoshis — the standard P2PKH minimum enforced by Litecoin Core")
    }
    
    // MARK: - C Struct: Monetary Constants
    
    func testMaxMoneyMatchesLitecoinSupply() {
        // 84 million LTC × 100,000,000 litoshis/LTC
        let expectedMaxMoney: UInt64 = 84_000_000 * 100_000_000
        XCTAssertEqual(C.maxMoney, expectedMaxMoney)
    }
    
    func testSatoshisPerCoin() {
        XCTAssertEqual(C.satoshis, 100_000_000)
    }
    
    func testLitoshisPerCoin() {
        XCTAssertEqual(C.litoshis, 100_000_000)
    }
    
    // MARK: - C Struct: Network Port
    
    func testStandardMainnetPort() {
        // This test is only meaningful when running against mainnet configuration.
        // Xcode Cloud and CI run unit tests in debug, not testnet, so guard accordingly.
        guard !E.isTestnet else { return }
        XCTAssertEqual(C.standardPort, 9333)
    }
    
    // MARK: - URL Strings
    
    func testAppStoreAdamID() {
        XCTAssertFalse(BrainwalletAppStore.adamIDString.isEmpty)
        // Adam IDs are numeric strings
        XCTAssertNotNil(Int(BrainwalletAppStore.adamIDString))
    }
    
    func testExplorerURLsAreNonEmpty() {
        XCTAssertFalse(explorerURLs.isEmpty)
    }
    
    func testExplorerURLsAllUseHTTPS() {
        for url in explorerURLs {
            XCTAssertTrue(url.hasPrefix("https://"), "Explorer URL should use HTTPS: \(url)")
        }
    }
    
    func testAPIServerBaseURL() {
        XCTAssertTrue(APIServer.baseUrl.hasPrefix("https://"))
        XCTAssertFalse(APIServer.baseUrl.isEmpty)
    }
    
    // MARK: - FalsePositiveRates
    
    func testFalsePositiveRatesAreAscending() {
        XCTAssertLessThan(FalsePositiveRates.lowPrivacy.rawValue,
                          FalsePositiveRates.semiPrivate.rawValue)
        XCTAssertLessThan(FalsePositiveRates.semiPrivate.rawValue,
                          FalsePositiveRates.anonymous.rawValue)
    }
}
