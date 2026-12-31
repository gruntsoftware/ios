import BRCore
import Foundation
import LocalAuthentication
import SQLite3
import UIKit
import CryptoKit
import FirebaseAnalytics

private let WalletSecAttrService = "ltd.gruntsoftware.brainwallet"
private let BIP39CreationTime = TimeInterval(BIP39_CREATION_TIME) - NSTimeIntervalSince1970

/// WalletAuthenticator is a protocol whose implementors are able to interact with wallet authentication
public protocol WalletAuthenticator {
	var noWallet: Bool { get }
	var apiAuthKey: String? { get }
	var userAccount: [AnyHashable: Any]? { get set }
}

struct NoAuthAuthenticator: WalletAuthenticator {
	let noWallet = true
	let apiAuthKey: String? = nil
	var userAccount: [AnyHashable: Any]?
}

enum BiometricsResult {
	case success
	case cancel
	case fallback
	case failure
}

extension WalletManager: WalletAuthenticator {
	private static var failedPins = [String]()

	/// The lockout stops growing here: 6^5 minutes, about 5.4 days, for each further attempt
	private static let maxPinFailCount: Int64 = 8

	convenience init(store: Store, dbPath: String? = nil) throws {

        Task {
            try await MainActor.run {
                if !UIApplication.shared.isProtectedDataAvailable {
                    throw NSError(domain: NSOSStatusErrorDomain, code: Int(errSecNotAvailable))
                }
            }
        }

		if try keychainItem(key: KeychainKey.seed) as Data? != nil { // upgrade from old keychain scheme
			let seedPhrase: String? = try keychainItem(key: KeychainKey.mnemonic)
			var seed = UInt512()
			debugPrint(":::upgrading to authenticated keychain scheme")
			BRBIP39DeriveKey(&seed, seedPhrase, nil)
			let mpk = BRBIP32MasterPubKey(&seed, MemoryLayout<UInt512>.size)
			seed = UInt512() // clear seed
			try setKeychainItem(key: KeychainKey.mnemonic, item: seedPhrase, authenticated: true)
			try setKeychainItem(key: KeychainKey.masterPubKey, item: Data(masterPubKey: mpk))
			try setKeychainItem(key: KeychainKey.seed, item: nil as Data?)
		}

		let mpkData: Data? = try keychainItem(key: KeychainKey.masterPubKey)
		guard let masterPubKey = mpkData?.masterPubKey
		else {
			try self.init(masterPubKey: BRMasterPubKey(),
			              earliestKeyTime: 0,
			              dbPath: dbPath,
			              store: store,
			              fpRate: FalsePositiveRates.semiPrivate.rawValue)
			return
		}

		var earliestKeyTime = BIP39CreationTime
		if let creationTime: Data = try keychainItem(key: KeychainKey.creationTime),
		   creationTime.count == MemoryLayout<TimeInterval>.stride {
			creationTime.withUnsafeBytes { (buffer: UnsafeRawBufferPointer) in
				earliestKeyTime = buffer.load(as: TimeInterval.self)
			}
		}

		try self.init(masterPubKey: masterPubKey,
		              earliestKeyTime: earliestKeyTime,
		              dbPath: dbPath,
		              store: store,
		              fpRate: FalsePositiveRates.semiPrivate.rawValue)
	}

	// true if keychain is available and we know that no wallet exists on it
	var noWallet: Bool {
		if didInitWallet { return false }
		return WalletManager.staticNoWallet
	}

	static var staticNoWallet: Bool {
		do {
			if try keychainItem(key: KeychainKey.masterPubKey) as Data? != nil { return false }
			if try keychainItem(key: KeychainKey.seed) as Data? != nil { return false } // check for old keychain scheme
			return true
		} catch { return false }
	}

	// Login with pin should be required if the pin hasn't been used within a week
	var pinLoginRequired: Bool {
		let pinUnlockTime = UserDefaults.standard.double(forKey: DefaultsKey.pinUnlockTime)
		let now = Date.timeIntervalSinceReferenceDate
		let secondsInWeek = 60.0 * 60.0 * 24.0 * 7.0
		return now - pinUnlockTime > secondsInWeek
	}

