//
//  ShopBentoPage.swift
//  brainwallet
//
//  Copyright © 2026 Grunt Software, LTD. All rights reserved.
//

import Foundation

/// The shop bento's pages, in the order the pager shows and auto-scrolls them.
/// Mirrors Android's `ShopBentoPage`.
enum ShopBentoPage: Int, CaseIterable {
    case moonPay
    case exportTransactions
    case trustedNode
    case cardRefill

    /// How long a page stays on screen before the pager moves on
    static let pagePauseSeconds: TimeInterval = 5.0

    /// How long the MoonPay page holds its finished layout after its intro animation
    static let moonPayLayoutHoldSeconds: TimeInterval = 5.0

    var pauseSeconds: TimeInterval {
        switch self {
        case .moonPay:
            return MoonPayShopView.animationSeconds + Self.moonPayLayoutHoldSeconds
        default:
            return Self.pagePauseSeconds
        }
    }

    /// The page after this one, wrapping from the last back to the first
    var next: ShopBentoPage {
        ShopBentoPage(rawValue: (rawValue + 1) % Self.allCases.count) ?? .moonPay
    }
}
