//
//  ExportTransactionsShopView.swift
//  brainwallet
//
//  Copyright © 2026 Grunt Software, LTD. All rights reserved.
//

import SwiftUI
import FirebaseAnalytics

/// Export Transactions page of the shop bento. Tapping it opens the export sheet.
struct ExportTransactionsShopView: View {

    @Binding
    var userPrefersDarkTheme: Bool

    let onTap: () -> Void

    private let pagePadding: CGFloat = 10.0

    init(userPrefersDarkTheme: Binding<Bool>, onTap: @escaping () -> Void) {
        _userPrefersDarkTheme = userPrefersDarkTheme
        self.onTap = onTap
    }

    var body: some View {
        GeometryReader { geometry in

            let textColor: Color = userPrefersDarkTheme ? .white : .black

            ZStack {
                BentoBackgroundView(userPrefersDarkTheme: $userPrefersDarkTheme)
                    .edgesIgnoringSafeArea(.all)

                VStack(alignment: .leading, spacing: 2) {
                    Text("Export your Transactions")
                        .modifier(BWIPSSemiBold(size: 16.0, lineLimit: 2))
                        .multilineTextAlignment(.leading)
                        .foregroundStyle(textColor)
                        .frame(maxWidth: .infinity, alignment: .leading)
                    Text("Get them in CSV or PDF")
                        .modifier(BWIPSRegular(size: 12.0, lineLimit: 2))
                        .multilineTextAlignment(.leading)
                        .foregroundStyle(textColor)
                        .frame(maxWidth: .infinity, alignment: .leading)
                    Image("shop_export")
                        .resizable()
                        .aspectRatio(contentMode: .fit)
                        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
                        // tucks the image into the bottom right, cropped by the bento corner
                        .offset(x: geometry.size.width * 0.1,
                                y: geometry.size.height * 0.1)
                }
                .padding(pagePadding)
            }
            .contentShape(Rectangle())
            .onTapGesture {
                Analytics.logEvent("user_did_tap_export_transactions_shop", parameters: nil)
                onTap()
            }
        }
    }
}