	// true if the given transaction can be signed with biometric authentication
	func canUseBiometrics(forTx: BRTxRef) -> Bool {
		guard LAContext.canUseBiometrics else { return false }

		do {
			let spendLimit: Int64 = try keychainItem(key: KeychainKey.spendLimit) ?? 0
			guard let wallet = wallet else { assertionFailure("No wallet!"); return false }
			return wallet.amountSentByTx(forTx) - wallet.amountReceivedFromTx(forTx) + wallet.totalSent <= UInt64(spendLimit)
		} catch { return false }
	}

	var spendingLimit: UInt64 {
		get {
			guard UserDefaults.standard.object(forKey: DefaultsKey.spendLimitAmount) != nil
			else {
				return 0
			}
			return UInt64(UserDefaults.standard.double(forKey: DefaultsKey.spendLimitAmount))
		}
		set {
			guard let wallet = wallet
			else {
				assertionFailure("No wallet!")
				return
			}
			do {
				try setKeychainItem(key: KeychainKey.spendLimit, item: Int64(wallet.totalSent + newValue))
				UserDefaults.standard.set(newValue, forKey: DefaultsKey.spendLimitAmount)
			} catch {
				debugPrint(":::Set spending limit error: \(error)")
			}
		}
	}

	// number of unique failed pin attempts remaining before the lockout reaches its maximum
	var pinAttemptsRemaining: Int {
		do {
			let failCount: Int64 = try keychainItem(key: KeychainKey.pinFailCount) ?? 0
			return Int(WalletManager.maxPinFailCount - failCount)
		} catch { return -1 }
	}

	// after 3 or more failed pin attempts, authentication is disabled until this time (interval since 1970)
	var walletDisabledUntil: TimeInterval {
		do {
			let failCount: Int64 = try keychainItem(key: KeychainKey.pinFailCount) ?? 0
			guard failCount >= 3 else { return 0 }
			let failTime: Int64 = try keychainItem(key: KeychainKey.pinFailTime) ?? 0
			return Double(failTime) + pow(6, Double(failCount - 3)) * 60
		} catch {
			assertionFailure("Error: \(error)")
			return 0
		}
	}

	// Can be expensive...result should be cached
	var pinLength: Int {
		do {
			if let pin: String = try keychainItem(key: KeychainKey.pin) {
				return pin.utf8.count
			} else {
				return kPinDigitConstant
			}
		} catch {
			debugPrint(":::Pin keychain error: \(error)")
			return kPinDigitConstant
		}
	}

	// true if pin is correct and the wallet isn't locked out by earlier failed attempts
	func authenticate(pin: String, now: TimeInterval = Date().timeIntervalSince1970) -> Bool {
		do {
			// An attempt of the wrong length can't be the pin, so it isn't counted as a guess
			guard let storedPin: String = try keychainItem(key: KeychainKey.pin),
			      pin.utf8.count == storedPin.utf8.count else { return false }
			guard now >= walletDisabledUntil else { return false }

			// Count the attempt before checking it, so quitting the app can't avoid the count.
			// Repeating a pin that already failed isn't a new guess
			if !WalletManager.failedPins.contains(pin) {
				let failCount: Int64 = try keychainItem(key: KeychainKey.pinFailCount) ?? 0
				try setKeychainItem(key: KeychainKey.pinFailTime, item: Int64(now))
				try setKeychainItem(key: KeychainKey.pinFailCount,
				                    item: min(failCount + 1, WalletManager.maxPinFailCount))
			}

			guard pin == storedPin else {
				if !WalletManager.failedPins.contains(pin) {
					WalletManager.failedPins.append(pin)
					// Once per lockout
					if walletDisabledUntil > now { Analytics.logEvent("lockout_alert", parameters: nil) }
				}
				return false
			}
			try authenticationSuccess()
			return true
		} catch {
			assertionFailure("Error: \(error)")
			return false
		}
	}

	// true if phrase is correct
	func authenticate(phrase: String) -> Bool {
		do {
			var seed = UInt512()
			guard let nfkdPhrase = CFStringCreateMutableCopy(secureAllocator, 0, phrase as CFString)
			else { return false }
			CFStringNormalize(nfkdPhrase, .KD)
			BRBIP39DeriveKey(&seed, nfkdPhrase as String, nil)
			let mpk = BRBIP32MasterPubKey(&seed, MemoryLayout<UInt512>.size)
			seed = UInt512() // clear seed
			let mpkData: Data? = try keychainItem(key: KeychainKey.masterPubKey)
			guard mpkData?.masterPubKey == mpk else { return false }
			return true
		} catch {
			return false
		}
	}

