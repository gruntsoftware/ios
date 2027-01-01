//
//  NewMainView.swift
//  brainwallet
//
//  Created by Kerry Washington on 03/05/2025.
//  Copyright © 2025 Grunt Software, LTD. All rights reserved.
//

import AlertToast
import BrainwalletiOSPrivateGeneralPurpose
import FirebaseAnalytics
import SwiftUI
import StoreKit

struct NewMainView: View {

    @Environment(\.requestReview)
    private var requestReview

    @ObservedObject
    var newMainViewModel: NewMainViewModel

    @ObservedObject
    var newReceiveViewModel: NewReceiveViewModel

    @StateObject
    var gameHubViewModel = GameHubViewModel()

    @StateObject
    var shopViewModel = ShopBentoViewModel()

    @State
    private var userDidTapSend: Bool = false

    @State
    private var shouldCustomToast: Bool = false

    @State
    private var userDidTapSendWhileSyncing: Bool = false

    @State
    private var shouldShowTransactionDetail: Bool = false

    @State
    private var disableTransactionDetail: Bool = false

    @State
    private var userDidTapBuyReceive: Bool = false

    @State
    private var userDidTapShare: Bool = false

    @State
    private var userBalanceIsEmpty: Bool = true

    @State
    private var walletIsSyncing: Bool = true

    @State
    private var shouldShowExportOptions: Bool = false

    @State
    private var shouldShowExportSheet: Bool = false

    @State
    private var shouldShowShopTrustedNodeSheet: Bool = false

    @State
    private var shouldShowShopTrustedNodeIPSheet: Bool = false

    @State
    private var shouldShowPromptAlert: Bool = false

    @State
    private var currentPrompt: PromptType = .noPrompt

    @State
    var shouldShowSettings: Bool = false

    @State
    private var shouldRing: Bool = false

    @State
    private var shouldAnimateLock: Bool = false

    @State
    private var bellAngle: Double = 0.0

    private let buttonSize: CGFloat = 20.0

    private let bentoPadding = 2.0

    private let bentoStackSpacing = 7.0

    private let bottomTabFont: CGFloat = 13.0

    private let bottomTabIconSize: CGFloat = 19.0

    private let bottomTabIconWeight: Font.Weight = .regular

    private let bottomBarHeight: CGFloat = 72.0

    private let buttonPlatformFactor: CGFloat = 2.1

    private let noSendTitle = String(localized: "Send is Disabled")

    private let noSendMessage = """
    While syncing, send is disabled the \
    database catchs up to the latest block.\nPlease try again later.
    """

    private let pasteXMessage = String(localized: "Copied! Paste your score to X.")

    @State
    private var mainGradientStyle: MainGradientStyle = .lightStyle

    @State
    private var userPrefersDarkTheme = UserDefaults.userPreferredDarkTheme

    let appDelegate = UIApplication.shared.delegate as! AppDelegate

    private let socialsURL = URL(string: BrainwalletSocials.linktree)!

    init(viewModel: NewMainViewModel,
         receiveViewModel: NewReceiveViewModel) {
        newMainViewModel = viewModel
        newReceiveViewModel = receiveViewModel
    }

