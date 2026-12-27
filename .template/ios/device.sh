#!/bin/sh
# Builds the app for a real iPhone or iPad.
#   .template/ios/device.sh sign        build and sign for the team's registered devices, to install from another Mac
#                                       with .template/ios/other-mac.sh
#   .template/ios/device.sh install     build, sign and install on the device that is plugged in. Not tried on a real one yet
#   .template/ios/device.sh archive     build and check an unsigned archive. Sends nothing
#   .template/ios/device.sh testflight  UNPROVEN: the same, then let Apple sign it and upload it to TestFlight. No app has
#                                       been installed that way yet
# It doesn't start while the Mac is too busy.
#
# The team and the bundle ID come from Config/Local.xcconfig. `testflight` also needs an App Store Connect API
# key: AuthKey_<ID>.p8 in ~/.appstoreconnect/private_keys (or ASC_KEY_DIR), and its ASC_KEY_ID and ASC_ISSUER_ID in the
# environment or in the file ~/.config/app-store-connect.env (or ASC_ENV_FILE). It prints none of them. The bundle ID and
# the app must exist at Apple first. `install` and `sign` register the bundle ID with the team, and `install` the device
# too. Both need an Apple account in Xcode, and the first time someone at the screen, unlocked, to let codesign use the
# key: until then they wait.
#
# Only the owner of the Apple account runs `sign`, `install` and `testflight`, or says when to.
set -eu
cd "$(dirname "$0")/../.."
# The export copies with rsync, and Homebrew's breaks it.
PATH=/usr/bin:/bin:$PATH:/usr/sbin
export PATH
# shellcheck source=common.sh
. .template/ios/common.sh

action=${1:-}
case $action in archive | testflight | install | sign) ;; *) stop "usage: .template/ios/device.sh sign|install|archive|testflight (testflight is unproven)" ;; esac

# A busy Mac stops answering, also to whoever wants to stop the build.
[ "$(sysctl -n vm.loadavg | awk '{ print int($2) }')" -lt 60 ] || stop "This Mac is too busy: its load is 60 or more. Try again later."
[ "$(sysctl -n kern.memorystatus_level)" -ge 25 ] || stop "This Mac has too little free memory. Try again later."

# All that `testflight` needs, before a long build. The file with the two IDs is read as text, never run.
key_id='' issuer=''
if [ "$action" = testflight ]; then
  ids=${ASC_ENV_FILE:-$HOME/.config/app-store-connect.env}
  from_ids() { [ ! -f "$ids" ] || sed -n "s/^\(export \)\{0,1\}$1=//p" "$ids" | head -1 | tr -d "\"' \r"; }
  key_id=${ASC_KEY_ID:-$(from_ids ASC_KEY_ID)}
  issuer=${ASC_ISSUER_ID:-$(from_ids ASC_ISSUER_ID)}
  case $key_id in "" | *[!A-Z0-9]*) stop "ASC_KEY_ID is missing or wrong." ;; esac
  case $issuer in "" | *[!0-9a-fA-F-]*) stop "ASC_ISSUER_ID is missing or wrong." ;; esac
  keys=${ASC_KEY_DIR:-$HOME/.appstoreconnect/private_keys}
  file=$keys/AuthKey_$key_id.p8
  [ -f "$file" ] || stop "The key file for ASC_KEY_ID isn't there."
  [ "$(stat -Lf %Lp "$file")" = 600 ] || stop "Others may be able to read the key file. Set its mode to 600."
  [ "$(stat -Lf %Lp "$keys")" = 700 ] || stop "Others may be able to open the key's folder. Set its mode to 700."
  [ -z "$(git status --porcelain)" ] || stop "There are uncommitted changes."
  git fetch --quiet origin main
  git merge-base --is-ancestor HEAD origin/main || stop "This commit isn't on main."
fi

generate device
read_settings Release
team=$(value DEVELOPMENT_TEAM)
id=$(value PRODUCT_BUNDLE_IDENTIFIER)
if [ "$action" != archive ]; then
  case $team in "" | TEAMID) stop "DEVELOPMENT_TEAM is missing in $IOS_DIR/Config/Local.xcconfig." ;; esac
  case $id in "" | com.example.* | org.example.*) stop "The bundle ID in $IOS_DIR/Config/Local.xcconfig is missing or still the example." ;; esac
fi

# Runs Xcode, and shows only its errors, without the key's IDs, the team, the bundle ID or an email address.
quietly() {
  "$@" >"$work/log" 2>&1 && return
  errors=$(grep -E 'error|ITMS|FAILED' "$work/log" | sort -u | sed -E -e "s/${key_id:-no key}/KEYID/g" \
    -e "s/${issuer:-no key}/ISSUERID/g" -e "s/${team:-no team}/TEAMID/g" \
    -e "s/$(printf '%s' "${id:-no id}" | sed 's/\./\\./g')/BUNDLEID/g" -e 's/[^ <>"]+@[^ <>"]+/EMAIL/g')
  echo "${errors:-Xcode gave no reason.}" >&2
  return 1
}

# The time in UTC, so that it always goes up.
build=$(date -u +%Y%m%d%H%M)

signed=build/Build/Products/Release-iphoneos/$product
if [ "$action" = install ]; then
  : "${DEVICE:?Set DEVICE to the name that xcrun devicectl list devices shows}"
  xcode Release -quiet build -destination "platform=iOS,name=$DEVICE" -allowProvisioningUpdates \
    -allowProvisioningDeviceRegistration CURRENT_PROJECT_VERSION="$build"
  xcrun devicectl device install app --device "$DEVICE" "$signed"
  exit
