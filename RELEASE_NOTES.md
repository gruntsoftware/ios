# Brainwallet iOS v3.11.1

Release candidate, cut from `develop` at `243f61c` on `release/v3.11.1`. The build number will be filled in once the App Store build is chosen (the latest TestFlight build synced to `develop` is 2602380).

## Highlights

### Fresher Litecoin peers
- Core's built-in peer list is refreshed to 26 nodes that passed a bloom filter check on mainnet; only 16 of the old 108 still worked as SPV peers. Peers that reject bloom filters or aren't synced aren't picked again (#230, gruntsoftware/core#29).
- Before every `connect()`, the app fetches `api.grunt.ltd/v1/litecoin/nodes` and passes its peers to core's `BRPeerManagerSetApiPeers`, with the built-in list kept as backup (#231). The new `ApiPeersRepository` caches peers for 6 hours, times out after 8 seconds, falls back to the stale cache, and waits 5 minutes after a failed request.
- Skipped for trusted-node users. Controlled by the `feature_selected_peers_enabled` Remote Config flag (same key as Android), on by default in code.
- `Modules/core` is now at the v10.5.0 release, `7523c2a` (#232).

### Confirmed sends
- A send only counts as done once a peer relays the transaction back, not as soon as a peer asks for it. A send no peer relays is removed from the wallet, so the next send can't build on its change (#225, gruntsoftware/core#28).
- The confirm screen shows "Sending…" with a spinner, and an alert for each failure, then brings the keypad back to retry.
- A failed or cancelled Face ID / Touch ID prompt falls back to the PIN already entered. A failed PIN signature or a missing peer manager now reports an error instead of failing silently.

### Shop bento pager (new)
- The Shop bento is now a pager with no page indicator. It moves through four pages on its own, and a swipe restarts the pause (#240):
  - **MoonPay**: animated MoonPay symbol; tapping opens Buy/Receive.
  - **Export Transactions**: opens the export sheet (CSV or PDF). Hidden when the wallet has no transactions.
  - **Trusted Node**: opens the Trusted Node purchase, or the IP setup if it's already purchased.
  - **Card Refill**: the previous Shop bento.
- New analytics events: `user_did_tap_moonpay_shop`, `user_did_tap_export_transactions_shop`, `user_did_tap_trusted_node_shop`.
- New strings translated into all supported languages.

## Fixes
- **Peer thread crash:** core no longer double-decrements `peerThreadCount` on disconnect, which could free memory a peer thread was still using (#218, Crashlytics `a82fa4956025d87609f0f8ba2e87a11d`).
- **Transaction rows after wipe and restore:** new transactions now show without relaunching the app. The old `kvStoreCoordinator` is cleared when the wallet manager is rebuilt (#233).
- **Remote Config:** no crash when Firebase isn't configured. The update listener was inverted and never applied live updates; it now does. `ShopBentoViewModel` uses the shared helper (#235).
- **Settings fiat:** the Fiat Currency row shows the saved currency instead of always USD (#223).

## UI changes
- The price pulses while a newly picked fiat price loads (#223).
- Every bento gap is now the same 7pt, and the nav bar and tab icons have their own sizes (#224).
- Balance bento height 105 → 120pt, game bento 120 → 115pt (#234, #239).
- Narrower Sync button; the Trusted Node button keeps its width (#217).
- Restore from seed copy and layout tidied, with translations (#238).

## Other changes
- Removed the unused BGTask identifier and `processing` background mode from `Info.plist` (#236).
- CI: TestFlight builds publish from `develop` daily, with every merged PR listed in What to Test; the build number syncs back to `develop` each day (#220, #221, #223, #227, #228).
- Version bumped to 3.11.1 (#222).

## App Store "What's New"
> - Faster, more reliable connections to the Litecoin network.
> - Sends now confirm with the network, with progress and clear errors.
> - A new Shop with MoonPay, transaction export and Trusted Node.
> - Crash fixes and other improvements.

## Comparison basis
Changes are listed against `v3.11.0` (`94c93ca`). #217 and #218 were merged after the v3.11.0 build was uploaded, so they ship in this release.

Full changelog: https://github.com/gruntsoftware/ios/compare/v3.11.0...release/v3.11.1