    var body: some View {
        GeometryReader { geometry in

            let height = geometry.size.height
            let midBentoHeight = geometry.size.height
            let sheetContentHeight = height * 0.7
            let navTabIconSize: CGFloat = 18.0
            let navTabIconWeight: Font.Weight = .regular

            let content = BrainwalletColor.content
            NavigationStack {
                ZStack(alignment: .bottom) {

                    if userPrefersDarkTheme {
                        LinearGradient(gradient: Gradient(colors: mainGradientStyle.maskGradientStops),
                                       startPoint: .top, endPoint: .bottom)
                            .edgesIgnoringSafeArea(.all)
                            .offset(x: 0, y: -20)
                            .transition(.opacity)
                    } else {
                        Color(#colorLiteral(red: 0.9725490196, green: 0.9803921569, blue: 0.9843137255, alpha: 1))
                            .edgesIgnoringSafeArea(.all)
                            .offset(x: 0, y: -20)
                    }

                    VStack(spacing: bentoStackSpacing) {
                        BalanceBentoView(viewModel: newMainViewModel,
                                         userPrefersDarkTheme: $userPrefersDarkTheme)
                            .frame(height: balanceBentoHeight, alignment: .top)
                            .padding(.top, 10)
                            .accessibilityIdentifier("balanceBentoView")

                        if shouldShowTransactionDetail {
                            TransactionDetailBentoView(viewModel: newMainViewModel,
                                                       userPrefersDarkTheme: $userPrefersDarkTheme)
                                .frame(maxHeight: 320, alignment: .top)
                                .scaleEffect(x: 1.0, y: shouldShowTransactionDetail ? 1.0 : 0.0, anchor: .top)
                                .transition(.scale)
                                .accessibilityIdentifier("transactionDetailBentoView")
                            Spacer()
                        }
                        TransactionHistoryBentoView(viewModel: newMainViewModel,
                                                    detailIsShowing: $shouldShowTransactionDetail,
                                                    userPrefersDarkTheme: $userPrefersDarkTheme)
                            .frame(height: transactionsBentoHeight, alignment: .bottom)
                            .accessibilityIdentifier("transactionHistoryBentoView")

                        if !shouldShowTransactionDetail {
                            Group {
                                HStack(spacing: bentoStackSpacing) {
                                    TutorialsBentoView(viewModel: newMainViewModel,
                                                       userPrefersDarkTheme: $userPrefersDarkTheme)
                                        .frame(maxHeight: midBentoHeight * 0.9, alignment: .top)
                                        .accessibilityIdentifier("tutorialsBentoView")

                                    GeometryReader { geo in

                                        let heightPadded = geo.size.height - bentoStackSpacing
                                        VStack(spacing: bentoStackSpacing) {
                                            LTCPriceBentoView(viewModel: newMainViewModel,
                                                              userPrefersDarkTheme: $userPrefersDarkTheme)
                                                .frame(maxHeight: max(0, heightPadded * 0.7))
                                                .accessibilityIdentifier("ltcPriceBentoView")
                                            ShopBentoView(shopBentoViewModel: shopViewModel,
                                                          newMViewModel: newMainViewModel,
                                                          userPrefersDarkTheme: $userPrefersDarkTheme,
                                                          onExportTransactionsTap: {
                                                              // nothing to export yet, as with the export
                                                              // button in the transaction detail
                                                              guard !(newMainViewModel.transactions ?? []).isEmpty else { return }
                                                              shouldShowExportSheet = true
                                                          },
                                                          onTrustedNodeTap: { isPurchased in
                                                              if isPurchased {
                                                                  shouldShowShopTrustedNodeIPSheet = true
                                                              } else {
                                                                  shouldShowShopTrustedNodeSheet = true
                                                              }
                                                          })
                                                          .frame(maxHeight: max(0, heightPadded * 0.3))
                                                          .accessibilityIdentifier("shopBentoView")
                                        }
                                    }
                                }
                                .frame(maxHeight: height * 0.5, alignment: .top)
                                GameHubCarouselBentoView(viewModel: newMainViewModel,
                                                         userPrefersDarkTheme: $userPrefersDarkTheme,
                                                         shouldShowGameSDK: $newMainViewModel.shouldShowGameSDK,
                                                         onGameHubTap: saveEmojisOrLaunchGame)
                                    .frame(idealHeight: balanceBentoHeight * 0.9,
                                           maxHeight: balanceBentoHeight,
                                           alignment: .top)
                                    .accessibilityIdentifier("gameHubCarouselBentoView")
                            }
                            .scaleEffect(x: 1.0, y: shouldShowTransactionDetail ? 0.0 : 1.0, anchor: .bottom)
                            .transition(.scale)

                        }
                        Spacer()
                    }
                    .frame(maxHeight: .infinity, alignment: .init(horizontal: .center, vertical: .top))
                    .padding([.leading, .trailing], bentoPadding + 10)
                }
                .toolbar {

                    ToolbarItem(placement: .navigationBarLeading) {
                        HStack {
                            Button(action: {
                                userPrefersDarkTheme.toggle()
                                newMainViewModel.updateTheme(shouldBeDark: userPrefersDarkTheme)
                            }) {

                                Image(systemName: userPrefersDarkTheme ?
                                    "sun.max" : "moon.stars")
                                    .font(.system(size: navTabIconSize, weight: navTabIconWeight))
                                    .frame(width: navTabIconSize, height: navTabIconSize)
                                    .foregroundColor(content)

                            }
                            .sensoryFeedback(.success, trigger: userPrefersDarkTheme)
                            .accessibilityIdentifier("themePreferenceButton")
                            .padding(.horizontal, 8)

                            Button(action: {

                                shouldAnimateLock = true
                                delay(0.6) {
                                    newMainViewModel.lockBrainwallet()
                                }
                            }) {
                                Image(systemName: shouldAnimateLock ? "lock" : "lock.open")
                                    .font(.system(size: navTabIconSize, weight: navTabIconWeight))
                                    .frame(width: navTabIconSize, height: navTabIconSize)
                                    .foregroundColor(content)

                            }
                            .sensoryFeedback(.success, trigger: userPrefersDarkTheme)
                            .accessibilityIdentifier("themePreferenceButton")
                            .padding(.horizontal, 8)
                        }

                    }

                    ToolbarItem(placement: .navigationBarTrailing) {
                        Button(action: {
                            newMainViewModel.shouldShowSettings.toggle()
                            shouldShowSettings = newMainViewModel.shouldShowSettings
                            newMainViewModel.userDidTapTheSettingsButton()
                        }) {

                            Image(systemName: "line.3.horizontal")
                                .font(.system(size: navTabIconSize, weight: navTabIconWeight))
                                .frame(width: navTabIconSize, height: navTabIconSize)
                                .foregroundColor(content)
                        }
                        .accessibilityIdentifier("settingsButton")
                        .padding(6)
                    }
                }
                .safeAreaInset(edge: .bottom) {
                    /// Equal-width columns: the 3rd item sits at the centre and the
                    /// 1st and 5th are the same distance from it, whatever the label widths.
                    HStack(spacing: 0) {
                        Button(action: {
                            userDidTapSend.toggle()
                        }, label: {
                            bottomBarItem(
                                icon: Image(systemName: "paperplane"),
                                title: "Send",
                                isDimmed: walletIsSyncing
                            )
                        })
                        .disabled(walletIsSyncing)
                        .accessibilityIdentifier("sendTabBarItem")

                        Button(action: {
                            userDidTapBuyReceive.toggle()
                        }, label: {
                            bottomBarItem(icon: Image("money.bag"),
                                 title: "\(buyTabLabel)")
                        })
                        .accessibilityIdentifier("buyReceiveTabBarItem")

                        Button(action: {
                            userDidTapShare.toggle()
                        }, label: {
                            bottomBarItem(icon: Image(systemName: "message"),
                                title: "Share")
                        })
                        .accessibilityIdentifier("shareBarItem")

                        Button(action: saveEmojisOrLaunchGame, label: {
                            bottomBarItem(icon: Image(systemName: "gamecontroller"), title: "Game Hub")
                        })
                        .accessibilityIdentifier("gameHubTabBarItem")

                        Button(action: {
                            withAnimation(.spring(response: 0.4, dampingFraction: 0.8)) {
                                shouldShowTransactionDetail.toggle()
                            }
                        }, label: {
                            bottomBarItem(
                                icon: Image(systemName: historyIconName),
                                title: shouldShowTransactionDetail ? " Home " : "History"
                            )
                            .animation(.easeInOut, value: shouldShowTransactionDetail)
                        })
                        .disabled(disableTransactionDetail)
                        .accessibilityIdentifier("historyHubTabBarItem")
                    }
                    .frame(maxWidth: .infinity)
                    .frame(height: bottomBarHeight)
                    .modifier(BottomBarGlassModifier())
                    .padding(.horizontal, bentoPadding + 16)
                }
                .onAppear {
                    userPrefersDarkTheme = newMainViewModel.userPrefersDarkMode
                    mainGradientStyle = userPrefersDarkTheme ? .darkStyle : .lightStyle
                    walletIsSyncing = newMainViewModel.walletIsSyncing
                    gameHubViewModel.walletManager = newMainViewModel.walletManager
                }
                .onChange(of: newMainViewModel.filteredTransactions) { _, _ in
                    disableTransactionDetail = newMainViewModel.filteredTransactions.isEmpty
                }
                .onChange(of: newMainViewModel.userPrefersDarkMode) { _, _ in
                    userPrefersDarkTheme = newMainViewModel.userPrefersDarkMode
                    mainGradientStyle = userPrefersDarkTheme ? .darkStyle : .lightStyle
                }
                .onChange(of: newMainViewModel.walletIsSyncing) { _, newState in
                    walletIsSyncing = newState
                }
                .onChange(of: newMainViewModel.userWantsToTopUp) { _, newState in
                    if newState {
                        userDidTapBuyReceive.toggle()
                    }
                }
                .onChange(of: newMainViewModel.gameExitUpdated) { _, _ in

                    if newMainViewModel.gameExitUpdated {
                        let gameExitDictionary = newMainViewModel.gameExitDictionary
                        let payload = gameExitDictionary["jsonString"] as? String
                        guard let payload = payload,
                              let data = payload.data(using: .utf8),
                              let screenShotData = gameExitDictionary["screenshotdata"] as? Data else { return }

                        do {
                            let decodedPayload = try JSONDecoder().decode(GameExitPayload.self, from: data)
                            let decodedObject = decodedPayload.exitData
                            let socialNetwork: String = decodedObject.socialNetwork
                            let social = SocialPostViewModel()
                            guard let image = social.image(from: screenShotData) else { return }

                            Analytics
                                .logEvent("user_may_post_score_to_social",
                                          parameters: [
                                              "social_network": socialNetwork
                                          ])
                            if socialNetwork == "twitter" {
                                shouldCustomToast.toggle()
                                delay(3) {
                                    social.shareToX(image: image)
                                    shouldCustomToast.toggle()
                                }
                            } else if socialNetwork == "instagram" {
                                social.shareToInstagramStories(image: image)
                            }
                            newMainViewModel.gameExitUpdated = false

                        } catch {
                            print("Failed to decode payload: \(error)")
                        }
                    }
                }
                .translucentSheet(isPresented: $userDidTapSend,
                                  height: .height(walletIsSyncing ? height * 0.4 : sheetContentHeight),
                                  background: .ultraThickMaterial) {
                    if !walletIsSyncing {
                        BentoSendModalView(viewModel: newMainViewModel,
                                           userPrefersDarkTheme: $userPrefersDarkTheme,
                                           userWalletIsEmpty: $userBalanceIsEmpty,
                                           shouldShowView: $userDidTapSend)
                    } else {
                        BentoNoSendModalView(userPrefersDarkTheme: $userPrefersDarkTheme,
                                             shouldShowView: $userDidTapSend)
                    }
                }
                .onChange(of: userDidTapSend) { wasShowingSend, isShowingSend in
                    guard wasShowingSend, !isShowingSend,
                          !newMainViewModel.bwTransaction.txIDString.isEmpty else { return }
                    newMainViewModel.bwTransaction.txIDString = ""
                    delay(2.0) {
                        requestReview()
                        ReviewAnalytics.logRequest(from: .sendCompleted)
                    }
                }
                .translucentSheet(isPresented: $userDidTapBuyReceive,
                                  background: .ultraThinMaterial,
                                  showsDragIndicator: true) {
                    BuyReceiveView(viewModel: newReceiveViewModel,
                                   isModalMode: true)
                }
                .translucentSheet(isPresented: $userDidTapShare,
                                  height: .fraction(0.75),
                                  background: .ultraThinMaterial,
                                  showsDragIndicator: true) {
                    ShareView()
                }
                .translucentSheet(isPresented: $newMainViewModel.shouldShowBuyReceive,
                                  background: .ultraThinMaterial,
                                  showsDragIndicator: true) {
                    BuyReceiveView(viewModel: newReceiveViewModel,
                                   isModalMode: true)
                }
                .sheet(isPresented: $newMainViewModel.shouldShowSocials) {
                    WebView(url: socialsURL, scrollToSignup: .constant(false))
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                        .cornerRadius(8.0)
                        .padding(.top, 12.0)
                        .padding(8.0)
                }
                .sheet(isPresented: $newMainViewModel.shouldShowShop) {
                    WebView(
                        url: updateWidgetTheme(url: shopViewModel.widgetURL),
                        scrollToSignup: .constant(false)
                    )
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .cornerRadius(8.0)
                    .padding(.top, 12.0)
                    .padding(8.0)
                }
                .sheet(isPresented: $shouldShowExportSheet) {
                    ExportTransactionsModalView(userPrefersDarkTheme: userPrefersDarkTheme,
                                                data: exportTransactionData())
                        .cornerRadius(bentoCornerRadius)
                        .presentationDetents([.medium])
                        .presentationBackground(BrainwalletColor
                            .modalBackground(userPrefersDarkTheme: userPrefersDarkTheme))
                        .presentationDragIndicator(.visible)
                }
                .sheet(isPresented: $shouldShowShopTrustedNodeSheet) {
                    TrustedNodeProductsModalView(userPrefersDarkTheme: userPrefersDarkTheme) { didPurchase in
                        Task(priority: .userInitiated) {
                            if didPurchase {
                                UserDefaults.userTrustedNodePurchased = didPurchase
                                shouldShowShopTrustedNodeSheet = false
                                delay(0.1) {
                                    shouldShowShopTrustedNodeIPSheet = true
                                }
                            }
                        }
                    }
                    .padding(.bottom, 4)
                    .presentationDetents([.medium])
                    .presentationBackground(BrainwalletColor
                        .modalBackground(userPrefersDarkTheme: userPrefersDarkTheme))
                    .presentationDragIndicator(.visible)
                }
                .sheet(isPresented: $shouldShowShopTrustedNodeIPSheet) {
                    SetTrustedNodeIPModalView(shouldPresent: $shouldShowShopTrustedNodeIPSheet,
                                              userPrefersDarkTheme: userPrefersDarkTheme)
                        .padding(.bottom, 4)
                        .presentationDetents([.medium])
                        .presentationBackground(BrainwalletColor
                            .modalBackground(userPrefersDarkTheme: userPrefersDarkTheme))
                        .presentationDragIndicator(.visible)
                }
                .translucentSheet(isPresented: $newMainViewModel.shouldShowGameSDK,
                                  background: .ultraThinMaterial) {
                    if !gameHubViewModel.userEmojisAreSet {
                        EmojiSetPagerView(gameHubViewModel: gameHubViewModel,
                                          viewModel: newMainViewModel)
                    } else {
                        let emojiCount = newMainViewModel.walletManager?.emojiStringCount() ?? 0

                        // The sheet only opens for 3 emojis, every other count launches the game on tap
                        switch emojiCount {
                        case 3:
                            SetSixthEmojiView(gameHubViewModel: gameHubViewModel,
                                              viewModel: newMainViewModel)
                        default:
                            EmptyView()
                        }
                    }
                }
                .onChange(of: gameHubViewModel.didJustCompleteEmojiSetup) { _, newValue in
                    guard newValue else { return }
                    launchGame()
                    gameHubViewModel.didJustCompleteEmojiSetup = false
                }
                .alert(isPresented: $shouldShowPromptAlert) {
                    Alert(title: Text(currentPrompt.title),
                          message: Text(currentPrompt.body),
                          dismissButton: .default(Text(String(localized: "Ok")),
                                                  action: { shouldShowPromptAlert = false }))
                }
                .alert(String(localized: "Update available"),
                       isPresented: $newMainViewModel.shouldEncourageUpgrade) {
                    Button(String(localized: "Update")) {
                        if let url = URL(string: BrainwalletAppStore.appLink) {
                            UIApplication.shared.open(url)
                        }
                    }
                    Button(String(localized: "Later"), role: .cancel) {}
                } message: {
                    Text(String(localized: "A new version of Brainwallet is in the App Store."))
                }
                .toast(isPresenting: $shouldCustomToast) {
                    AlertToast(type: .regular, title: pasteXMessage)
                }
            }
        }
    }
}

extension NewMainView {
    private var buyTabLabel: String {
        Self.buyTabLabel(remoteValue: RemoteConfigHelper.sharedInstance
            .getString(key: RemoteConfigKeys.keyBuyTabLabel.rawValue))
    }
    private var historyIconName: String {
        shouldShowTransactionDetail ? "house" : "clock.arrow.trianglehead.2.counterclockwise.rotate.90"
    }

