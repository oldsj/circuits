# The iPhone app

This folder comes from the template, and updates change it. The app's project, targets, permissions and code are its own, in
`ios/` unless `iphone.env` says otherwise. No update touches them.

You need a Mac with Xcode, and [XcodeGen](https://github.com/yonaskolb/XcodeGen): `brew install xcodegen`.

```sh
.template/ios/check-start.sh                 # builds the app, starts it in a simulator, and shuts that down
.template/ios/pictures.sh                    # pictures on a small and a large iPhone, and the iPhone Duo closed and open
xcodegen generate --spec ios/project.yml     # makes the project for Xcode. Again after each change to project.yml
```

**Before you design or change a screen,** read [design.md](design.md): Apple's rules as a short checklist, above all for the
iPhone Duo.

CI is this app's own.

## Put it on your own iPhone or iPad

1. Copy `ios/Config/Local.xcconfig.example` to `ios/Config/Local.xcconfig`, and fill in your team and a bundle ID of your
   own. Git ignores that file.
2. In Xcode's settings, sign in with your Apple account.
3. With the device plugged into this Mac: `DEVICE="<its name>" .template/ios/device.sh install`. Nobody has tried this one on a real
   device yet.

With the device plugged into another Mac that has Xcode, step 3 is this, and it has worked on a real phone. `HOST` is what ssh calls the Mac with the repository.

1. On the other Mac. It sends the device's identifier to `HOST`, and shows it to nobody:

   ```sh
   ssh HOST cat path/to/.template/ios/other-mac.sh | sh -s check HOST
   ```

2. If your team doesn't have the device yet, add it in your Apple account, under Devices.
3. On `HOST`: `.template/ios/device.sh sign`. It says where the signed app is, which is `APP` below.
4. On the other Mac:

   ```sh
   ssh HOST cat path/to/.template/ios/other-mac.sh | sh -s install HOST APP
   ```

The first time, somebody has to be at the screen of the Mac that signs, unlocked, to let `codesign` use the key.

`device.sh archive` builds and checks what TestFlight would get, and sends nothing. Each app and extension in it carries the
entitlements of its own target, because Apple's signing reads them from there.

## Release it to TestFlight

**Unproven:** no app has been installed this way yet.

The bundle ID and the app must exist at Apple first. The owner makes them, once, and an App Store Connect API key with Admin
access. Every release needs the owner's yes.

- **From a Mac,** with what is on `main`: `.template/ios/device.sh testflight`. The key, `AuthKey_<ID>.p8`, goes in
  `~/.appstoreconnect/private_keys` (mode 600, the folder 700), and its two IDs in `~/.config/app-store-connect.env`:
  `ASC_KEY_ID=` and `ASC_ISSUER_ID=`. The script prints none of them.

**Once on each phone:** TestFlight > the app > Automatic Updates. Then new builds install by themselves.

**With a Watch app:** install the iPhone app first, then the Watch app from the iPhone app's page in TestFlight. Apple doesn't say
that updates reach the Watch by themselves, so look there after a release.

### When the app is too old

The app's first screen has `.asksForUpdate()`, from `AppUpdate/` here. At the start, and each time the app comes back to the
front, it reads `iphone.json` at `SERVER_URL`. When the app's build is lower than `oldest_build` there, one screen with an Update
button covers the app. It deletes nothing and signs nobody out. Without a clear answer the app goes on as normal, and so does a
development build, whose number isn't a time. The iPhone's part only: a Watch app needs its own way.

- **Turn it on:** `SERVER_URL` in `Config/App.xcconfig`. `UPDATE_URL` there is what the button opens.
- **Raise it** in the pull request that breaks older apps: `oldest_build` in `web/public/iphone.json` becomes the number of the
  first build that works with the change. So the app comes first: merge its part, release it, and merge the server's part when
  that build can be installed. A number that isn't a time, or lies in the future, counts as a typing mistake and does nothing.
- **`iphone.json` must open without a sign-in,** or the app never gets an answer.

### 90 days

A TestFlight build stops 90 days after its upload. From day 76 on the app shows a line with the days left and the same button.
Have a newer build in TestFlight by then, also when nothing has changed.

### An app that was there before this

Updates bring the files, and nothing changes until the app adds, by hand:

1. In `project.yml`, for the app's target: `../.template/ios/AppUpdate` in `sources`, and `INFOPLIST_FILE: App/Info.plist` if it
   has none. It needs iOS 18 or later.
2. In that `Info.plist`: `ServerURL` with `$(SERVER_URL)`, and `UpdateURL` with `$(UPDATE_URL)`.
3. In `Config/App.xcconfig`: `SERVER_URL =` and `UPDATE_URL =`. Two slashes start a comment there, so write
   `https:/$()/app.example.com` and `itms-beta:/$()/beta.itunes.apple.com/v1/app/<Apple's number for the app>`.
4. `.asksForUpdate()` on the first screen.
5. On the server, at `/iphone.json`: `{ "oldest_build": 0 }`.

## What the app decides

In its `project.yml`:

- **iPhone only, or iPad too:** `TARGETED_DEVICE_FAMILY`, `"1"` or `"1,2"`, the same in every target.
- **The lowest iOS version:** `deploymentTarget`.
- **What a target asks permission for:** a setting, such as `INFOPLIST_KEY_NSFaceIDUsageDescription: Unlocks your notes.`
- **A URL scheme, `UIBackgroundModes` and other lists:** in the target's `Info.plist`, which its setting `INFOPLIST_FILE` names.
  Xcode adds the rest.

In `Config/App.xcconfig`: the name, the version, the bundle ID and the group. Debug builds have `.dev` after their bundle ID,
so they are another app and can't open the real one's data.

`App/PrivacyInfo.xcprivacy` says that the app collects nothing, and uses nothing that Apple wants a reason for. Change it when
that changes: `UserDefaults` needs a reason.

## Add a target, such as a widget

1. Make a folder for it, `ios/Widget/`, with its code and two files:
   - `Widget.entitlements`, which starts without a capability:

     ```xml
     <?xml version="1.0" encoding="UTF-8"?>
     <plist version="1.0">
     <dict/>
     </plist>
     ```

   - `Info.plist`, which says what kind of extension it is:

     ```xml
     <?xml version="1.0" encoding="UTF-8"?>
     <plist version="1.0">
     <dict>
       <key>NSExtension</key>
       <dict>
         <key>NSExtensionPointIdentifier</key>
         <string>com.apple.widgetkit-extension</string>
       </dict>
     </dict>
     </plist>
     ```

2. Add it to `project.yml`, with a bundle ID below the app's:

   ```yaml
   targets:
     App:
       # what is there, and:
       dependencies:
         - target: Widget
     Widget:
       type: app-extension
       platform: iOS
       sources: [Widget]
       settings:
         base:
           TARGETED_DEVICE_FAMILY: "1"
           PRODUCT_BUNDLE_IDENTIFIER: $(APP_BUNDLE_ID).widget
           CODE_SIGN_ENTITLEMENTS: Widget/Widget.entitlements
           INFOPLIST_FILE: Widget/Info.plist
           INFOPLIST_KEY_CFBundleDisplayName: $(APP_DISPLAY_NAME)
   ```

The version, the team and the way of signing are the same for every target.

## A core in Rust

For rules that have to be right, or that the server or an Android app needs too. The [rules for agents](../agents.md) say when.
The template doesn't make one yet, so the app adds it: a Rust crate without screens or Apple's systems, joined to Swift with
[UniFFI](https://mozilla.github.io/uniffi-rs/), and a script that builds it, named in `BEFORE_BUILD` ([below](#settings)).

## Add a capability

None is on. It takes two steps, for each target that uses it:

1. **The owner, in their Apple account:** under Identifiers, choose the target's bundle ID and switch the capability on. The
   Debug app has a bundle ID of its own. No script does this.
2. **In the target's `.entitlements` file:** its key. For a group that the app shares with its extensions, the value is
   `$(APP_GROUP)`.

## Settings

An app that differs from the template's has a file `iphone.env` in the root of the repository, with a `NAME=value` on each
line:

| Name | Default | |
|---|---|---|
| `IOS_DIR` | `ios` | The folder with `project.yml` and `Config/` |
| `SCHEME` | the `name` in `project.yml` | What to build |
| `BEFORE_BUILD` | nothing | A script of the app's own that runs first, for example to build a core in Rust: `scripts/build-core.sh`. It gets the word `sim` or `device` |
| `INFO_KEYS` | nothing | Keys that `Info.plist` must have in an archive: `"NSBluetoothAlwaysUsageDescription NSFaceIDUsageDescription"` |
| `SIMULATOR` | `iPhone` | How the name of `check-start.sh`'s simulator starts, such as `iPad` |
| `SMALL_IPHONE`, `LARGE_IPHONE` | the newest "e" and "Pro Max" | The iPhones for `pictures.sh`: `"iPhone SE (3rd generation)"` |
| `PICTURE_ARGS` | nothing | What the app gets at its start for `pictures.sh`, for example to open another screen: `"-screen settings"` |

The scripts build in `build/`. Git should ignore that, `*.xcodeproj` and `Local.xcconfig`.
