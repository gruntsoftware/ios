//
//  MoonPayShopView.swift
//  brainwallet
//
//  Copyright © 2026 Grunt Software, LTD. All rights reserved.
//

import SwiftUI
import FirebaseAnalytics

/// MoonPay page of the shop bento: the symbol fades in spinning clockwise in the middle of the
/// page, spins over to the top right as the title appears, then the subtitle fades in. Replays
/// each time the page comes on screen.
struct MoonPayShopView: View {

    static let symbolFadeSeconds = 0.4
    static let symbolSpinSeconds = 1.0
    static let symbolMoveSeconds = 0.5
    static let subtitleFadeSeconds = 0.4
    static let animationSeconds = symbolSpinSeconds + symbolMoveSeconds + subtitleFadeSeconds

    private static let symbolStartDegrees = -420.0
    private static let symbolFadedInDegrees = -60.0

    /// Centre of the symbol's large circle in its 865 x 865 artwork, so it spins in place
    private static let symbolPivot = UnitPoint(x: 367.65 / 865.0, y: 499.55 / 865.0)

    @Binding
    var userPrefersDarkTheme: Bool

    let onTap: () -> Void

    @State
    private var symbolOpacity = 0.0

    @State
    private var symbolRotation = Self.symbolStartDegrees

    @State
    private var symbolIsDocked = false

    @State
    private var titleOpacity = 0.0

    @State
    private var subtitleOpacity = 0.0

    /// Where the symbol ends up: the centre of its slot beside the title
    @State
    private var dockedSymbolCentre: CGPoint = .zero

    private let symbolSize: CGFloat = 55.0
    private let pagePadding: CGFloat = 10.0
    private let coordinateSpaceName = "moonPayShopPage"

    /// true while this is the pager's current page; the intro plays each time it turns true
    let isActive: Bool

    init(userPrefersDarkTheme: Binding<Bool>, isActive: Bool, onTap: @escaping () -> Void) {
        _userPrefersDarkTheme = userPrefersDarkTheme
        self.isActive = isActive
        self.onTap = onTap
    }

    var body: some View {
        GeometryReader { geometry in

            let textColor: Color = userPrefersDarkTheme ? .white : .black
            // start with the symbol's pivot, not its frame centre, on the page centre
            let pivotOffset = CGPoint(x: (Self.symbolPivot.x - 0.5) * symbolSize,
                                      y: (Self.symbolPivot.y - 0.5) * symbolSize)
            let startCentre = CGPoint(x: geometry.size.width / 2 - pivotOffset.x,
                                      y: geometry.size.height / 2 - pivotOffset.y)

            ZStack {
                BentoBackgroundView(userPrefersDarkTheme: $userPrefersDarkTheme)
                    .edgesIgnoringSafeArea(.all)

                VStack(alignment: .leading, spacing: -6) {
                    HStack(alignment: .top, spacing: 4) {
                        Text("Need more Litecoin?")
                            .modifier(BWIPSBold(size: 18.0, lineLimit: 2))
                            .multilineTextAlignment(.leading)
                            .foregroundStyle(textColor)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .opacity(titleOpacity)

                        // holds the symbol's docked spot; the symbol itself is drawn above
                        Color.clear
                            .frame(width: symbolSize, height: symbolSize)
                            .offset(y: -8)
                            .background(
                                GeometryReader { slot in
                                    let frame = slot.frame(in: .named(coordinateSpaceName))
                                    Color.clear
                                        .onAppear {
                                            dockedSymbolCentre = CGPoint(x: frame.midX, y: frame.midY - 8)
                                        }
                                        .onChange(of: frame) { _, newFrame in
                                            dockedSymbolCentre = CGPoint(x: newFrame.midX, y: newFrame.midY - 8)
                                        }
                                }
                            )
                    }
                    Text("Get it here in minutes")
                        .modifier(BWIPSLight(size: 16.0))
                        .foregroundStyle(textColor)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .opacity(subtitleOpacity)
                }
                .padding(pagePadding)
                .frame(maxHeight: .infinity, alignment: .center)

                Image(userPrefersDarkTheme ? "moonpay-symbol-wht" : "moonpay-symbol-blk")
                    .resizable()
                    .aspectRatio(contentMode: .fit)
                    .frame(width: symbolSize, height: symbolSize)
                    .rotationEffect(.degrees(symbolRotation), anchor: Self.symbolPivot)
                    .position(symbolIsDocked ? dockedSymbolCentre : startCentre)
                    .opacity(symbolOpacity)
                    .accessibilityLabel(Text("Powered by Moonpay"))
            }
            .coordinateSpace(name: coordinateSpaceName)
            .contentShape(Rectangle())
            .onTapGesture {
                Analytics.logEvent("user_did_tap_moonpay_shop", parameters: nil)
                onTap()
            }
            // keyed on the pager selection, not appearance: a page-style TabView doesn't
            // reliably re-run .task/onAppear when a page scrolls back into view
            .task(id: isActive) {
                guard isActive else { return }
                await playIntro()
            }
        }
    }

    private func playIntro() async {
        // SwiftUI's Transaction, not the wallet's
        var reset = SwiftUI.Transaction()
        reset.disablesAnimations = true
        withTransaction(reset) {
            symbolOpacity = 0.0
            symbolRotation = Self.symbolStartDegrees
            symbolIsDocked = false
            titleOpacity = 0.0
            subtitleOpacity = 0.0
        }
        // let the reset render first. Changed in the same update, SwiftUI would merge the reset
        // into the spin and only animate from the last resting angle (0°) to -60°, a small nudge
        // instead of the full turn and a bit
        try? await Task.sleep(for: .milliseconds(50))
        guard !Task.isCancelled else { return }

        withAnimation(.linear(duration: Self.symbolFadeSeconds)) {
            symbolOpacity = 1.0
        }
        withAnimation(.linear(duration: Self.symbolSpinSeconds)) {
            symbolRotation = Self.symbolFadedInDegrees
        }
        try? await Task.sleep(for: .seconds(Self.symbolSpinSeconds))
        guard !Task.isCancelled else { return }

        withAnimation(.easeOut(duration: Self.symbolMoveSeconds)) {
            symbolRotation = 0.0
            symbolIsDocked = true
            titleOpacity = 1.0
        }
        try? await Task.sleep(for: .seconds(Self.symbolMoveSeconds))
        guard !Task.isCancelled else { return }

        withAnimation(.easeInOut(duration: Self.subtitleFadeSeconds)) {
            subtitleOpacity = 1.0
        }
    }
}
