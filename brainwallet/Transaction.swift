import BRCore
import UIKit
import SwiftUI

/// Transaction
/// A snapshot of a wallet transaction.
struct Transaction : Hashable, Identifiable {
	// MARK: - Public

	init?(_ tx: BRTxRef, walletManager: WalletManager, kvStore: BRReplicatedKVStore?, rate: Rate?) {

		guard let wallet = walletManager.wallet,
              let peerManager = walletManager.peerManager else { return nil }

		let opsAddressSet: Set<String> = Partner.walletOpsSet()
		self.hasKvStore = kvStore != nil
		let fee = wallet.feeForTx(tx) ?? UInt64(0)

		var outputAddresses = Set<String>()
		var opsAmount = UInt64(0)

		for (_, output) in tx.outputs.enumerated() {
			outputAddresses.insert(output.updatedSwiftAddress)
		}

		let outputAddress = opsAddressSet.intersection(outputAddresses).first
		if let targetAddress = outputAddress,
		   let opsOutput = tx.outputs.filter({ $0.updatedSwiftAddress == targetAddress }).first {
			opsAmount = opsOutput.amount
		}

		self.fee = fee + opsAmount

		let amountReceived = wallet.amountReceivedFromTx(tx)

        var amountSent =  UInt64(0)
        if opsAmount > wallet.amountSentByTx(tx) {
          amountSent = wallet.amountSentByTx(tx)
        } else {
            amountSent = wallet.amountSentByTx(tx) - opsAmount
        }

		if amountSent > 0, (amountReceived + fee) == amountSent {
			direction = .moved
			satoshis = amountSent
		} else if amountSent > 0 {
			direction = .sent
			satoshis = amountSent - amountReceived - fee
		} else {
			direction = .received
			satoshis = amountReceived
		}
		timestamp = Int(tx.pointee.timestamp)

		isValid = wallet.transactionIsValid(tx)
		let transactionBlockHeight = tx.pointee.blockHeight
		self.blockHeight = tx.pointee.blockHeight == UInt32(INT32_MAX) ? "Not confirmed"  : "\(tx.pointee.blockHeight)"

		let blockHeight = peerManager.lastBlockHeight
		confirms = transactionBlockHeight > blockHeight ? 0 : Int(blockHeight - transactionBlockHeight) + 1
		status = makeStatus(tx, wallet: wallet, peerManager: peerManager, confirms: confirms, direction: direction)

		hash = tx.pointee.txHash.description

		toAddress = Transaction.makeToAddress(tx, wallet: wallet, opsAddressSet: opsAddressSet, direction: direction)
		balanceAfter = wallet.balanceAfterTx(tx)

		var metaData = kvStore.flatMap { TxMetaData(txKey: tx.pointee.txHash.txKey, store: $0) }
		if metaData == nil, let kvStore = kvStore, let rate = rate, confirms < 6, direction == .received {
			metaData = Transaction.createMetaData(tx: tx, rate: rate, kvStore: kvStore)
		}
		self.metaData = metaData
	}

	func amountDescription(isLTCValueShown: Bool, rate: Rate, maxDigits: Int) -> String {
		let amount = Amount(amount: satoshis, rate: rate, maxDigits: maxDigits)
		return isLTCValueShown ? amount.localCurrency : amount.bits
	}

	func descriptionString(isLTCValueShown: Bool, rate: Rate, maxDigits: Int) -> NSAttributedString {
		let amount = Amount(amount: satoshis, rate: rate, maxDigits: maxDigits).string(isLTCValueShown: isLTCValueShown)
		let format = direction.amountDescriptionFormat
		let string = String(format: format, amount)
		return string.attributedStringForTags
	}

	var detailsAddressText: String {
		let address = toAddress?.largeCondensed
		return String(format: direction.addressTextFormat, address ?? "account" )
	}

