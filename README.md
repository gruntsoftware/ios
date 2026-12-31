# Brainwallet: iOS

**Brainwallet** is a free, open-source, self-custodial [Litecoin](https://litecoin.org) wallet for iOS. Your seed phrase and keys stay on your device — Brainwallet never has custody of your funds.

Tired of watching charts? Take a break with the free mini-games in the Bento Game Hub.

[![Release](https://img.shields.io/github/v/release/gruntsoftware/ios?style=plastic)](https://github.com/gruntsoftware/ios/releases)
[![License: MIT](https://img.shields.io/badge/License-MIT-yellow.svg)](LICENSE)

## App Store

[![Download on the App Store](images/app-store-badge.svg)](https://apps.apple.com/us/app/brainwallet/id6444157498)

## Important Links & Download
- **Android Repo**: [gruntsoftware/android](https://github.com/gruntsoftware/android)
- **Website**: [brainwallet.co](https://brainwallet.co)
- **Support**: [brainwallet.co/support.html](https://brainwallet.co/support.html)

## Why Brainwallet?

**Standalone, not a client of our servers.** Brainwallet connects directly to the Litecoin peer-to-peer network using SPV (simplified payment verification), via the vendored `breadwallet-core` C library (`Modules/core`) — the same wallet-core lineage as the Android app. Checking balances and broadcasting transactions doesn't depend on any Brainwallet-run backend.

**Deterministic recovery.** Brainwallet is a [BIP32](https://github.com/bitcoin/bips/blob/master/bip-0032.mediawiki) hierarchical-deterministic wallet (`BRBIP32Sequence.c`) — one seed phrase (paper key) recovers your full balance and transaction history on any device, forever.

**Keys stay in the iOS Keychain.** Private keys are stored via iOS Keychain Services as device-only, non-synced items (`kSecAttrAccessibleWhenUnlockedThisDeviceOnly`/`AfterFirstUnlockThisDeviceOnly` in `WalletManager+Auth.swift`), not in Brainwallet's infrastructure — we never have custody of your funds and no backend path to recover them for you.

**Built on open standards**, not a proprietary protocol:
- SPV for fast sync without running a full node
- [BIP32](https://github.com/bitcoin/bips/blob/master/bip-0032.mediawiki) deterministic wallets
- [BIP38](https://github.com/bitcoin/bips/blob/master/bip-0038.mediawiki) import of password-protected paper wallets (`BRBIP38Key.c`)
- [BIP70](https://github.com/bitcoin/bips/blob/master/bip-0070.mediawiki) payment protocol support (`BRPaymentProtocol.c`)

## Features

- Self-custodial Litecoin wallet — your seed phrase never leaves your device
- Send/receive LTC with real-time fee estimation and fiat conversion
- Mini-games (Bento Game Hub) to help you memorize your seed phrase
- PIN app lock
- Buy/sell LTC and gift cards via in-app widgets
- SwiftUI-based Bento UI hosted in a lightweight UIKit shell, with legacy UIKit screens still being migrated

## Release Notes

### v3.12.2
- **PIN lockout**: three different wrong PINs lock the wallet for a minute, and longer after each further wrong PIN. The lock screen shows when it ends, and the wallet is never wiped.
- The Buy tab's label can be set from Remote Config and is translated, with "Receive" as the default.
- The Share sheet's WhatsApp button shows the WhatsApp logo.

### v3.12.1
- **Share tab**: the center of the bottom bar is now Share, to invite friends by Messages, WhatsApp or a copied message. The bottom bar is redrawn with five evenly spaced items.
- Fixed a crash when drawing a transaction row, and a crash when a web page asked for the microphone.
- Fixed sync hanging after switching the filter mode while syncing; core updated to 31cca6e.
- The send progress dots fill at the right step.

### v3.12.0
- **Compact filter sync**: the wallet syncs with BIP157/158 compact block filters, matched against your addresses on the device, so peers don't learn your addresses. Restores are faster and use far less CPU, and once synced the app keeps 3 peers instead of 8.
- **Filter mode switch**: Settings > Litecoin lets you choose Compact (the default) or Bloom, the legacy mode. The sync bar shows which one is in use.
- **Full sync keeps its progress**: relaunching during a full blockchain sync now resumes it, instead of showing it as complete.
- **Update notice**: the app tells you when a newer version is in the App Store, with a button to open it.
- **Lighter on memory**: oversized images are resized to the size they're shown at (the send tutorial artwork went from 84 MB to 3.6 MB in memory), and formatters, QR code rendering and transaction lookups are shared or cached.
- Bitrefill shop messages are checked by the private library's `BitrefillHandler`, and AppsFlyer now starts its session reliably.
- Refreshed translations and core updated to 72f85a6.

### v3.11.1
- **Fresher Litecoin peers**: sync gets up-to-date peers from the Brainwallet nodes API, with a refreshed built-in peer list as backup.
- **Confirmed sends**: a send only counts as done once the network relays it back, with "Sending…" progress and a clear error if it fails.
- **Shop pager**: the Shop bento now rotates through MoonPay, Export Transactions, Trusted Node and Card Refill pages.
- **Crash fixes**: a native peer-thread crash on disconnect, and a Remote Config crash. Live Remote Config updates now apply.
- Transaction rows keep updating after a wallet wipe and restore in the same session.
- Settings shows your saved fiat currency, and the price pulses while it loads.
- Even bento spacing, polished tab icons, and a tidier Restore from seed screen.
- Refreshed translations and core updated to v10.5.0.

Full notes: [RELEASE_NOTES.md](RELEASE_NOTES.md)

## Auditing code

### Prerequisites
- Xcode (current stable), Swift 5.0
- This repo uses git submodules for the wallet core and other modules — clone with `git clone --recurse-submodules`, or run `git submodule update --init --recursive` after a normal clone

## Architecture

- **Language/UI**: Swift 5, SwiftUI as the primary UI hosted in a thin UIKit shell (`AppDelegate` + `UIHostingController` subclasses such as `NewMainHostingController`) — legacy UIKit view controllers are still being migrated
- **DI**: no framework — dependency injection is manual, via a Redux-like `Store` constructed once in `ApplicationController` and passed through initializers
- **Concurrency**: GCD-first (`DispatchQueue`), with lighter use of Combine and async/await
- **Wallet core**: native C library (`Modules/core`, `breadwallet-core`), the same lineage as the Android app's wallet core, built as the `BRCore` static library target
- **Modules**: `brainwallet` (main app target), `BRCore` (native wallet core), plus private submodules `Private/general-purpose` and `Private/bw-gdlib` (mini-games)

## Testing

Test targets are `BrainwalletUnitTests` and `BrainwalletUITests`. Run via Fastlane, e.g. `bundle exec fastlane run_unit_tests_iPhone16ProMax` (see `fastlane/Fastfile` for other lanes). CI runs on Xcode Cloud (`ci_scripts/`); i18n translation coverage is checked separately via a GitHub Actions workflow (`.github/workflows/i18n-coverage.yml`).

## Security

Found a security vulnerability? Please **do not** open a public issue — see [SECURITY.md](SECURITY.md) for how to report it privately.

## License

Brainwallet iOS is released under the [MIT License](LICENSE). The vendored wallet core (`Modules/core`) may carry its own license terms.

---

## Release Notes

For the full, up-to-date changelog see [GitHub Releases](https://github.com/gruntsoftware/ios/releases) and the [compare view](https://github.com/gruntsoftware/ios/compare). Highlights from recent versions:

---

### **v3.9.18**  [PR [#194](https://github.com/gruntsoftware/ios/pull/194)]
---
- Fixed the top Crashlytics crash in 3.9.17 — `NSInternalInconsistencyException: Tried to fetch selected row in component 0, but there are only 0 tables` — caused by a global `UIPickerView` background-clearing override that raced with SwiftUI's wheel picker setup during the unlock/onboarding transition; the override has been removed
- Reworked the Buy/Receive sheet (`BuyReceiveView`) to match the Android app's layout: explicit close button, full (non-truncated) receive address with a "Copy New Address" affordance, a currency picker that shows more surrounding rows, bordered preset-amount chips (min/10x/max/Custom) with inline custom entry, a unified "Buy LTC" button, and a translucent sheet background (#177)
- Fixed the remaining deprecated Security/Foundation API usage and a real infinite-recursion bug uncovered while auditing compiler warnings (#175)
- Fixed `user_did_complete_sync` analytics event never firing (#161)
- Fixed a Simulator launch crash, a flaky `LockScreenViewUITests` test, and a Crashlytics-reported `EXC_BAD_ACCESS` in `_peerThreadRoutine` (#153, #154, #155, #156)
- Added the missing translations (21 locales each) for `BUY / RECEIVE`, `COPY NEW ADDRESS`, and `POWERED BY MOONPAY`, which had been silently falling back to English for every non-English user
- Removed CircleCI entirely — Xcode Cloud is now the sole CI for this repo (#173)
- Updated `Private/bw-gdlib` submodule to v1.6.9 and `Modules/core` (#171, #176)
- Removed confirmed-unused code and resources across the repo — orphaned directories, 55 orphaned `.swift` files, dead Redux actions, unused SwiftUI view modifiers, and dead image/sound resources (328 files changed, 12,450 lines removed) (#157)

**Full Changelog**: https://github.com/gruntsoftware/ios/compare/v3.9.15...v3.9.18

---

### **v3.9.15**  [PR [#151](https://github.com/gruntsoftware/ios/pull/151)]
---
- Fixed game-exit analytics events being silently dropped: `bw-gdlib` now wraps the exit payload as `{"exitData": ..., "events": [...]}`, and iOS decodes it (`GameExitPayload`) and forwards every collected event to Firebase Analytics instead of throwing/discarding it; Android's `AndroidLauncher` now forwards the same `jsonString` too
- Updated `Private/bw-gdlib` submodule to v1.6.4
- Removed redundant/duplicate Facebook & Analytics `logEvent` calls for the Game Hub and top-up-skip flows, including a duplicated `did_request_rating` event
- Removed duplicate/orphaned Legacy `BW_BRClasses` files no longer referenced by the Xcode project

**Full Changelog**: https://github.com/gruntsoftware/ios/compare/v3.9.13...v3.9.15

---

### **v3.9.11**  [PR [#127](https://github.com/gruntsoftware/ios/pull/127)]
---
Fixed a crash in the Game Hub introduced by v3.9.10's Fallinmoji launch:
- `GameHubBentoView`/`GameHubCarouselBentoView` refactored and stabilized
- Swapped the `BoldenVan` font for `LilitaOne`
- Minor fixes to `FallinMojiDemoView`/`WelcomMojiDemoView` and `CoreModeView`

**Full Changelog**: https://github.com/gruntsoftware/ios/compare/v3.9.10...v3.9.11

---

### **v3.9.10**  [PR [#124](https://github.com/gruntsoftware/ios/pull/124)]
---
**Fallinmoji** — the mini-game first added to the Android app now lands on iOS:
- New `Private/bw-gdlib` submodule wired in, with `GameContainerViewController`/`GameEmbedViewController`/`GameStructs` hosting the game inside the Game Hub Bento carousel
- New social sharing flow (`SocialPostHelper`, `SocialPostViewModel`)
- Large localization expansion (`Localizable.xcstrings`)

**Full Changelog**: https://github.com/gruntsoftware/ios/compare/v3.9.7...v3.9.10

---

### **v3.9.7**  [PR [#117](https://github.com/gruntsoftware/ios/pull/117)]
---
Continued the Shop Bento buy/sell-gift-card work started in v3.9.5:
- New `ShopCardsView`, `ShopImages`, `ShopStructs`; `ShopBentoViewModel` substantially refactored
- Replaced the old in-app `SignupWebView` with a `SafariServices`-based signup flow
- Added Indonesian localization scheme

**Full Changelog**: https://github.com/gruntsoftware/ios/compare/v3.9.5...v3.9.7

---

### **v3.9.5**  [PR [#111](https://github.com/gruntsoftware/ios/pull/111)]
---
- Added Shop Bento gift-card assets (Amazon, BitRefill, Visa) and a new `SignupAskView`
- Minor fixes to `ReadyView`, `RestoreView`, `ConfirmPasscodeView`, `SettingsView`

**Full Changelog**: https://github.com/gruntsoftware/ios/compare/v3.9.3...v3.9.5

---

### **v3.9.3**  [PR [#93](https://github.com/gruntsoftware/ios/pull/93)]
---
- **Test coverage**: two new suites adding 742+ assertions, covering emoji selection logic (`EmojiViewModel`, `EmojiTriplet`, `EmojiSection`) and fiat currency handling (`Currency`, `GlobalCurrency` across all 160 cases)
- **AI-assisted PR summaries**: new GitHub Actions workflow generating structured PR descriptions
- **CI/CD cleanup**: removed a problematic `ssh-add -D` step, simplified submodule init, refactored Xcode Cloud build scripts
- Localization updates across 16 languages; minor emoji/send-receive UI refinements

**Full Changelog**: https://github.com/gruntsoftware/ios/compare/v3.9.1...v3.9.3

---

### **v3.9.2**
---
Added the first Emoji Picker so that users are ready to set their first 3 emojis for gameplay.

#### Fixes and Changes:
- Minor layout changes
- Successfully enabled Xcode Cloud testing

---

### **v3.9.0 – v3.9.1**  [PR [#89](https://github.com/gruntsoftware/ios/pull/89)]
---
- Update README for improved description by @kcw-grunt in #78
- Beta Release [ 🚀 ] Merge Develop into Main by @kcw-grunt in #81

#### Fixes and Changes:
- Current fiat preference from Settings needs to be reset if set in the TickerBento
- Localizations are covered to 100%
- Mini game FALLINMOJI is present in the Welcome and Game Hub
- When setting the theme from the Settings and the Lock Screen and the Main screen is not consistently applied
- In general the fonts in the app are not consistent and need to be managed properly for consistency
- Mini game sounds set a nominal level
- Layout for iPhone 8 - iPhone 17 Pro Max is set for: Welcome Screen
- Support.brainwallet.co link is fixed

---

### **v3.6.0**
---
#### What's Changed
🚀[Release v3.5.0] Merge into Main by @kcw-grunt in #51
Full Changelog: v3.4.2...v3.6.0

#### Updates:
- using bundle exec fastlane single_unit_test_all
- downgrade firebase to 11.12.0
- polsih ci config
- 🦾 Chore/migrate ready onboarding
- Fix/login view crash
- 🧰 fix: Removed the thread blocking seen in the lock screen trx. loading
- Epic/settings migration (#50)
- Chore/refactor firebase analytics
- Chore/activate test coverage

---

### **v3.3.1**
---
- Added locale filter
- Made improvements to UI
- Fixes
