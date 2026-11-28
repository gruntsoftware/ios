import FirebaseCore
import FirebaseRemoteConfig
import FirebaseAnalytics
import Foundation
import KeychainAccess
import UIKit

enum RemoteConfigKeys: String {
	case KEY_FEATURE_MENU_HIDDEN_EXAMPLE = "feature_menu_hidden_example"
	case KEY_FEATURE_SELECTED_PEERS_ENABLED = "feature_selected_peers_enabled"
	case KEY_API_BASEURL_PROD_NEW_ENABLED = "key_api_baseurl_prod_new_enabled"
	case KEY_API_BASEURL_DEV_NEW_ENABLED = "key_api_baseurl_dev_new_enabled"
	case KEY_KEYSTORE_MANAGER_ENABLED = "key_keystore_manager_enabled"
	case KEY_PROD_API_BASEURL = "key_prod_api_baseurl"
	case KEY_DEV_API_BASEURL = "key_dev_api_baseurl"
    case PATH_SHOP_CONTENT = "path_shop_content"
}

class RemoteConfigHelper: NSObject {
	static let sharedInstance = RemoteConfigHelper()

	/// nil when Firebase isn't configured (unit tests skip FirebaseApp.configure()), the getters then return defaults
	private var remoteConfig: RemoteConfig?
	private let settings = RemoteConfigSettings()
	private let keychainEnvironment = Keychain(service: "brainwallet.environment")
	private let debugFetchInterval: TimeInterval = 0 // seconds
	private let productionFetchInterval: TimeInterval = 60 * 180 // seconds; Fetch every 3 hours in production mode
	override init() {
		super.init()
		// RemoteConfig.remoteConfig() raises an uncatchable exception without a configured FirebaseApp
		guard FirebaseApp.app() != nil else { return }
		remoteConfig = RemoteConfig.remoteConfig()
		setupRemoteConfig()
	}

	deinit {}

	func wipeEnvironmentKeychain() throws {
		try keychainEnvironment.removeAll()
	}

	private func setupRemoteConfig() {
		guard let remoteConfig = remoteConfig else { return }
		remoteConfig.setDefaults(fromPlist: "remote-config-defaults")
		#if DEBUG
			settings.minimumFetchInterval = debugFetchInterval
		#else
			settings.minimumFetchInterval = productionFetchInterval
		#endif

		remoteConfig.configSettings = settings

		/// Call the first time
		fetchAndActivateRemoteConfig()

		/// Update based on remote changes, the listener has already fetched them
		remoteConfig.addOnConfigUpdateListener { [weak self] _, error in
			if let error = error {
				Analytics.logEvent("error_remote_config", parameters: ["error": error.localizedDescription])
				return
			}
			self?.remoteConfig?.activate { _, _ in }
		}
	}

	private func fetchAndActivateRemoteConfig() {
		remoteConfig?.fetch { [weak self] status, _ in
			if status == .success {
				self?.remoteConfig?.activate { _, _ in }
			}
		}
	}

	func getString(key: String) -> String {
		return remoteConfig?[key].stringValue ?? ""
	}

	func getNumber(key: String) -> NSNumber {
		return remoteConfig?[key].numberValue ?? 0
	}

	func getBool(key: String) -> Bool {
		return remoteConfig?[key].boolValue ?? false
	}

	func getBool(key: String, defaultValue: Bool) -> Bool {
		guard let value = remoteConfig?[key], value.source != .static else { return defaultValue }
		return value.boolValue
	}
}