	private func authenticationSuccess() throws {
		let limit = Int64(UserDefaults.standard.double(forKey: DefaultsKey.spendLimitAmount))

		WalletManager.failedPins.removeAll()
		UserDefaults.standard.set(Date.timeIntervalSinceReferenceDate, forKey: DefaultsKey.pinUnlockTime)
		try setKeychainItem(key: KeychainKey.pinFailTime, item: Int64(0))
		try setKeychainItem(key: KeychainKey.pinFailCount, item: Int64(0))

		if let wallet = wallet, limit > 0 {
			try setKeychainItem(key: KeychainKey.spendLimit,
			                    item: Int64(wallet.totalSent) + limit)
		}
	}

	// show biometric dialog and call completion block with success or failure
	func authenticate(biometricsPrompt: String, completion: @escaping (BiometricsResult) -> Void) {
		let policy = LAPolicy.deviceOwnerAuthenticationWithBiometrics
		LAContext().evaluatePolicy(policy, localizedReason: biometricsPrompt,
		                           reply: { success, error in
		                           	DispatchQueue.main.async {
		                           		if success { return completion(.success) }
		                           		guard let error = error else { return completion(.failure) }
		                           		if error._code == Int(kLAErrorUserCancel) {
		                           			return completion(.cancel)
		                           		} else if error._code == Int(kLAErrorUserFallback) {
		                           			return completion(.fallback)
		                           		}
		                           		completion(.failure)
		                           	}
		                           })
	}

	// sign the given transaction using pin authentication
	func signTransaction(_ tx: BRTxRef, forkId: Int = 0, pin: String) -> Bool {
		guard authenticate(pin: pin) else { return false }
		return signTx(tx, forkId: forkId)
	}

	// sign the given transaction using biometric authentication
	func signTransaction(_ tx: BRTxRef, biometricsPrompt: String, completion: @escaping (BiometricsResult) -> Void) {
		do {
			let spendLimit: Int64 = try keychainItem(key: KeychainKey.spendLimit) ?? 0
			guard let wallet = wallet, wallet.amountSentByTx(tx) - wallet.amountReceivedFromTx(tx) + wallet.totalSent <= UInt64(spendLimit)
			else {
				return completion(.failure)
			}
		} catch { return completion(.failure) }
		store.perform(action: biometricsActions.setIsPrompting(true))
		authenticate(biometricsPrompt: biometricsPrompt) { result in
			self.store.perform(action: biometricsActions.setIsPrompting(false))
			guard result == .success else { return completion(result) }
			completion(self.signTx(tx) == true ? .success : .failure)
		}
	}

	// the 12 word wallet recovery phrase
	func seedPhrase(pin: String) -> String? {
        guard authenticate(pin: pin) else {
            return nil
        }

		do {
            let fetchedMnemonic: String? = try keychainItem(key: KeychainKey.mnemonic)
			return fetchedMnemonic
        } catch {
            return nil
        }
	}

    // returns the emoji string
    func emojiString(pin: String) -> String? {
        guard authenticate(pin: pin) else {
            return nil
        }

        do {
            let fetchedEmojiString: String? = try keychainItem(key: KeychainKey.emoji)
            return fetchedEmojiString
        } catch {
            return nil
        }
    }

    // returns the emoji array string
    func emojiStringResult() -> String? {
         var emojiStringResult = ""

        do {
            let fetchedEmojiString: String? = try keychainItem(key: KeychainKey.emoji)
            if let emojiString = fetchedEmojiString {
                emojiStringResult = emojiString
            }
        } catch {
            return ""
        }
        return emojiStringResult
    }

    // returns the emoji string
    func deleteEmojiString(pin: String) -> Bool {
        guard authenticate(pin: pin) else {
            return false
        }
        do {
            try setKeychainItem(key: KeychainKey.emoji, item: "", authenticated: true)
            // Scores were earned with the old emojis, so the game count starts over
            do {
                try UserDefaults.wipeGameScoresKeychain()
            } catch {
                debugPrint(":::Wipe game scores error: \(error)")
            }
            NotificationCenter.default.post(name: .emojiStringDidChangeNotification, object: nil)
            return true

        } catch {
            return false
        }
    }

