//
//  TrustedNodeShopView.swift
//  brainwallet
//
//  Copyright © 2026 Grunt Software, LTD. All rights reserved.
//

import SwiftUI
import FirebaseAnalytics
import BrainwalletiOSPrivateGeneralPurpose

/// Trusted Node page of the shop bento. Tapping it opens the purchase sheet, or the IP address
/// sheet once the trusted node has been bought, as in Settings > Litecoin.
struct TrustedNodeShopView: View {

    @Binding
    var userPrefersDarkTheme: Bool

    /// Called with whether the trusted node has already been bought
    let onTap: (Bool) -> Void

    @StateObject
    private var storeKitManager = StoreKitManager()

    private let pagePadding: CGFloat = 10.0

    init(userPrefersDarkTheme: Binding<Bool>, onTap: @escaping (Bool) -> Void) {
        _userPrefersDarkTheme = userPrefersDarkTheme
        self.onTap = onTap
    }

    var body: some View {
        let textColor: Color = userPrefersDarkTheme ? .white : .black

        ZStack {
            ShopBackgroundView(userPrefersDarkTheme: $userPrefersDarkTheme,
                               imageName: "trusted_node_bk")
                .edgesIgnoringSafeArea(.all)

            VStack(alignment: .center, spacing: 2) {
                Text("Set a")
                    .modifier(BWIPSMedium(size: 11.0, lineLimit: 2))
                Text("Trusted Node")
                    .modifier(BWIPSBold(size: 20.0, lineLimit: 2))
                Text("More consistent and faster sync")
                    .modifier(BWIPSRegular(size: 13.0, lineLimit: 2))
            }
            .multilineTextAlignment(.center)
            .foregroundStyle(textColor)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .padding(pagePadding)
        }
        .contentShape(Rectangle())
        .onTapGesture {
            Analytics.logEvent("user_did_tap_trusted_node_shop", parameters: nil)
            onTap(storeKitManager.isPurchasedNonConsumable(trustedLTCNodeProductId))
        }
    }
}
