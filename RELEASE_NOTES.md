# Brainwallet iOS v3.12.2

Release candidate, cut from `develop` at `62e8ef3` (#283) plus a version bump, on `release/v3.12.2`. The project's build number is 2602439; the App Store build will be filled in once it's chosen.

v3.12.1 (#281) was rejected by the App Store and never released, so this version includes everything planned for it.

## New since v3.12.1

### PIN lockout
- Failed PIN attempts are counted again. The third different wrong PIN locks the wallet for 1 minute, then six times longer for each further failure, up to about 5.4 days from the eighth (#282).
- The correct PIN is refused while locked, and resets the count once the lockout ends. Repeated and wrong-length PINs aren't counted, and the wallet is never wiped.
- The lock screen shows when the lockout ends, translated into all supported languages.
- New analytics event: `lockout_alert`, logged each time a wrong PIN starts or extends a lockout.

### Tab label and WhatsApp logo
- The Buy tab's label comes from the `buy_tab_label` Remote Config key (bundled default: "Receive"). It's translated when the app has a translation for it, and a blank value shows the translated "Receive" (#282).
- The Share sheet's WhatsApp button shows WhatsApp's logo: green in light mode, black in dark mode (#283).

### Tests
- 16 end-to-end tests for the main wallet journeys, with a test mode compiled into Debug simulator builds only. Low-value unit tests removed: 184 remain (#282).
- A manually started CircleCI job for the end-to-end tests. It hasn't been run yet (#282).

## Carried over from v3.12.1

### Share tab (new)
- The center item of the bottom bar is now **Share**. It opens a sheet at 75% of the screen height with an editable invite message and three actions: **Copy**, **Messages** and **WhatsApp**. WhatsApp only shows when it's installed (`whatsapp` is added to `LSApplicationQueriesSchemes`). This is a port of gruntsoftware/android#354 (#279).
- The message comes from the `share_message_content` Remote Config key (same key as Android). If it's blank, the app uses a built-in message with the download link, translated into all supported languages.
- The bottom bar is now a custom bar of five evenly spaced items, with Liquid Glass on iOS 26 and a material background on earlier versions. Buy uses a new custom `money.bag` symbol.
- New analytics events: `shared_messages`, `shared_whatsapp`.

### Fixes
- **Transaction row crash** (Crashlytics `21eb1228`, 3.12.0): a row could read a transaction the core had already freed or replaced. `Transaction` is now a struct that copies everything it needs from the core when it's built, and the list is built from copies of the core's transactions (#274, #275, #276).
- **Microphone permission crash** (Crashlytics `5ac8785e`, 3.11.1): a web page asking for the microphone crashed the app because `NSMicrophoneUsageDescription` was missing. The key is added, and web views now refuse microphone requests (#278).
- **Sync hanging after a filter mode switch:** switching between Compact and Bloom while syncing could leave the progress bar stuck. Core at `31cca6e` fixes `BRPeerManagerDisconnect()` hanging when it follows a connect (core #48) and a stack overflow when a block connects a long orphan chain (core #47) (#271).
- **Send progress dots:** each dot and its check now fill at their own step instead of one step late (#277).

### Other changes
- Remote Config key enum cases renamed to camelCase; SwiftFormat run on the files #279 touched.
- CI: the CircleCI unit tests run (#272, #273).

## Known issues
- Send: Continue stays enabled after a valid address is edited into an invalid one.
- Send: Edit on the review screen opens the completed page.

## Not yet checked
- A full end-to-end test run on this version.
- On a device: the lockout message on a small iPhone, especially in German; the WhatsApp button and sharing in light and dark mode; the Share sheet's corners and the bottom bar on iOS 26 and on an earlier iOS.

## Known CI issue
- `testShareMessageKeyMatchesAndroidAndTheDefaults` fails in CI because the `REMOTE_CONFIG_DEFAULTS` secret doesn't yet contain `share_message_content`. The plist is too large for CircleCI's 32,000-character limit on an environment variable as plain base64, so the secret needs to be stored gzip-compressed (with a matching change to `ci_post_clone.sh`) or the test loosened.

## App Store "What's New"
Not written for 3.12.2 yet. The 3.12.1 text covers the Share tab only.

## Comparison basis
Changes are listed against `v3.12.0`, the last App Store release.

Full changelog: https://github.com/gruntsoftware/ios/compare/v3.12.0...release/v3.12.2
