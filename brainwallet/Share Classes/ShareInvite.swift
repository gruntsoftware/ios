//
//  ShareInvite.swift
//  brainwallet
//
//  Copyright © 2026 Grunt Software, LTD. All rights reserved.
//

import Foundation

/// Builds the invite text and the WhatsApp link used by the Share tab.
enum ShareInvite {

    /// Sends iPhones to the App Store and Android phones to Google Play.
    static let downloadURL = "https://download.brainwallet.co"

    /// WhatsApp and WhatsApp Business both answer to this scheme.
    /// It must be listed under LSApplicationQueriesSchemes for `canOpenURL` to see it.
    static let whatsAppScheme = "whatsapp"

    static var defaultMessage: String {
        String(localized: "Hey! I'm using Brainwallet to send and receive Litecoin in minutes. Get it here: \(downloadURL).")
    }

    /// `whatsapp://send?text=…`, which opens WhatsApp's contact picker with the text filled in.
    static func whatsAppURL(text: String) -> URL? {
        /// `urlQueryAllowed` keeps &, =, + and ?, which would cut the text short or turn into spaces.
        var allowed = CharacterSet.urlQueryAllowed
        allowed.remove(charactersIn: "&=+?#/")
        guard let encoded = text.addingPercentEncoding(withAllowedCharacters: allowed) else {
            return nil
        }
        return URL(string: "\(whatsAppScheme)://send?text=\(encoded)")
    }

    /// Whether WhatsApp (or WhatsApp Business) is installed.
    static func isWhatsAppInstalled(canOpenURL: (URL) -> Bool) -> Bool {
        guard let url = URL(string: "\(whatsAppScheme)://") else { return false }
        return canOpenURL(url)
    }
}
