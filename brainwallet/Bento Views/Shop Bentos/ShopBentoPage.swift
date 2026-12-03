//
//  ShopBentoPage.swift
//  brainwallet
//
//  Copyright © 2026 Grunt Software, LTD. All rights reserved.
//

import Foundation

enum ShopBentoPage: Int, CaseIterable {
    case moonPay
    case exportTransactions
    case trustedNode
    case cardRefill

    static let pagePauseSeconds: TimeInterval = 5.0
    static let moonPayLayoutHoldSeconds: TimeInterval = 5.0

    var pauseSeconds: TimeInterval {
        switch self {
        case .moonPay:
            return MoonPayShopView.animationSeconds + Self.moonPayLayoutHoldSeconds
        default:
            return Self.pagePauseSeconds
        }
    }

    var next: ShopBentoPage {
        ShopBentoPage(rawValue: (rawValue + 1) % Self.allCases.count) ?? .moonPay
    }

    /// The pages the pager shows: Export Transactions only once there's something to export
    static func visiblePages(userHasTransactions: Bool) -> [ShopBentoPage] {
        allCases.filter { $0 != .exportTransactions || userHasTransactions }
    }

    /// The first page after this one, in pager order, that's in `pages`, wrapping round.
    /// Works for a page that isn't in `pages` itself (it was just hidden) too.
    func next(in pages: [ShopBentoPage]) -> ShopBentoPage {
        var candidate = next
        for _ in Self.allCases {
            if pages.contains(candidate) { return candidate }
            candidate = candidate.next
        }
        return pages.first ?? .moonPay
    }
}