	func amountDetails(isLTCValueShown: Bool, rate: Rate, rates: [Rate], maxDigits: Int) -> String {
		let feeAmount = Amount(amount: fee, rate: rate, maxDigits: maxDigits)
		let feeString = direction == .sent ? String(format: "Fee" , "\(feeAmount.string(isLTCValueShown: isLTCValueShown))") : ""
		let amountString = "\(direction.sign)\(Amount(amount: satoshis, rate: rate, maxDigits: maxDigits).string(isLTCValueShown: isLTCValueShown)) \(feeString)"
		var startingString = String(format:"Starting balance: %1$@", "\(Amount(amount: startingBalance, rate: rate, maxDigits: maxDigits).string(isLTCValueShown: isLTCValueShown))")
		var endingString = String(format: String(format: "Ending balance: %1$@", "\(Amount(amount: balanceAfter, rate: rate, maxDigits: maxDigits).string(isLTCValueShown: isLTCValueShown))"))

		if startingBalance > C.maxMoney {
			startingString = ""
			endingString = ""
		}

		var exchangeRateInfo = ""
		if let metaData = metaData, let currentRate = rates.filter({ $0.code.lowercased() == metaData.exchangeRateCurrency.lowercased() }).first {
			let difference = (currentRate.rate - metaData.exchangeRate) / metaData.exchangeRate * 100.0
			let prefix = difference > 0.0 ? "+" : "-"
			let firstLine = direction == .sent ? "Exchange rate when sent:" : "Exchange rate when received:"
			let nf = FormatterCache.number("rate|\(currentRate.currencySymbol)") {
				let nf = NumberFormatter()
				nf.currencySymbol = currentRate.currencySymbol
				nf.numberStyle = .currency
				return nf
			}
			if let rateString = nf.string(from: metaData.exchangeRate as NSNumber) {
				let secondLine = "\(rateString)/LTC \(prefix)\(String(format: "%.2f", difference))%"
				exchangeRateInfo = "\(firstLine)\n\(secondLine)"
			}
		}

		return "\(amountString)\n\(startingString)\n\(endingString)\n\(exchangeRateInfo)"
	}

	func amountDetailsAmountString(isLTCValueShown: Bool, rate: Rate, rates _: [Rate], maxDigits: Int) -> String {
		let feeAmount = Amount(amount: fee, rate: rate, maxDigits: maxDigits)
		let feeString = direction == .sent ? String(format: "fee" , "\(feeAmount.string(isLTCValueShown: isLTCValueShown))") : ""
		return "\(direction.sign)\(Amount(amount: satoshis, rate: rate, maxDigits: maxDigits).string(isLTCValueShown: isLTCValueShown)) \(feeString)"
	}

	func amountDetailsStartingBalanceString(isLTCValueShown: Bool, rate: Rate, rates _: [Rate], maxDigits: Int) -> String {
		return String(format: "Starting balance: %1$@" , "\(Amount(amount: startingBalance, rate: rate, maxDigits: maxDigits).string(isLTCValueShown: isLTCValueShown))")
	}

	func amountDetailsEndingBalanceString(isLTCValueShown: Bool, rate: Rate, rates _: [Rate], maxDigits: Int) -> String {
		return String(format: String(format: "Ending balance: %1$@" , "\(Amount(amount: balanceAfter, rate: rate, maxDigits: maxDigits).string(isLTCValueShown: isLTCValueShown))"))
	}

	func amountExchangeString(isLTCValueShown _: Bool, rate _: Rate, rates: [Rate], maxDigits _: Int) -> String {
		var exchangeRateInfo = ""
		if let metaData = metaData, let currentRate = rates.filter({ $0.code.lowercased() == metaData.exchangeRateCurrency.lowercased() }).first {
			let difference = (currentRate.rate - metaData.exchangeRate) / metaData.exchangeRate * 100.0
			let prefix = difference > 0.0 ? "+" : "-"
			let nf = FormatterCache.number("rate|\(currentRate.currencySymbol)") {
				let nf = NumberFormatter()
				nf.currencySymbol = currentRate.currencySymbol
				nf.numberStyle = .currency
				return nf
			}
			if let rateString = nf.string(from: metaData.exchangeRate as NSNumber) {
				// TODO: Decide the usefulness of the rate percentage or a better way to describe it
				let secondLine = "\(rateString)/LTC \(prefix)\(String(format: "%.2f", difference))%"
				exchangeRateInfo = "\(secondLine)"
			}
		}
		return exchangeRateInfo
	}