fi
if [ "$action" = sign ]; then
  rm -rf "$signed"
  xcode Release -quiet build -destination 'generic/platform=iOS' -allowProvisioningUpdates \
    CURRENT_PROJECT_VERSION="$build"
  codesign --verify --strict "$signed"
  # other-mac.sh leaves the identifier of the device here. Never print it, or what is in the profile.
  device=$HOME/.config/device-to-register
  if [ -f "$device" ]; then
    security cms -D -i "$signed/embedded.mobileprovision" 2>/dev/null | grep -qF "<string>$(cat "$device")</string>" ||
      stop "It's signed, but not for that device. Is the device registered with the team?"
  fi
  echo "ok    build $build of $id, signed, in $PWD/$signed"
  exit
fi

archive=build/$name.xcarchive
app=$archive/Products/Applications/$product
rm -rf "$archive"
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT
# Unsigned, because signing an archive needs a registered device. The export signs it for the App Store.
quietly xcode Release -quiet archive -destination 'generic/platform=iOS' -archivePath "$archive" \
  CURRENT_PROJECT_VERSION="$build" CODE_SIGN_STYLE=Manual CODE_SIGNING_ALLOWED=NO || stop "The build failed."
key() { plutil -extract "$1" raw "${2:-$app}/Info.plist" 2>/dev/null || true; }
[ "$(key CFBundleVersion)" = "$build" ] || stop "The build number is wrong."
# Apple refuses an extension whose version differs from its app's.
for extension in "$app"/PlugIns/*.appex; do
  [ -d "$extension" ] || continue
  for version in CFBundleVersion CFBundleShortVersionString; do
    [ "$(key "$version" "$extension")" = "$(key "$version")" ] || stop "$(basename "$extension") has another $version than the app."
  done
done
[ "$(key ITSAppUsesNonExemptEncryption)" = false ] || stop "The encryption question isn't answered."
for needed in $INFO_KEYS; do
  [ -n "$(key "$needed")" ] || stop "Info.plist lacks $needed."
done
plutil -p "$app/Info.plist" | grep -q AppIcon || stop "There is no icon."
[ -f "$app/PrivacyInfo.xcprivacy" ] || stop "There is no privacy manifest."

# The export reads each app's entitlements from its signature, and an unsigned archive has none. So sign with one that holds
# them and names nobody, from the inside out, because the outer signature covers the inner ones. The export replaces it.
xcodebuild -project "$IOS_DIR/$name.xcodeproj" -alltargets -configuration Release -showBuildSettings -json \
  CURRENT_PROJECT_VERSION="$build" 2>/dev/null | sed -n '/^\[/,$p' >"$work/targets.json"
find "$app" -depth \( -name '*.app' -o -name '*.appex' -o -name '*.framework' -o -name '*.dylib' \) >"$work/inside"
while IFS= read -r inner; do
  case $inner in
    *.framework | *.dylib) codesign --force --sign - "$inner"; continue ;;
  esac
  target=$(jq -c --arg id "$(key CFBundleIdentifier "$inner")" \
    '[.[].buildSettings | select(.PRODUCT_BUNDLE_IDENTIFIER == $id)][0] // empty' "$work/targets.json")
  [ -n "$target" ] || stop "No target of the project makes $(basename "$inner")."
  entitlements=$(printf '%s' "$target" | jq -r '.CODE_SIGN_ENTITLEMENTS // ""')
  if [ -z "$entitlements" ]; then
    codesign --force --sign - "$inner"
    continue
  fi
  # Xcode fills in build settings, such as $(APP_BUNDLE_ID) in a group's name, only when it signs.
  printf '%s' "$target" | jq -r --rawfile text "$IOS_DIR/$entitlements" --arg team "$team" '
    (. + {AppIdentifierPrefix: "\($team).", TeamIdentifierPrefix: "\($team)."}) as $settings
    | $text | gsub("\\$[({](?<key>[A-Za-z0-9_]+)[)}]"; $settings[.key] // "$(\(.key))")' >"$work/entitlements"
  # shellcheck disable=SC2016
  if grep -q '\$[({]' "$work/entitlements"; then stop "$entitlements holds a build setting that the project doesn't have."; fi
  plutil -lint -s "$work/entitlements"
  codesign --force --sign - --entitlements "$work/entitlements" --generate-entitlement-der "$inner"
done <"$work/inside"
codesign --verify --deep --strict "$app"
echo "ok    build $build in $archive"
[ "$action" = testflight ] || exit 0

plutil -create xml1 "$work/options.plist"
option() { plutil -insert "$1" "$2" "$3" "$work/options.plist"; }
option method -string app-store-connect
option destination -string upload
option signingStyle -string automatic
option teamID -string "$team"
# This build can never go to outside testers or the store.
option testFlightInternalTestingOnly -bool YES
option manageAppVersionAndBuildNumber -bool NO
quietly xcodebuild -quiet -exportArchive -archivePath "$archive" -exportPath "$work/export" \
  -exportOptionsPlist "$work/options.plist" -allowProvisioningUpdates -authenticationKeyPath "$file" \
  -authenticationKeyID "$key_id" -authenticationKeyIssuerID "$issuer" || stop "The upload failed."
echo "ok    uploaded build $build. Apple sends an email when it's ready."
echo "      It stops on $(date -j -u -v+90d -f %Y%m%d%H%M "$build" +%Y-%m-%d). Release a new one before that."
