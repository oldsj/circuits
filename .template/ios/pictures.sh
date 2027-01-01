#!/bin/sh
# Takes pictures of the app on a small iPhone, a large one, and the iPhone Duo closed and open, each in the normal text size
# and in the largest one, for you to look at. Puts them in build/pictures. What to look for: design.md.
# Starts one simulator at a time and shuts it down afterwards, also when it fails or you stop it. Signs and sends nothing.
set -eu
cd "$(dirname "$0")/../.."
# shellcheck source=common.sh
. .template/ios/common.sh

not_too_busy
none_running
build_for_simulator
pictures=build/pictures
rm -rf "$pictures" && mkdir -p "$pictures"
missing=''

# The newest iOS of this Xcode, and the iPhones it can be. The newest iPhone comes first.
runtime=$(xcrun simctl list runtimes available -j | jq '[.runtimes[] | select(.platform == "iOS")]
  | sort_by(.version | split(".") | map(tonumber)) | last // empty')
[ -n "$runtime" ] || stop "Xcode has no iOS simulator. Get one with: xcodebuild -downloadPlatform iOS"
kind() { # the name to look for, as a pattern
  printf '%s' "$runtime" | jq -r --arg name "$1" '[.supportedDeviceTypes[].name | select(test($name))][0] // ""'
}

# simctl can't fold, but a UI test can: Fold/. The app keeps running while it folds, so this also shows what survives.
fold() { # degrees: 0 is closed, 180 is open
  TEST_RUNNER_APP=$id TEST_RUNNER_DEGREES=$1 folder test-without-building -destination "id=$simulator" \
    -parallel-testing-enabled NO >build/Fold/log 2>&1 || {
    grep -E 'error:' build/Fold/log >&2 || true
    echo "The iPhone Duo didn't fold: build/Fold/log" >&2
    return 1
  }
}
folder() { xcodebuild -project build/Fold/Fold.xcodeproj -scheme Fold -derivedDataPath build/Fold/build -jobs 4 "$@"; }
duo=$(kind '^iPhone Duo$')
if [ -n "$duo" ]; then
  rm -rf build/Fold && cp -R .template/ios/Fold build/Fold
  PATH="$PATH:/opt/homebrew/bin" xcodegen generate --quiet --spec build/Fold/project.yml
  folder -quiet build-for-testing -destination 'generic/platform=iOS Simulator' ARCHS=arm64
fi

text='' made='' unfolded=''
clean_up() {
  trap '' INT TERM HUP
  if [ -n "$booted" ]; then
    [ -z "$unfolded" ] || fold 0 || echo "The iPhone Duo's simulator is still open." >&2
    [ -z "$text" ] || xcrun simctl ui "$booted" content_size "$text" || echo "The simulator's text size is still changed." >&2
  fi
  shut_down
  [ -z "$made" ] || xcrun simctl delete "$made" || true
  text='' made='' unfolded=''
  trap 'exit 130' INT TERM HUP
}
trap clean_up EXIT
trap 'exit 130' INT TERM HUP

# Starts the app on this iPhone. Uses the simulator that Xcode made for it, or makes one and deletes it afterwards.
start() { # the name of the iPhone
  # The last one can have made the Mac busy for a while, and somebody else may have started one in between.
  tries=0
  while one_running || too_busy; do
    tries=$((tries + 1))
    [ "$tries" -le 60 ] || { none_running && not_too_busy; }
    sleep 10
  done
  echo "$1"
  simulator=$(xcrun simctl list devices available -j | jq -r --argjson runtime "$runtime" --arg name "$1" \
    '[.devices[$runtime.identifier][]? | select(.name == $name)][0].udid // ""')
  if [ -z "$simulator" ]; then
    made=$(xcrun simctl create "$1" "$1" "$(printf '%s' "$runtime" | jq -r .identifier)")
    simulator=$made
  fi
  boot "$simulator" >/dev/null
  text=$(xcrun simctl ui "$simulator" content_size)
  xcrun simctl ui "$simulator" content_size large
  xcrun simctl install "$simulator" "$app"
}
launch() {
  # shellcheck disable=SC2086 # more than one word
  pid=$(xcrun simctl launch --terminate-running-process "$simulator" "$id" $PICTURE_ARGS | sed 's/.*: //')
  sleep 8
}
picture() { # the name of the picture, and the display if there is more than one
  sleep 3
  kill -0 "$pid" 2>/dev/null || stop "The app stopped by itself."
  xcrun simctl io "$simulator" screenshot ${2:+--display="$2"} "$pictures/$1.png" 2>/dev/null || stop "There is no picture of $1."
}
largest() { xcrun simctl ui "$simulator" content_size accessibility-extra-extra-extra-large; }

phone() { # small or large, the name of the iPhone
  start "$2"
  launch
  picture "$1-normal-text"
  largest
  picture "$1-largest-text"
  clean_up
}
for size in small large; do
  # The newest cheap one, and the newest Pro Max.
  if [ "$size" = small ]; then name=${SMALL_IPHONE:-$(kind '^iPhone [0-9]+e$')}; else name=${LARGE_IPHONE:-$(kind '^iPhone .*Pro Max$')}; fi
  if [ -n "$name" ] && [ "$(kind "^\\Q$name\\E$")" = "$name" ]; then phone "$size" "$name"; else missing="$missing, a $size iPhone${name:+ ($name)}"; fi
done

if [ -n "$duo" ]; then
  # Its displays are called primary, on the outside, and primary-1, on the inside. The one that isn't in use is black.
  start "iPhone Duo"
  launch
  fold 0
  picture duo-closed-normal-text primary
  unfolded=yes
  fold 180
  picture duo-open-normal-text primary-1
  largest
  picture duo-open-largest-text primary-1
  fold 0
  unfolded=''
  picture duo-closed-largest-text primary
  clean_up
else
  missing="$missing, the iPhone Duo (it needs Xcode 27.1 or later, with its iOS)"
fi

echo "Look at each picture in $PWD/$pictures"
[ -z "$missing" ] || stop "Not all of them: this Xcode has no simulator for ${missing#, }."