	let direction: TransactionDirection
	let status: String
	let timestamp: Int
	let fee: UInt64
	let hash: String
	let isValid: Bool
	let blockHeight: String
    let id = UUID()
	let toAddress: String?
	let hasKvStore: Bool
	let metaData: TxMetaData?
	private let confirms: Int

	// MARK: - Private

	private let satoshis: UInt64
	private let balanceAfter: UInt64

	private static func makeToAddress(_ tx: BRTxRef, wallet: BRWallet, opsAddressSet: Set<String>, direction: TransactionDirection) -> String {
		var outputAddresses = Set<String>()
		for (_, output) in tx.outputs.enumerated() {
			outputAddresses.insert(output.updatedSwiftAddress)
		}
		let usedOpsAddress = outputAddresses.intersection(opsAddressSet).first
		let nonOpsAddressesSet = tx.outputs.filter { $0.updatedSwiftAddress != usedOpsAddress }

		switch direction {
		case .sent:

			let toAddressOutput = nonOpsAddressesSet.filter { output in
				!wallet.containsAddress(output.updatedSwiftAddress)
			}.first

			guard let toAddress = toAddressOutput?.updatedSwiftAddress else {
				return "---ERROR---"
			}
			return toAddress

		case .received:

			let toAddressOutput = nonOpsAddressesSet.filter { output in
				wallet.containsAddress(output.updatedSwiftAddress)
			}.first

			guard let fromAddress = toAddressOutput?.updatedSwiftAddress else {
				return "---ERROR---"
			}
			return fromAddress

		case .moved:
			guard let output = tx.outputs.filter({ output in
				wallet.containsAddress(output.updatedSwiftAddress)
			}).first else {
				return "---ERROR---"
			}
			return output.updatedSwiftAddress
		}
	}

	var exchangeRate: Double? {
		return metaData?.exchangeRate
	}

	var memoString: String? {
		if metaData?.memoString != nil {
			// debugPrint(":::=== memo comments \(metaData?.comment ?? "NO MEMO")")
		}
		return metaData?.memoString
	}

    var litoshis: Int {
        return Int(satoshis)
    }

	private var startingBalance: UInt64 {
		switch direction {
		case .received:
			return
				balanceAfter.subtractingReportingOverflow(satoshis).0.subtractingReportingOverflow(fee).0
		case .sent:
			return balanceAfter.addingReportingOverflow(satoshis).0.addingReportingOverflow(fee).0
		case .moved:
			return balanceAfter.addingReportingOverflow(fee).0
		}
	}

	var timeSince: (String, Bool) {
		guard timestamp > 0
		else {
			return ("just now" , false)
		}
		let then = Date(timeIntervalSince1970: TimeInterval(timestamp))
		let now = Date()

		if !now.hasEqualYear(then) {
			let df = FormatterCache.date(template: "dd/MM/yy")
			return (df.string(from: then), false)
		}

		if !now.hasEqualMonth(then) {
			let df = FormatterCache.date(template: "MMM dd")
			return (df.string(from: then), false)
		}

		let result: (String, Bool)

		let difference = Int(Date().timeIntervalSince1970) - timestamp
		let secondsInMinute = 60
		let secondsInHour = 3600
		let secondsInDay = 86400
		let secondsInWeek = secondsInDay * 7
		if difference < secondsInMinute {
			result = (String(format: "%1$@ s" , "\(difference)"), true)
		} else if difference < secondsInHour {
			result = (String(format: "%1$@ m" , "\(difference / secondsInMinute)"), true)
		} else if difference < secondsInDay {
			result = (String(format: "%1$@ h" , "\(difference / secondsInHour)"), false)
		} else if difference < secondsInWeek {
			result = (String(format: "%1$@ d" , "\(difference / secondsInDay)"), false)
		} else {
			let df = FormatterCache.date(template: "MMM dd")
			result = (df.string(from: then), false)
		}
		return result
	}