    // returns the emoji count
    func emojiStringCount() -> Int {
        do {
            let fetchedEmojiString: String? = try keychainItem(key: KeychainKey.emoji)
            return fetchedEmojiString?.count ?? 0
        } catch {
            return -1
        }
    }

	// recover an existing wallet using 12 word wallet recovery phrase
	// will fail if a wallet already exists on the keychain
	func setSeedPhrase(_ phrase: String) -> Bool {
		guard noWallet else { return false }

		do {
			guard let nfkdPhrase = CFStringCreateMutableCopy(secureAllocator, 0, phrase as CFString)
			else { return false }
			CFStringNormalize(nfkdPhrase, .KD)
			var seed = UInt512()
			try setKeychainItem(key: KeychainKey.mnemonic, item: nfkdPhrase as String?, authenticated: true)
			BRBIP39DeriveKey(&seed, nfkdPhrase as String, nil)
			masterPubKey = BRBIP32MasterPubKey(&seed, MemoryLayout<UInt512>.size)
			seed = UInt512() // clear seed
			if earliestKeyTime < BIP39CreationTime { earliestKeyTime = BIP39CreationTime }
			try setKeychainItem(key: KeychainKey.masterPubKey, item: Data(masterPubKey: masterPubKey))
			return true
		} catch { return false }
	}

    // Add emojis to the phrase. Up to 12
    func updateEmojiString(_ emoji: String) -> Bool {
        guard emoji.count != 1 else {
            debugPrint("Error: emoji string must be 1 character long")
            return false
        }
        var fetchedEmojiString: String

        do {
            let emojiString: String? = try keychainItem(key: KeychainKey.emoji)
            fetchedEmojiString = emojiString ?? ""
        } catch {
            return false
        }

        fetchedEmojiString += emoji

        if fetchedEmojiString.count <= 12 {

            do {
                try setKeychainItem(key: KeychainKey.emoji, item: fetchedEmojiString, authenticated: true)
                NotificationCenter.default.post(name: .emojiStringDidChangeNotification, object: nil)
                return true

            } catch {
                return false
            }
        }
        return false
    }

    // Wipes all emojis
    func clearEmojiString() {
        do {
            try setKeychainItem(key: KeychainKey.emoji, item: nil as String?, authenticated: true)
            NotificationCenter.default.post(name: .emojiStringDidChangeNotification, object: nil)
        } catch {
            debugPrint(":::Clear emoji string error: \(error)")
        }
    }

	// create a new wallet and return the 12 word wallet recovery phrase
	// will fail if a wallet already exists on the keychain
	func setRandomSeedPhrase() -> String? {
		guard noWallet else { return nil }
		guard var words = rawWordList else { return nil }
		let time = Date.timeIntervalSinceReferenceDate

		// we store the wallet creation time on the keychain because keychain data persists even when app is deleted
		do {
			try setKeychainItem(key: KeychainKey.creationTime,
			                    item: [time].withUnsafeBufferPointer { Data(buffer: $0) })
			earliestKeyTime = time
		} catch { return nil }

		// wrapping in an autorelease pool ensures sensitive memory is wiped and released immediately
		return autoreleasepool {
			var entropy = UInt128()
			var phraseData = Data()

			// entropyRef is only valid for the lifetime of this closure -- every use of it
			// (SecRandomCopyBytes and both BRBIP39Encode calls) has to happen inside here.
			let encodeSucceeded: Bool = withUnsafeMutableBytes(of: &entropy) { entropyBuffer in
				let entropyRef = entropyBuffer.baseAddress!.assumingMemoryBound(to: UInt8.self)
				guard SecRandomCopyBytes(kSecRandomDefault, MemoryLayout<UInt128>.size, entropyRef) == 0
				else { return false }

				let phraseLen = BRBIP39Encode(nil, 0, &words, entropyRef, MemoryLayout<UInt128>.size)
				var data = CFDataCreateMutable(secureAllocator, phraseLen) as Data
				data.count = phraseLen
				guard data.withUnsafeMutableBytes({ (buffer: UnsafeMutableRawBufferPointer) in
					BRBIP39Encode(buffer.baseAddress?.assumingMemoryBound(to: CChar.self), phraseLen, &words, entropyRef, MemoryLayout<UInt128>.size)
				}) == data.count else { return false }

				phraseData = data
				return true
			}
			guard encodeSucceeded else { return nil }

			entropy = UInt128()
			let phrase = CFStringCreateFromExternalRepresentation(secureAllocator, phraseData as CFData,
			                                                      CFStringBuiltInEncodings.UTF8.rawValue) as String
			guard setSeedPhrase(phrase) else { return nil }
			return phrase
		}
	}

