# Brainwallet iOS v3.12.1

Release candidate, cut from `develop` at `622e56f` (#279) plus a version bump, on `release/v3.12.1`. The project's build number is 2602403; the App Store build will be filled in once it's chosen.

## Highlights

### Share tab (new)
- The center item of the bottom bar is now **Share**. It opens a sheet at 75% of the screen height with an editable invite message and three actions: **Copy**, **Messages** and **WhatsApp**. WhatsApp only shows when it's installed (`whatsapp` is added to `LSApplicationQueriesSchemes`). This is a port of gruntsoftware/android#354 (#279).
- The message comes from the `share_message_content` Remote Config key (same key as Android). If it's blank, the app uses a built-in message with the download link, translated into all supported languages.
- The bottom bar is now a custom bar of five evenly spaced items, with Liquid Glass on iOS 26 and a material background on earlier versions. Buy uses a new custom `money.bag` symbol.
- New analytics events: `shared_messages`, `shared_whatsapp`.

## Fixes
- **Transaction row crash** (Crashlytics `21eb1228`, 3.12.0): a row could read a transaction the core had already freed or replaced. `Transaction` is now a struct that copies everything it needs from the core when it's built, and the list is built from copies of the core's transactions (#274, #275, #276).
- **Microphone permission crash** (Crashlytics `5ac8785e`, 3.11.1): a web page asking for the microphone crashed the app because `NSMicrophoneUsageDescription` was missing. The key is added, and web views now refuse microphone requests (#278).
- **Sync hanging after a filter mode switch:** switching between Compact and Bloom while syncing could leave the progress bar stuck. Core at `31cca6e` fixes `BRPeerManagerDisconnect()` hanging when it follows a connect (core #48) and a stack overflow when a block connects a long orphan chain (core #47) (#271).
- **Send progress dots:** each dot and its check now fill at their own step instead of one step late (#277).

## Other changes
- Remote Config key enum cases renamed to camelCase; SwiftFormat run on the files #279 touched.
- CI: the CircleCI unit tests run (#272, #273).
- Version 3.12.1, build 2602403.

## Not yet checked on a device
- The Share sheet's corners and the new bottom bar on iOS 26 and on an earlier iOS.
- Messages and WhatsApp sharing on a device with both installed.

## Known CI issue
- `testShareMessageKeyMatchesAndroidAndTheDefaults` fails in CI because the `REMOTE_CONFIG_DEFAULTS` secret doesn't yet contain `share_message_content`. The plist is too large for CircleCI's 32,000-character limit on an environment variable as plain base64, so the secret needs to be stored gzip-compressed (with a matching change to `ci_post_clone.sh`) or the test loosened.

## App Store "What's New"
> • New center 'Share' tab to connect with the community
> • Minor layout updates

Promotional Text:
> Connect with your friends and family
> New "Share" tab makes connecting with the community easy.

Uploaded to App Store Connect for en-US and 22 other locales.

## Comparison basis
Changes are listed against `v3.12.0`, the last App Store release.

Full changelog: https://github.com/gruntsoftware/ios/compare/v3.12.0...v3.12.1
