import Foundation

struct Amount: Equatable {
	// MARK: - Public

	let amount: UInt64 // amount in satoshis
	let rate: Rate
	let maxDigits: Int

	var amountForLtcFormat: Double {
		var decimal = Decimal(self.amount)
		var amount: Decimal = 0.0
		NSDecimalMultiplyByPowerOf10(&amount, &decimal, Int16(-maxDigits), .up)
		return NSDecimalNumber(decimal: amount).doubleValue
	}

	var localAmount: Double {
		return Double(amount) / 100_000_000.0 * rate.rate
	}

	var bits: String {
		var decimal = Decimal(self.amount)
		var amount: Decimal = 0.0
		NSDecimalMultiplyByPowerOf10(&amount, &decimal, Int16(-maxDigits), .up)
		let number = NSDecimalNumber(decimal: amount)
		guard let string = ltcFormat.string(from: number) else { return "" }
		return string
	}

	var localCurrency: String {
		guard let string = localFormat.string(from: Double(amount) / 100_000_000.0 * rate.rate as NSNumber) else { return "" }
		return string
	}

	func string(forLocal local: Locale) -> String {
		let format = FormatterCache.number("forLocal|\(local.identifier)") {
			let format = NumberFormatter()
			format.locale = local
			format.isLenient = true
			format.numberStyle = .currency
			format.generatesDecimalNumbers = true
			format.negativePrefix = "-"
			return format
		}
		guard let string = format.string(from: Double(amount) / 100_000_000.0 * rate.rate as NSNumber) else { return "" }
		return string
	}

	func string(isLTCValueShown: Bool) -> String {
		return isLTCValueShown ? localCurrency : bits
	}

	var ltcFormat: NumberFormatter {
		return FormatterCache.litecoin(maxDigits: maxDigits, minimumFractionDigits: 0)
	}

	var localFormat: NumberFormatter {
		return FormatterCache.localCurrency(symbol: rate.currencySymbol, minimumFractionDigits: nil)
	}
}

struct DisplayAmount {
	let amount: Satoshis
	let state: ReduxState
	let selectedRate: Rate?
	let minimumFractionDigits: Int?

	var description: String {
		return selectedRate != nil ? fiatDescription : litecoinDescription
	}

	var combinedDescription: String {
		return state.isLTCValueShown ? "\(fiatDescription) (\(litecoinDescription))" : "\(litecoinDescription) (\(fiatDescription))"
	}

	private var fiatDescription: String {
		guard let rate = selectedRate ?? state.currentRate else { return "" }
		guard let string = localFormat.string(from: Double(amount.rawValue) / 100_000_000.0 * rate.rate as NSNumber) else { return "" }
		return string
	}

	private var litecoinDescription: String {
		var decimal = Decimal(self.amount.rawValue)
		var amount: Decimal = 0.0
		NSDecimalMultiplyByPowerOf10(&amount, &decimal, Int16(-state.maxDigits), .up)
		let number = NSDecimalNumber(decimal: amount)
		guard let string = ltcFormat.string(from: number) else { return "" }
		return string
	}

	var localFormat: NumberFormatter {
		let symbol = (selectedRate ?? state.currentRate)?.currencySymbol
		return FormatterCache.localCurrency(symbol: symbol, minimumFractionDigits: minimumFractionDigits)
	}

	var ltcFormat: NumberFormatter {
		return FormatterCache.litecoin(maxDigits: state.maxDigits, minimumFractionDigits: minimumFractionDigits)
	}
}