	// change wallet authentication pin
	func changePin(newPin: String, pin: String) -> Bool {
		guard authenticate(pin: pin) else { return false }
		do {
			store.perform(action: PinLength.set(newPin.utf8.count))
			try setKeychainItem(key: KeychainKey.pin, item: newPin)
			return true
		} catch { return false }
	}

	// change wallet authentication pin using the wallet recovery phrase
	// recovery phrase is optional if no pin is currently set
	func forceSetPin(newPin: String, seedPhrase: String? = nil) -> Bool {
		do {
			if let phrase = seedPhrase {
				var seed = UInt512()
				guard let nfkdPhrase = CFStringCreateMutableCopy(secureAllocator, 0, phrase as CFString)
				else { return false }
				CFStringNormalize(nfkdPhrase, .KD)
				BRBIP39DeriveKey(&seed, nfkdPhrase as String, nil)
				let mpk = BRBIP32MasterPubKey(&seed, MemoryLayout<UInt512>.size)
				seed = UInt512() // clear seed
				let mpkData: Data? = try keychainItem(key: KeychainKey.masterPubKey)
				guard mpkData?.masterPubKey == mpk else { return false }
			} else if try keychainItem(key: KeychainKey.pin) as String? != nil {
				return authenticate(pin: newPin)
			}
			store.perform(action: PinLength.set(newPin.utf8.count))
			try setKeychainItem(key: KeychainKey.pin, item: newPin)
			try authenticationSuccess()
			return true
		} catch { return false }
	}

	/// Detaches the peer manager and wallet but keeps them alive briefly. BRPeerManagerDisconnect
	/// can return while a still-connecting peer thread is winding down, and freeing the manager
	/// (BRPeerFree) at that moment is a use-after-free in `_peerThreadRoutine`. Wallet is retired
	/// with it because the peer manager's C callbacks reference the wallet.
	private func retirePeerManagerAndWallet() {
		let retiredPeerManager = lazyPeerManager
		let retiredWallet = lazyWallet
		lazyPeerManager = nil
		lazyWallet = nil
		DispatchQueue.global(qos: .utility).asyncAfter(deadline: .now() + 5.0) {
			withExtendedLifetime((retiredPeerManager, retiredWallet)) {}
		}
	}

	// wipe the existing wallet from the keychain
	func wipeWallet(pin: String = "forceWipe") -> Bool {
		guard pin == "forceWipe" || authenticate(pin: pin) else { return false }

        // Disconnect PeerManager to keep from thread
        peerManager?.disconnect()
        retirePeerManagerAndWallet()

        // Clear the DB
        if db != nil { sqlite3_close(db) }
        db = nil

        // Clear the MasterPK
        masterPubKey = BRMasterPubKey()
        didInitWallet = false
        earliestKeyTime = 0

        // Clear the device bundle
        if let bundleId = Bundle.main.bundleIdentifier {
            UserDefaults.standard.removePersistentDomain(forName: bundleId)
        }

        // Game scores — a failure here shouldn't block the wallet wipe.
        // Runs before the KV store step, whose early return would skip it
        do {
            try UserDefaults.wipeGameScoresKeychain()
        } catch {
            debugPrint(":::Wipe game scores error: \(error)")
        }

        // Emojis belong to the old seed phrase
        clearEmojiString()

        // KV store — guard against nil authKey (the crash site)
        do {
            if let kv = BWAPIClient(authenticator: self).kv {
                try kv.rmdb()
            }
        } catch let error {
            debugPrint(":::Wipe wallet KV Store error: \(error)")
            return false
        }

        // File manager clear
        try? FileManager.default.removeItem(atPath: dbPath)
        try? FileManager.default.removeItem(at: BRReplicatedKVStore.dbPath)

        do {
            try setKeychainItem(key: KeychainKey.apiAuthKey, item: nil as Data?)
            try setKeychainItem(key: KeychainKey.spendLimit, item: nil as Int64?)
            try setKeychainItem(key: KeychainKey.creationTime, item: nil as Data?)
            try setKeychainItem(key: KeychainKey.pinFailTime, item: nil as Int64?)
            try setKeychainItem(key: KeychainKey.pinFailCount, item: nil as Int64?)
            try setKeychainItem(key: KeychainKey.pin, item: nil as String?)
            try setKeychainItem(key: KeychainKey.masterPubKey, item: nil as Data?)
            try setKeychainItem(key: KeychainKey.seed, item: nil as Data?)
            try setKeychainItem(key: KeychainKey.mnemonic, item: nil as String?, authenticated: true)
            return true
        } catch {
            debugPrint(":::Wipe wallet error: \(error)")
            return false
        }
	}

