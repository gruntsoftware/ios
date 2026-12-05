import Foundation

/// Shares formatters instead of creating one on every call.
///
/// `NumberFormatter` and `DateFormatter` are expensive to create: each one loads ICU
/// locale data, and the transaction list and balances ask for them many times per update.
/// Formatting with a shared instance is thread-safe on iOS 7 and later. Callers must not
/// change a formatter they get from here: ask for one with the configuration you need.
enum FormatterCache {
	private static let lock = NSLock()
	private static var numberFormatters: [String: NumberFormatter] = [:]
	private static var dateFormatters: [String: DateFormatter] = [:]

	/// Formatters capture the locale when they are made, so drop them when it changes.
	private static let localeObserver: NSObjectProtocol = NotificationCenter.default.addObserver(
		forName: NSLocale.currentLocaleDidChangeNotification,
		object: nil,
		queue: nil
	) { _ in
		lock.lock()
		numberFormatters.removeAll()
		dateFormatters.removeAll()
		lock.unlock()
	}

	static func number(_ key: String, make: () -> NumberFormatter) -> NumberFormatter {
		_ = localeObserver
		lock.lock()
		defer { lock.unlock() }
		if let formatter = numberFormatters[key] { return formatter }
		let formatter = make()
		numberFormatters[key] = formatter
		return formatter
	}

	static func date(template: String) -> DateFormatter {
		_ = localeObserver
		lock.lock()
		defer { lock.unlock() }
		if let formatter = dateFormatters[template] { return formatter }
		let formatter = DateFormatter()
		formatter.setLocalizedDateFormatFromTemplate(template)
		dateFormatters[template] = formatter
		return formatter
	}

	/// Litecoin amounts. `minimumFractionDigits` nil keeps the formatter's default.
	static func litecoin(maxDigits: Int, minimumFractionDigits: Int?) -> NumberFormatter {
		let key = "ltc|\(maxDigits)|\(minimumFractionDigits.map(String.init) ?? "default")"
		return number(key) {
			let format = NumberFormatter()
			format.isLenient = true
			format.numberStyle = .currency
			format.generatesDecimalNumbers = true
			format.negativePrefix = "-"
			format.currencyCode = "LTC"

			switch maxDigits {
			case 2: // photons
				format.currencySymbol = "mł  "
				format.maximum = (C.maxMoney / C.satoshis) * 100_000 as NSNumber
			case 5: // lites
				format.currencySymbol = "ł  "
				format.maximum = (C.maxMoney / C.satoshis) * 1000 as NSNumber
			case 8: // litecoin
				format.currencySymbol = "Ł "
				format.maximum = C.maxMoney / C.satoshis as NSNumber
			default:
				format.currencySymbol = "ł  "
			}

			format.maximumFractionDigits = maxDigits
			if let minimumFractionDigits = minimumFractionDigits {
				format.minimumFractionDigits = minimumFractionDigits // set after currencySymbol (iOS 8 bug)
			}
			format.maximum = Decimal(C.maxMoney) / pow(10.0, maxDigits) as NSNumber
			return format
		}
	}

	/// Local currency amounts shown with the rate's symbol. `currencySymbol` nil keeps the locale's.
	static func localCurrency(symbol currencySymbol: String?, minimumFractionDigits: Int?) -> NumberFormatter {
		let key = "local|\(currencySymbol ?? "default")|\(minimumFractionDigits.map(String.init) ?? "default")"
		return number(key) {
			let format = NumberFormatter()
			format.isLenient = true
			format.numberStyle = .currency
			format.generatesDecimalNumbers = true
			format.negativePrefix = "-"
			if let currencySymbol = currencySymbol {
				format.currencySymbol = currencySymbol
			}
			if let minimumFractionDigits = minimumFractionDigits {
				format.minimumFractionDigits = minimumFractionDigits
			}
			return format
		}
	}
}

extension NumberFormatter {
	static func formattedString(amount: Satoshis, rate: Rate?, minimumFractionDigits: Int?, maxDigits: Int) -> String {
		var output = ""
		if let rate = rate {
			let key = "fiat|\(rate.locale.identifier)|\(minimumFractionDigits.map(String.init) ?? "default")"
			let formatter = FormatterCache.number(key) {
				let formatter = NumberFormatter()
				if let minimumFractionDigits = minimumFractionDigits {
					formatter.minimumFractionDigits = minimumFractionDigits
				}
				formatter.locale = rate.locale
				formatter.numberStyle = .currency
				return formatter
			}
			let value = (Double(amount.rawValue) / Double(C.satoshis)) * rate.rate
			output = formatter.string(from: value as NSNumber) ?? "error"
		} else {
			// Amount's Litecoin format sets a minimum of 0 fraction digits unless one is given.
			let formatter = FormatterCache.litecoin(maxDigits: maxDigits, minimumFractionDigits: minimumFractionDigits ?? 0)
			let bits = Bits(satoshis: amount)
			output = formatter.string(from: bits.rawValue as NSNumber) ?? "error"
		}
		return output
	}
}
