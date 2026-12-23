// CurrencyTests.swift
// brainwalletTests
//
// Unit tests for Currency.swift (release/v3.9.2)
// Tests cover: Currency class, GlobalCurrency enum cases, properties,
// lookup, uniqueness invariants, and exhaustive data-integrity checks.

import XCTest
@testable import brainwallet

// MARK: - Currency Class Tests

final class CurrencyClassTests: XCTestCase {
    // MARK: Known valid codes

    func testGetSymbolForCurrencyCode_USD_returnsSymbol() {
        let symbol = Currency.getSymbolForCurrencyCode(code: "USD")
        XCTAssertNotNil(symbol, "USD should return a currency symbol")
    }

    // MARK: Invalid / edge-case codes

    func testGetSymbolForCurrencyCode_invalidCode_returnsNil() {
        let symbol = Currency.getSymbolForCurrencyCode(code: "XYZ")
        XCTAssertNil(symbol, "An unknown currency code should return nil")
    }
}

// MARK: - GlobalCurrency.from(code:)

final class GlobalCurrencyFromCodeTests: XCTestCase {
    // MARK: Invalid lookups

    func testFrom_invalidCode_returnsNil() {
        XCTAssertNil(GlobalCurrency.from(code: "XXX"))
    }

    // MARK: Round-trip invariant

    func testFrom_roundTrip_allCases() {
        // from(code:) must recover every case via its own .code property.
        for currency in GlobalCurrency.allCases {
            let recovered = GlobalCurrency.from(code: currency.code)
            XCTAssertEqual(recovered, currency,
                           "Round-trip failed for \(currency.code)")
        }
    }
}

// MARK: - GlobalCurrency.code

final class GlobalCurrencyCodeTests: XCTestCase {
    // MARK: Invariants across all cases

    func testCode_allCases_isThreeOrFourCharacters() {
        // All ISO 4217 codes are 3 chars; crypto codes in this enum are also 3 chars.
        for currency in GlobalCurrency.allCases {
            let length = currency.code.count
            XCTAssertTrue(length == 3 || length == 4,
                          "\(currency.code) has unexpected length \(length)")
        }
    }

    func testCode_allCases_isUppercase() {
        for currency in GlobalCurrency.allCases {
            XCTAssertEqual(currency.code, currency.code.uppercased(),
                           "\(currency.code) should be uppercase")
        }
    }
}

// MARK: - GlobalCurrency.symbol

final class GlobalCurrencySymbolTests: XCTestCase {
    // MARK: Spot-checks for well-known symbols

    func testSymbol_USD_isDollar() { XCTAssertEqual(GlobalCurrency.USD.symbol, "$") }
    func testSymbol_EUR_isEuro()   { XCTAssertEqual(GlobalCurrency.EUR.symbol, "€") }
    func testSymbol_GBP_isPound()  { XCTAssertEqual(GlobalCurrency.GBP.symbol, "£") }
    func testSymbol_JPY_isYen()    { XCTAssertEqual(GlobalCurrency.JPY.symbol, "¥") }
    func testSymbol_LTC_isLitecoin(){ XCTAssertEqual(GlobalCurrency.LTC.symbol, "Ł") }
    func testSymbol_CAD_isCAD()    { XCTAssertEqual(GlobalCurrency.CAD.symbol, "C$") }
}

// MARK: - GlobalCurrency.fullCurrencyName

final class GlobalCurrencyFullNameTests: XCTestCase {
    // MARK: Spot-checks

    func testFullName_USD() { XCTAssertEqual(GlobalCurrency.USD.fullCurrencyName, "US Dollar") }
    func testFullName_LTC() { XCTAssertEqual(GlobalCurrency.LTC.fullCurrencyName, "Litecoin") }
}

// MARK: - GlobalCurrency.countryFlag

final class GlobalCurrencyFlagTests: XCTestCase {
    // MARK: Spot-checks for country flag emoji

    func testFlag_USD_isUSFlag()  { XCTAssertEqual(GlobalCurrency.USD.countryFlag, "🇺🇸") }
    func testFlag_EUR_isEUFlag()  { XCTAssertEqual(GlobalCurrency.EUR.countryFlag, "🇪🇺") }

    // Crypto cases use a symbol character, not a flag emoji.
    func testFlag_LTC_isLitecoinSymbol(){ XCTAssertEqual(GlobalCurrency.LTC.countryFlag, "Ł") }
}

// MARK: - GlobalCurrency: Cross-property Integrity

final class GlobalCurrencyIntegrityTests: XCTestCase {
    /// Every property on every case must be populated — no accidental empty strings.
    func testAllCases_allProperties_nonEmpty() {
        for currency in GlobalCurrency.allCases {
            XCTAssertFalse(currency.code.isEmpty,             "\(currency): code is empty")
            XCTAssertFalse(currency.symbol.isEmpty,           "\(currency): symbol is empty")
            XCTAssertFalse(currency.fullCurrencyName.isEmpty, "\(currency): fullCurrencyName is empty")
            XCTAssertFalse(currency.countryFlag.isEmpty,      "\(currency): countryFlag is empty")
        }
    }

    /// Codes must be unique — duplicate codes would break `from(code:)` determinism.
    func testAllCases_codes_areUnique() {
        let codes = GlobalCurrency.allCases.map(\.code)
        XCTAssertEqual(codes.count, Set(codes).count,
                       "Duplicate codes found: \(findDuplicates(in: codes))")
    }

    /// Full names must be unique to avoid display ambiguity.
    func testAllCases_fullCurrencyNames_areUnique() {
        let names = GlobalCurrency.allCases.map(\.fullCurrencyName)
        XCTAssertEqual(names.count, Set(names).count,
                       "Duplicate fullCurrencyNames found: \(findDuplicates(in: names))")
    }

    // MARK: - Helpers

    private func findDuplicates(in array: [String]) -> [String] {
        var seen = Set<String>()
        return array.filter { !seen.insert($0).inserted }
    }
}

// MARK: - GlobalCurrency: Known Fiat Currency Membership

final class GlobalCurrencyMembershipTests: XCTestCase {
    private let expectedFiatCodes: Set<String> = [
        "USD", "EUR", "GBP", "JPY", "AUD", "CAD", "CHF", "CNY",
        "HKD", "SGD", "NZD", "SEK", "NOK", "DKK", "MXN", "ZAR",
        "INR", "BRL", "RUB", "KRW", "TRY", "IDR", "SAR", "AED",
        "MYR", "THB", "TWD", "PLN", "HUF", "CZK", "ILS", "CLP",
        "ARS", "PHP", "EGP", "NGN", "PKR", "VND", "BDT", "UAH",
        "KZT", "QAR", "KWD", "IRR", "IQD", "LBP", "ZMW", "ZMK", "XOF", "XPF"
    ]

    func testAllExpectedFiatCodes_arePresentInEnum() {
        let allCodes = Set(GlobalCurrency.allCases.map(\.code))
        for fiat in expectedFiatCodes {
            XCTAssertTrue(allCodes.contains(fiat), "\(fiat) is missing from GlobalCurrency")
        }
    }

    func testCryptoAssets_arePresentInEnum() {
        let expectedCrypto = ["BTC", "ETH", "LTC", "BCH", "ETC"]
        let allCodes = Set(GlobalCurrency.allCases.map(\.code))
        for crypto in expectedCrypto {
            XCTAssertTrue(allCodes.contains(crypto), "\(crypto) is missing from GlobalCurrency")
        }
    }
}