	func deleteWalletDatabase(pin: String = "forceWipe") -> Bool {
		guard pin == "forceWipe" || authenticate(pin: pin) else { return false }

		do {
			retirePeerManagerAndWallet()
			if db != nil { sqlite3_close(db) }
			db = nil
			didInitWallet = false
			earliestKeyTime = 0
			try BWAPIClient(authenticator: self).kv?.rmdb()
			try? FileManager.default.removeItem(atPath: dbPath)
			try? FileManager.default.removeItem(at: BRReplicatedKVStore.dbPath)
			NotificationCenter.default.post(name: .didDeleteWalletDBNotification, object: nil)
			return true
		} catch {
			debugPrint(":::Wipe wallet error: \(error)")
			return false
		}
	}

	// key used for authenticated API calls
	var apiAuthKey: String? {
		return autoreleasepool {
			do {
				if let apiKey: String? = try? keychainItem(key: KeychainKey.apiAuthKey) {
					if apiKey != nil {
						return apiKey
					}
				}
				var key = BRKey()
				var seed = UInt512()
				guard let phrase: String = try keychainItem(key: KeychainKey.mnemonic) else { return nil }
				BRBIP39DeriveKey(&seed, phrase, nil)
				BRBIP32APIAuthKey(&key, &seed, MemoryLayout<UInt512>.size)
				seed = UInt512() // clear seed
				let pkLen = BRKeyPrivKey(&key, nil, 0)
				var pkData = CFDataCreateMutable(secureAllocator, pkLen) as Data
				pkData.count = pkLen
				guard pkData.withUnsafeMutableBytes({ (buffer: UnsafeMutableRawBufferPointer) in
					BRKeyPrivKey(&key, buffer.baseAddress?.assumingMemoryBound(to: CChar.self), pkLen)
				}) == pkLen else { return nil }
				let privKey = CFStringCreateFromExternalRepresentation(secureAllocator, pkData as CFData,
				                                                       CFStringBuiltInEncodings.UTF8.rawValue) as String
				try setKeychainItem(key: KeychainKey.apiAuthKey, item: privKey)
				return privKey
			} catch {
				debugPrint(":::apiAuthKey error: \(error)")
				return nil
			}
		}
	}

	// sensitive user information stored on the keychain
	var userAccount: [AnyHashable: Any]? {
		get {
			do {
				return try keychainItem(key: KeychainKey.userAccount)
			} catch { return nil }
		}

		set(value) {
			do {
				try setKeychainItem(key: KeychainKey.userAccount, item: value)
			} catch {}
		}
	}

	private struct KeychainKey {
		public static let mnemonic = "mnemonic"
		public static let creationTime = "creationtime"
		public static let masterPubKey = "masterpubkey"
		public static let spendLimit = "spendlimit"
		public static let pin = "pin"
		public static let pinFailCount = "pinfailcount"
		public static let pinFailTime = "pinfailheight"
		public static let apiAuthKey = "authprivkey"
		public static let userAccount = "https://api.grunt.ltd"
		public static let seed = "seed" // deprecated
        public static let emoji = "emoji"
	}

	private struct DefaultsKey {
		public static let spendLimitAmount = "SPEND_LIMIT_AMOUNT"
		public static let pinUnlockTime = "PIN_UNLOCK_TIME"
	}

