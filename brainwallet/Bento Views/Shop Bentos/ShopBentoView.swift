//
//  ShopBentoView.swift
//  brainwallet
//
//  Created by Kerry Washington on 07/10/2025.
//  Copyright © 2025 Grunt Software, LTD. All rights reserved.
//

import SwiftUI

/// Pager for the shop bento: MoonPay, Export Transactions, Trusted Node and Card Refill pages,
/// with no page indicator. Moves to the next page on its own after each page's pause; a swipe
/// restarts the pause for the page swiped to.
struct ShopBentoView: View {

    @ObservedObject
    var shopViewModel: ShopBentoViewModel

    @ObservedObject
    var newMainViewModel: NewMainViewModel

    @Binding
    var userPrefersDarkTheme: Bool

    let onExportTransactionsTap: () -> Void

    /// Called with whether the trusted node has already been bought
    let onTrustedNodeTap: (Bool) -> Void

    @State
    private var selectedShopPage: ShopBentoPage = .moonPay

    init(shopBentoViewModel: ShopBentoViewModel,
         newMViewModel: NewMainViewModel,
         userPrefersDarkTheme: Binding<Bool>,
         onExportTransactionsTap: @escaping () -> Void,
         onTrustedNodeTap: @escaping (Bool) -> Void) {
        _userPrefersDarkTheme = userPrefersDarkTheme
        shopViewModel = shopBentoViewModel
        newMainViewModel = newMViewModel
        self.onExportTransactionsTap = onExportTransactionsTap
        self.onTrustedNodeTap = onTrustedNodeTap
    }

    var body: some View {
        TabView(selection: $selectedShopPage) {
            MoonPayShopView(userPrefersDarkTheme: $userPrefersDarkTheme) {
                newMainViewModel.shouldShowBuyReceive = true
            }
            .tag(ShopBentoPage.moonPay)
            .accessibilityIdentifier("moonPayShopView")

            ExportTransactionsShopView(userPrefersDarkTheme: $userPrefersDarkTheme,
                                       onTap: onExportTransactionsTap)
            .tag(ShopBentoPage.exportTransactions)
            .accessibilityIdentifier("exportTransactionsShopView")

            TrustedNodeShopView(userPrefersDarkTheme: $userPrefersDarkTheme,
                                onTap: onTrustedNodeTap)
            .tag(ShopBentoPage.trustedNode)
            .accessibilityIdentifier("trustedNodeShopView")

            CardRefillShopView(shopBentoViewModel: shopViewModel,
                               newMViewModel: newMainViewModel,
                               userPrefersDarkTheme: $userPrefersDarkTheme)
            .tag(ShopBentoPage.cardRefill)
            .accessibilityIdentifier("cardRefillShopView")
        }
        .tabViewStyle(.page(indexDisplayMode: .never))
        .cornerRadius(bentoCornerRadius)
        .task(id: selectedShopPage) {
            // restarts whenever the page changes, by swipe or by the pager itself
            try? await Task.sleep(for: .seconds(selectedShopPage.pauseSeconds))
            guard !Task.isCancelled else { return }
            withAnimation {
                selectedShopPage = selectedShopPage.next
            }
        }
    }
}
