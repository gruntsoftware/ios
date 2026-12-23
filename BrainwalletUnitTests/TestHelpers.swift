import Foundation
import Security

func clearKeychain() {
	let classes = [kSecClassGenericPassword as String,
	               kSecClassInternetPassword as String,
	               kSecClassCertificate as String,
	               kSecClassKey as String,
	               kSecClassIdentity as String]
	for className in classes {
		SecItemDelete([kSecClass as String: className] as CFDictionary)
	}
}
