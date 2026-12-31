//
//  E2ETestMode.swift
//  brainwallet
//
//  Copyright © 2026 Grunt Software, LTD. All rights reserved.
//

// Launch support for the end-to-end tests in BrainwalletUITests.
// Debug simulator builds only: device and Release builds contain none of this.
#if DEBUG && targetEnvironment(simulator)
import BRCore
import Foundation
import Security

/// Set through `XCUIApplication.launchEnvironment`:
///   E2E_MODE=1       canned network responses, no Litecoin peers, no analytics
///   E2E_RESET=1      erase this simulator's wallet, settings and databases before launch
///   E2E_SEED=wallet  start with the public test phrase and PIN
///   E2E_SEED=funded  the same, with one made-up incoming transaction
enum E2ETestMode {
    private static let environment = ProcessInfo.processInfo.environment

    static let isActive = environment["E2E_MODE"] == "1"

    /// The public phrase from the unit tests. Never send funds to it.
    private static let seedPhrase = "kind butter gasp around unfair tape again suit else example toast orphan"
    private static let walletPIN = "2580"
    private static let fundedAmount: UInt64 = 500_000_000 // 5 LTC, in litoshis

    /// Call before anything reads the keychain, UserDefaults or the wallet database.
    static func prepareForLaunch() {
        guard isActive else { return }
        URLProtocol.registerClass(E2EURLProtocol.self)
        if environment["E2E_RESET"] == "1" { eraseStoredState() }
    }

    static func seedWalletIfNeeded(_ walletManager: WalletManager) {
        guard isActive, let seed = environment["E2E_SEED"] else { return }
        guard walletManager.setSeedPhrase(seedPhrase),
              walletManager.forceSetPin(newPin: walletPIN, seedPhrase: seedPhrase)
        else { fatalError("E2E: could not seed the wallet. Launch with E2E_RESET=1.") }

        if seed == "funded" { addIncomingTransaction(to: walletManager) }
    }

    private static func eraseStoredState() {
        SecItemDelete([kSecClass as String: kSecClassGenericPassword] as CFDictionary)
        if let bundleId = Bundle.main.bundleIdentifier {
            UserDefaults.standard.removePersistentDomain(forName: bundleId)
        }
        let files = FileManager.default
        guard let documents = files.urls(for: .documentDirectory, in: .userDomainMask).first else { return }
        let contents = (try? files.contentsOfDirectory(at: documents, includingPropertiesForKeys: nil)) ?? []
        contents.forEach { try? files.removeItem(at: $0) }
    }

    /// Spends an output that does not exist, so nothing built on it is valid on the real network.
    private static func addIncomingTransaction(to walletManager: WalletManager) {
        guard let wallet = walletManager.wallet, let draft = BRTransactionNew() else {
            fatalError("E2E: no wallet to fund")
        }
        defer { BRTransactionFree(draft) }

        let address = wallet.receiveAddress
        var script = [UInt8](repeating: 0, count: BRAddressScriptPubKey(nil, 0, address))
        BRAddressScriptPubKey(&script, script.count, address)

        var madeUpHash = UInt256()
        withUnsafeMutableBytes(of: &madeUpHash) { $0.initializeMemory(as: UInt8.self, repeating: 0xE2) }
        let placeholderSignature: [UInt8] = [0x01, 0x01]
        BRTransactionAddInput(draft, madeUpHash, 0, fundedAmount, nil, 0,
                              placeholderSignature, placeholderSignature.count, UInt32.max)
        BRTransactionAddOutput(draft, fundedAmount, script, script.count)

        // Parsing the serialized form fills in the transaction hash
        var bytes = [UInt8](repeating: 0, count: BRTransactionSerialize(draft, nil, 0))
        guard BRTransactionSerialize(draft, &bytes, bytes.count) == bytes.count,
              let transaction = BRTransactionParse(bytes, bytes.count)
        else { fatalError("E2E: could not build the incoming transaction") }
        transaction.pointee.blockHeight = 2_500_000
        transaction.pointee.timestamp = 1_700_000_000

        guard BRWalletRegisterTransaction(wallet.cPointer, transaction) != 0 else {
            fatalError("E2E: could not add the incoming transaction")
        }
    }
}

/// Answers the app's own requests with made-up data. Anything else fails, so tests never use live services.
final class E2EURLProtocol: URLProtocol {
    private static let responses: [String: String] = [
        "/v1/rates": #"[{"code":"USD","name":"US Dollar","n":100.0},{"code":"EUR","name":"Euro","n":90.0},{"code":"GBP","name":"British Pound","n":80.0}]"#,
        "/v3/countries": #"[{"alpha2":"US","alpha3":"USA","name":"United States","isBuyAllowed":true,"isSellAllowed":true,"isAllowed":true}]"#,
        "/v1/moonpay/buy-quote": #"{"data":{"baseCurrencyAmount":210,"quoteCurrencyAmount":2.1,"quoteCurrency":{"code":"ltc"},"baseCurrency":{"code":"usd","minBuyAmount":20,"maxBuyAmount":20000}}}"#,
        "/v1/litecoin/nodes": "[]",
        "/v1/litecoin/compact-filter-nodes": "[]"
    ]

    override class func canInit(with request: URLRequest) -> Bool {
        ["http", "https"].contains(request.url?.scheme ?? "")
    }

    override class func canonicalRequest(for request: URLRequest) -> URLRequest { request }

    override func startLoading() {
        guard let url = request.url, let body = Self.responses[url.path],
              let response = HTTPURLResponse(url: url, statusCode: 200, httpVersion: "HTTP/1.1",
                                             headerFields: ["Content-Type": "application/json"])
        else {
            // Host and path only: query strings can hold keys and signatures
            NSLog("E2E: blocked request to %@%@", request.url?.host ?? "", request.url?.path ?? "")
            client?.urlProtocol(self, didFailWithError: URLError(.notConnectedToInternet))
            return
        }
        client?.urlProtocol(self, didReceive: response, cacheStoragePolicy: .notAllowed)
        client?.urlProtocol(self, didLoad: Data(body.utf8))
        client?.urlProtocolDidFinishLoading(self)
    }

    override func stopLoading() {}
}
#endif
