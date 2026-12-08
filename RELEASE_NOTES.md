# Brainwallet iOS v3.12.0

Released from `main` at `9817296`, merged from `release/v3.12.0` (PR #269), cut from `develop` at `91ff0cf`. Tag: `v3.12.0`. The project's build number is 2602393; the App Store build will be filled in once it's chosen.

## Highlights

### Compact filter sync (new)
- The wallet now syncs with BIP157/158 compact block filters instead of BIP37 bloom filters. Each block's filter is downloaded and matched against the wallet's scripts on the device, so peers don't learn the wallet's addresses, only which blocks it fetches. Neither mode sees MWEB outputs (#257).
- Core moves from v10.5.0 (`7523c2a`) to `72f85a6`: v11.0.0's compact filter sync and reorg callback, a fix for a stack buffer overflow any peer could trigger with one block header (core #37), and the sync speed-ups below. `BWCompactBlockFilter.c`, `BWCompactFilterSync.c` and `BWFullBlock.c` are added to the app target.
- Compact filter peers come from `v1/litecoin/compact-filter-nodes` through `ApiPeersRepository`; bloom peers keep using `v1/litecoin/nodes`.
- Core sync speed-ups: only the download peer streams headers, so restore CPU dropped from about 555% to about 100% (core #43); header batches are hashed on every core and the next batch is requested early (core #44); once synced, the app keeps 3 peers and goes back to 8 for the next sync (core #46).
- Restore timings, same wallet, compact filter mode, from block 1,044,288 (14 Aug 2016) to the tip (#258):

  | Build | Device | Headers | Filters | Total |
  |---|---|---|---|---|
  | before core #43 | iPhone 13 Pro Max | | | stopped by hand at 42 min, 1.77M blocks short |
  | core #43 | iPhone 13 Pro Max | 28.9 min | 36.7 min | 65.6 min |
  | `72f85a6` + #254–#257 | iPhone 13 Pro Max | 26.4 min | 35.3 min | **61.7 min** |
  | `72f85a6` + #254–#257 | iPhone 17 Pro Max | 10.1 min | 16.9 min | **27.0 min** |

  Every run found the same wallet transactions and balance; one new transaction had arrived by the later runs.

### Filter mode switch (new)
- Settings > Blockchain: Litecoin has a **Filter mode** toggle: Compact (the default) or Bloom, the legacy mode for older devices. It's saved in `UserDefaults.usingCompactFilters` (#264).
- `BRPeerManager` applies the mode at launch and on every `connect()`, so a change takes effect straight away: core disconnects the peers the new mode doesn't use and connects new ones, and the API peers are chosen for the new mode. Switching to Bloom resumes from the last synced block.
- The sync bar shows the mode while syncing ("Syncing: Compact").
- New analytics event: `did_change_filter_mode`, with `is_compact_filter_mode`.

### Update notice (new)
- Three seconds after the main screen loads, the app checks Apple's public lookup API for a newer version, trying the user's storefront first, then the US one. If one is live, an **Update available** alert offers **Later** or **Update**, which opens the App Store page (#260).

## Fixes
- **Full sync progress after a relaunch:** core's rescan rewound the chain in memory only, so a relaunch mid-sync loaded the old tip and showed 100%. Starting a full sync now deletes the saved blocks and resets the progress start height, so a relaunch resumes from the last block core saved (every 2,016 blocks), and the progress bar measures from the rewound chain (#264).
- **AppsFlyer:** the private library starts AppsFlyer 7.x from its session-ready listener, so a session actually starts (#249). In Xcode Cloud, `AFConfig.plist` is written from the base64 `AF_CONFIG_PLIST` secret (#246).

## Performance
- **Images:** oversized assets are resized to the largest size they're drawn at. The send tutorial artwork went from 84 MB to 3.6 MB in memory, and the shop placeholder from 16 MB to 0.34 MB (#259).
- **Formatters:** number and date formatters are shared, and the currency symbol map is built once per iOS version and saved, about 11 MB less memory at idle (#254).
- **Transaction metadata:** a transaction's metadata is looked up once, even when it isn't found, which stops the SQLite page cache growing while the app is idle (#255).
- **QR codes:** one `CIContext` is reused for every QR code (#256).

## Other changes
- Bitrefill shop messages are forwarded with their origin to the private library's `BitrefillHandler`, which checks them; `Private/general-purpose` is at `7cce768` (#253).
- Version bumped to 3.12.0 (#248); refreshed translations (#266); comments trimmed (#258).
- CI:
  - The TestFlight build runs weekly on Mondays and skips when `develop` hasn't changed (#243, #244).
  - An Xcode Cloud usage guard disables the Xcode Cloud workflows and hands off to CircleCI near the plan's monthly limit (#250).
  - CircleCI unit tests can be started by hand (#252), through a manual Xcode Cloud / CircleCI switch (#262), or automatically after Xcode Cloud's PR unit tests finish (#265).

## Not yet checked on a device
- Relaunching partway through a full sync (should resume, not show 100%).
- Switching the filter mode while syncing.
- A restore timed in Bloom mode on this build, for comparison.

## App Store "What's New"
> - Major speed upgrade: Compact Filters
> - Full sync is now much faster
> - More private: Compact Filters are the new default and don't share your wallet addresses with network peers
> - Bloom Filters are still available in settings
> - Performance improvements
> - Minor fixes
>
> Try the new Compact Filter mode:
> - Go to Settings > Blockchain > Filter mode
> - Compact is now the default
> - Let us know how it goes

Uploaded to App Store Connect for en-US and 22 other locales.

## Comparison basis
Changes are listed against `v3.11.1` (`04810c9`), the last App Store release. For what changed from v3.11.0 to v3.11.1, see the v3.11.1 notes in the README.

Full changelog: https://github.com/gruntsoftware/ios/compare/v3.11.1...v3.12.0