    /// One bottom bar item: icon over label, filling an equal share of the bar's width.
    private func bottomBarItem(icon: Image, title: LocalizedStringKey, isDimmed: Bool = false) -> some View {
        let color = isDimmed ? BrainwalletColor.content.opacity(0.3) : BrainwalletColor.content
        return VStack(spacing: 0) {
            icon
                .font(.system(size: bottomTabIconSize, weight: bottomTabIconWeight))
                .frame(width: bottomTabIconSize, height: bottomTabIconSize)
                .foregroundColor(color)
                .padding(3)

            Text(title)
                .modifier(BWIPSRegularStatic(size: bottomTabFont))
                .foregroundStyle(color)
                .lineLimit(1)
                .minimumScaleFactor(0.8)
                .contentTransition(.opacity)
        }
        .frame(maxWidth: .infinity)
        .contentShape(Rectangle())
    }

    // No emojis: pick the first 3. With 3 set, emojis 4 - 6 wait until 2 games are played
    private func saveEmojisOrLaunchGame() {
        let emojiCount = newMainViewModel.walletManager?.emojiStringCount() ?? 0
        let needsFirstEmojis = !gameHubViewModel.userEmojisAreSet
        let needsNextEmojis = emojiCount == 3 && UserDefaults.gameScores.count >= 2

        if needsFirstEmojis || needsNextEmojis {
            newMainViewModel.shouldShowGameSDK.toggle()
        } else {
            launchGame()
        }
    }

