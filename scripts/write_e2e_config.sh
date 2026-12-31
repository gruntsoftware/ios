#!/bin/bash
# Writes made-up versions of the private config files, enough to build the app and run the
# end-to-end tests, which use no live services. Files that already exist are left alone.
set -euo pipefail
cd "$(dirname "$0")/.."
resources=brainwallet/PreLaunchResources

write_plist() {
  local path="$resources/$1"
  if [ -e "$path" ]; then echo "kept $path"; return; fi
  { echo '<?xml version="1.0" encoding="UTF-8"?><plist version="1.0"><dict>'; cat; echo '</dict></plist>'; } > "$path"
  plutil -lint -s "$path"
  echo "wrote $path"
}

# The app does not read this one in end-to-end tests
write_plist GoogleService-Info.plist </dev/null

write_plist remote-config-defaults.plist </dev/null

# The address encodes twenty 0xE2 bytes, so nobody holds a key for it
write_plist service-data.plist <<'PLIST'
<key>wallet-ops</key><array><string>ltc1qut3w9chzut3w9chzut3w9chzut3w9chzpkxnxh</string></array>
<key>start-date</key><string>2026-01-01</string>
<key>agent-base64-pubkey</key><string></string>
PLIST

# Without a key this writes a placeholder, and AppsFlyer stays off
env -u AF_DEV_KEY Private/general-purpose/scripts/write-af-config.sh