	var longTimestamp: String {
		guard timestamp > 0 else { return isValid ? "just now"  : "" }
		let date = Date(timeIntervalSince1970: Double(timestamp))
		return Transaction.longDateFormatter.string(from: date)
	}

	var shortTimestamp: String {
		guard timestamp > 0 else { return isValid ? "just now"  : "" }
		let date = Date(timeIntervalSince1970: Double(timestamp))
		return Transaction.shortDateFormatter.string(from: date)
	}

	var isPending: Bool {
		return confirms < 6
	}

	static let longDateFormatter: DateFormatter = {
		let df = DateFormatter()
		df.setLocalizedDateFormatFromTemplate("MMMM d, yyy h:mm a")
		return df
	}()

	static let shortDateFormatter: DateFormatter = {
		let df = DateFormatter()
		df.setLocalizedDateFormatFromTemplate("MMM d, h:mm a")
		return df
	}()

	private static func createMetaData(tx: BRTxRef, rate: Rate, kvStore: BRReplicatedKVStore) -> TxMetaData? {
		let newData = TxMetaData(transaction: tx.pointee,
		                         exchangeRate: rate.rate,
		                         exchangeRateCurrency: rate.code,
		                         feeRate: 0.0,
		                         deviceId: UserDefaults.standard.deviceID)
		do {
			_ = try kvStore.set(newData)
			return newData
		} catch {
			debugPrint("::: ERROR could not update metadata: \(error)")
			return nil
		}
	}

	var shouldDisplayAvailableToSpend: Bool {
		return confirms > 1 && confirms < 6 && direction == .received
	}

    static func == (lhside: brainwallet.Transaction, rhside: brainwallet.Transaction) -> Bool {
        return lhside.hash == rhside.hash && lhside.status == rhside.status && lhside.memoString == rhside.memoString && lhside.hasKvStore == rhside.hasKvStore
    }

    func hash(into hasher: inout Hasher) {
            hasher.combine(hash)
    }
}

private extension String {
	var smallCondensed: String {
		let start = String(self[..<index(startIndex, offsetBy: 5)])
		let end = String(self[index(endIndex, offsetBy: -5)...])
		return start + "..." + end
	}

	var largeCondensed: String {
		let start = String(self[..<index(startIndex, offsetBy: 10)])
		let end = String(self[index(endIndex, offsetBy: -10)...])
		return start + "..." + end
	}
}

private func makeStatus(_ txRef: BRTxRef, wallet: BRWallet, peerManager: BRPeerManager, confirms: Int, direction: TransactionDirection) -> String {
	let tx = txRef.pointee
	guard wallet.transactionIsValid(txRef)
	else {
		return "Invalid"
	}

	if confirms < 6 {
		var percentageString = ""
		if confirms == 0 {
			let relayCount = peerManager.relayCount(tx.txHash)
			if relayCount == 0 {
				percentageString = "0%"
			} else if relayCount == 1 {
				percentageString = "20%"
			} else if relayCount > 1 {
				percentageString = "40%"
			}
		} else if confirms == 1 {
			percentageString = "60%"
		} else if confirms == 2 {
			percentageString = "80%"
		} else if confirms > 2 {
			percentageString = "100%"
		}
		let format = direction == .sent ? String(localized: "In progress: %1$@")  : String(localized: "In progress: %1$@")
		return String(format: format, percentageString)
	} else {
		return String(localized: "Complete", bundle: .main)
	}
}
