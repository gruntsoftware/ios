//
//  ShareInvite.swift
//  brainwallet
//
//  Copyright © 2026 Grunt Software, LTD. All rights reserved.
//

import Foundation

/// The invite text and the WhatsApp link used by the Share tab.
enum ShareInvite {

    /// Sends iPhones to the App Store and Android phones to Google Play.
    static let downloadURL = "https://download.brainwallet.co"

    /// WhatsApp and WhatsApp Business both answer to this scheme.
    /// It must be listed under LSApplicationQueriesSchemes for `canOpenURL` to see it.
    static let whatsAppScheme = "whatsapp"

    /// Used only when Remote Config has no share message, e.g. when Firebase isn't configured.
    static var defaultMessage: String {
        // The whole sentence is the string catalog key, so it stays on one line.
        String(
            // swiftlint:disable:next line_length
            localized: "Hey! I'm using Brainwallet to send and receive Litecoin in minutes. Get it here: \(downloadURL)."
        )
    }

    /// The invite text: Remote Config's `share_message_content`, the same parameter Android reads.
    static var message: String {
        message(remoteValue: RemoteConfigHelper.sharedInstance
            .getString(key: RemoteConfigKeys.keyShareMessageContent.rawValue))
    }

    /// The Remote Config value without surrounding whitespace, or `defaultMessage` when it is blank.
    static func message(remoteValue: String) -> String {
        let trimmed = remoteValue.trimmingCharacters(in: .whitespacesAndNewlines)
        return trimmed.isEmpty ? defaultMessage : trimmed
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
