#!/bin/sh
# Builds the app for the simulator, starts it there, and fails unless it's still running after a while. Signs nothing for
# a device and sends nothing. Takes the first simulator of the newest iOS whose name starts with SIMULATOR (README.md),
# and shuts it down at the end.
set -eu
cd "$(dirname "$0")/../.."
# shellcheck source=common.sh
. .template/ios/common.sh

none_running
build_for_simulator
simulator=$(xcrun simctl list devices available -j | jq -r --arg name "$SIMULATOR" '
  [.devices | to_entries[] | select(.key | test("SimRuntime\\.iOS-"))
    | (.key | [scan("[0-9]+") | tonumber]) as $version | .value[] | select(.name | startswith($name)) | {$version, udid}]
  | (map(.version) | max) as $newest | map(select(.version == $newest))[0].udid // ""')
[ -n "$simulator" ] || stop "There is no simulator whose name starts with $SIMULATOR."

trap shut_down EXIT
boot "$simulator"
xcrun simctl install "$simulator" "$app"
pid=$(xcrun simctl launch "$simulator" "$id" | sed 's/.*: //')
sleep 8
kill -0 "$pid" || stop "The app stopped by itself."
echo "The app started and is still running."