	private func signTx(_ tx: BRTxRef, forkId: Int = 0) -> Bool {
		return autoreleasepool {
			do {
				var seed = UInt512()
				defer { seed = UInt512() }
				guard let wallet = wallet
				else {
					return false
				}
				guard let phrase: String = try keychainItem(key: KeychainKey.mnemonic)
				else {
					return false
				}

				BRBIP39DeriveKey(&seed, phrase, nil)
				return wallet.signTransaction(tx, forkId: forkId, seed: &seed)
			} catch {
				return false
			}
		}
	}
}

private func keychainItem<T>(key: String) throws -> T? {
	let query = [kSecClass as String: kSecClassGenericPassword as String,
	             kSecAttrService as String: WalletSecAttrService,
	             kSecAttrAccount as String: key,
	             kSecReturnData as String: true as Any]
	var result: CFTypeRef?
	let status = SecItemCopyMatching(query as CFDictionary, &result)
	guard status == noErr || status == errSecItemNotFound
	else {
		throw NSError(domain: NSOSStatusErrorDomain, code: Int(status))
	}
	guard let data = result as? Data else { return nil }

	switch T.self {
	case is Data.Type:
		return data as? T
	case is String.Type:
		return CFStringCreateFromExternalRepresentation(secureAllocator, data as CFData,
		                                                CFStringBuiltInEncodings.UTF8.rawValue) as? T
	case is Int64.Type:
		guard data.count == MemoryLayout<T>.stride else { return nil }
		return data.withUnsafeBytes { (buffer: UnsafeRawBufferPointer) -> T in
			buffer.load(as: T.self)
		}
	case is [AnyHashable: Any].Type:
		// Allowlist of plist-compatible classes userAccount's dictionary can actually
		// contain -- unarchivedObject(ofClasses:from:) refuses to instantiate anything
		// outside this set, unlike the deprecated unarchiveObject(with:) it replaces.
		let allowedClasses: [AnyClass] = [NSDictionary.self, NSArray.self, NSString.self,
		                                   NSNumber.self, NSDate.self, NSData.self, NSNull.self]
		return try NSKeyedUnarchiver.unarchivedObject(ofClasses: allowedClasses, from: data) as? T
	default:
		throw NSError(domain: NSOSStatusErrorDomain, code: Int(errSecParam))
	}
}

private func setKeychainItem<T>(key: String, item: T?, authenticated: Bool = false) throws {
	let accessible = authenticated ? kSecAttrAccessibleWhenUnlockedThisDeviceOnly as String
		: kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly as String
	let query = [kSecClass as String: kSecClassGenericPassword as String,
	             kSecAttrService as String: WalletSecAttrService,
	             kSecAttrAccount as String: key]
	var status = noErr
	var data: Data?
	if let item = item {
		switch T.self {
		case is Data.Type:
			data = item as? Data
		case is String.Type:
                data = CFStringCreateExternalRepresentation(secureAllocator, (item as! CFString),
			                                            CFStringBuiltInEncodings.UTF8.rawValue, 0) as Data
		case is Int64.Type:
			data = CFDataCreateMutable(secureAllocator, MemoryLayout<T>.stride) as Data
			[item].withUnsafeBufferPointer { data?.append($0) }
		case is [AnyHashable: Any].Type:
			data = try NSKeyedArchiver.archivedData(withRootObject: item, requiringSecureCoding: true)
		default:
			throw NSError(domain: NSOSStatusErrorDomain, code: Int(errSecParam))
		}
	}

	if data == nil { // delete item
		if SecItemCopyMatching(query as CFDictionary, nil) != errSecItemNotFound {
			status = SecItemDelete(query as CFDictionary)
		}
	} else if SecItemCopyMatching(query as CFDictionary, nil) != errSecItemNotFound { // update existing item
		let update = [kSecAttrAccessible as String: accessible,
		              kSecValueData as String: data as Any]
		status = SecItemUpdate(query as CFDictionary, update as CFDictionary)
	} else { // add new item
		let item = [kSecClass as String: kSecClassGenericPassword as String,
		            kSecAttrService as String: WalletSecAttrService,
		            kSecAttrAccount as String: key,
		            kSecAttrAccessible as String: accessible,
		            kSecValueData as String: data as Any]
		status = SecItemAdd(item as CFDictionary, nil)
	}

	guard status == noErr
	else {
		throw NSError(domain: NSOSStatusErrorDomain, code: Int(status))
	}
}
