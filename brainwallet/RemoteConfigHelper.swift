import FirebaseAnalytics
import FirebaseCore
import FirebaseRemoteConfig
import Foundation
import KeychainAccess
import UIKit

enum RemoteConfigKeys: String {
	case keyFeatureMenuHiddenExample = "feature_menu_hidden_example"
	case keyFeatureSelectedPeersEnabled = "feature_selected_peers_enabled"
	case keyApiBaseurlProdNewEnabled = "key_api_baseurl_prod_new_enabled"
	case keyApiBaseurlDevNewEnabled = "key_api_baseurl_dev_new_enabled"
	case keyKeystoreManagerEnabled = "key_keystore_manager_enabled"
	case keyProdApiBaseurl = "key_prod_api_baseurl"
	case keyDevApiBaseurl = "key_dev_api_baseurl"
	case pathShopContent = "path_shop_content"
	case keyShareMessageContent = "share_message_content"
	case keyBuyTabLabel = "buy_tab_label"
}

class RemoteConfigHelper: NSObject {
	static let sharedInstance = RemoteConfigHelper()

	private var remoteConfig: RemoteConfig?
	private let settings = RemoteConfigSettings()
	private let keychainEnvironment = Keychain(service: "brainwallet.environment")
	private let debugFetchInterval: TimeInterval = 0 // seconds
	private let productionFetchInterval: TimeInterval = 60 * 180 // seconds; Fetch every 3 hours in production
	// mode
	override init() {
		super.init()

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

		#if DEBUG && targetEnvironment(simulator)
			if E2ETestMode.isActive { return } // bundled defaults only
		#endif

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

	func getString(key keyName: String) -> String {
		return remoteConfig?[keyName].stringValue ?? ""
	}

	func getNumber(key keyName: String) -> NSNumber {
		return remoteConfig?[keyName].numberValue ?? 0
	}

	func getBool(key keyName: String) -> Bool {
		return remoteConfig?[keyName].boolValue ?? false
	}

	func getBool(key keyName: String, defaultValue: Bool) -> Bool {
		guard let value = remoteConfig?[keyName], value.source != .static else { return defaultValue }
		return value.boolValue
	}
}
