import Foundation
import UIKit

struct Rate: Codable, Hashable {

	let code: String
	let name: String
	let rate: Double
	let lastTimestamp: Date

    /// Calculated parameters
	var currencySymbol: String {
		if let symbol = Rate.symbolMap[code] {
			return symbol
		} else {
			let components: [String: String] = [NSLocale.Key.currencyCode.rawValue: code]
			let identifier = Locale.identifier(fromComponents: components)
			return Locale(identifier: identifier).currencySymbol ?? code
		}
	}

	/// The shortest symbol any locale uses for each currency code.
	///
	/// Building it asks every locale on the device (about 1,000) for its currency symbol.
	/// Foundation keeps each of those locales, with the number formatters it made inside
	/// them, for the life of the app: about 11 MB. So the map is built once per iOS
	/// version and saved, and later launches load it instead.
	static var symbolMap: [String: String] = {
		let defaults = UserDefaults.standard
		let osVersion = ProcessInfo.processInfo.operatingSystemVersionString
		if defaults.string(forKey: symbolMapOSVersionKey) == osVersion,
		   let saved = defaults.dictionary(forKey: symbolMapKey) as? [String: String],
		   !saved.isEmpty {
			return saved
		}
		let map = buildSymbolMap()
		defaults.set(map, forKey: symbolMapKey)
		defaults.set(osVersion, forKey: symbolMapOSVersionKey)
		return map
	}()

	private static let symbolMapKey = "currencySymbolMap"
	private static let symbolMapOSVersionKey = "currencySymbolMapOSVersion"

	private static func buildSymbolMap() -> [String: String] {
		var map = [String: String]()
		for identifier in Locale.availableIdentifiers {
			let locale = Locale(identifier: identifier)
            guard let code = locale.currency?.identifier else { continue }
			guard let symbol = locale.currencySymbol else { continue }
			if let collision = map[code] {
				if collision.utf8.count > symbol.utf8.count {
					map[code] = symbol
				}
			} else {
				map[code] = symbol
			}
		}
		return map
	}

	var locale: Locale {
		let components: [String: String] = [NSLocale.Key.currencyCode.rawValue: code]
		let identifier = Locale.identifier(fromComponents: components)
		return Locale(identifier: identifier)
	}

	static var empty: Rate {
		return Rate(code: "", name: "", rate: 0.0, lastTimestamp: Date())
	}
}

extension Rate {
	init?(data: Any) {
		guard let dictionary = data as? [String: Any] else { return nil }
		guard let code = dictionary["code"] as? String else { return nil }
		guard let name = dictionary["name"] as? String else { return nil }
		guard let rate = dictionary["n"] as? Double else { return nil }
		self.init(code: code, name: name, rate: rate, lastTimestamp: Date())
	}

	var dictionary: [String: Any] {
		return [
			"code": code,
			"name": name,
			"n": rate
		]
	}
}

extension Rate: Equatable {}

func == (lhs: Rate, rhs: Rate) -> Bool {
	return lhs.code == rhs.code && lhs.name == rhs.name && lhs.rate == rhs.rate
}
