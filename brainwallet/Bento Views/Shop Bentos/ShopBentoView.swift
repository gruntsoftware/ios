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
    
    private func userHasTransactions() -> Bool {
        return !(newMainViewModel.transactions ?? []).isEmpty
    }

    private var visibleShopPages: [ShopBentoPage] {
        ShopBentoPage.visiblePages(userHasTransactions: userHasTransactions())
    }

    var body: some View {
        TabView(selection: $selectedShopPage) {
            MoonPayShopView(userPrefersDarkTheme: $userPrefersDarkTheme,
                            isActive: selectedShopPage == .moonPay) {
                newMainViewModel.shouldShowBuyReceive = true
            }
            .tag(ShopBentoPage.moonPay)
            .accessibilityIdentifier("moonPayShopView")

            if userHasTransactions() {
                ExportTransactionsShopView(userPrefersDarkTheme: $userPrefersDarkTheme,
                                           onTap: onExportTransactionsTap)
                .tag(ShopBentoPage.exportTransactions)
                .accessibilityIdentifier("exportTransactionsShopView")
            }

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
            try? await Task.sleep(for: .seconds(selectedShopPage.pauseSeconds))
            guard !Task.isCancelled else { return }
            withAnimation {
                selectedShopPage = selectedShopPage.next(in: visibleShopPages)
            }
        }
        .onChange(of: userHasTransactions()) { _, hasTransactions in
            // the Export page just disappeared from under the user, e.g. after a wallet wipe
            if !hasTransactions, selectedShopPage == .exportTransactions {
                selectedShopPage = selectedShopPage.next(in: visibleShopPages)
            }
        }
    }
}