    private func launchGame() {
        let address = newReceiveViewModel.newReceiveAddress
        DispatchQueue.userInitQueue.async {
            appDelegate.applicationController.shouldShowGameSDK(address: address)
        }
    }

    private func updateWidgetTheme(url: URL) -> URL {
        let theme = userPrefersDarkTheme ? "dark" : "light"

        guard var components = URLComponents(url: url, resolvingAgainstBaseURL: false) else {
            return url
        }

        var queryItems = components.queryItems ?? []
        if let index = queryItems.firstIndex(where: { $0.name == "theme" }) {
            queryItems[index] = URLQueryItem(name: "theme", value: theme)
        } else {
            queryItems.append(URLQueryItem(name: "theme", value: theme))
        }
        components.queryItems = queryItems
        return components.url ?? url
    }

    /// The wallet's transactions in the form the export sheet takes
    private func exportTransactionData() -> [[AnyHashable: Any]] {
        let exportViewModel = ExportViewModel()
        exportViewModel.transactions = newMainViewModel.transactions ?? []
        return exportViewModel.transactionData
    }

    /// "Receive", translated, when it is blank.
    static func buyTabLabel(remoteValue: String, bundle: Bundle = .main) -> String {
        let trimmed = remoteValue.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return String(localized: "Receive", bundle: bundle) }
        return bundle.localizedString(forKey: trimmed, value: trimmed, table: nil)
    }
}
