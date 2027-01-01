# Rules for agents, in every app

The app's `AGENTS.md` adds its own, and wins where it says otherwise. This file comes from the
[template](README.md): a rule for every app is changed there.

## Always

- **Small first.** No new package, service or setting unless the feature needs it.
- **Sign-in, notifications, AI features, exporting data and TestFlight are built once for all apps.** Before building one, read
  "What every app shares" in the template's own README, and take what is there.
- **Logs hold no names, no addresses and nothing anybody wrote**, not even inside an error message.
- **Only the owner releases.** Don't run `wrangler login` or `wrangler deploy`, and never put a key in the repository.
- **Ask the owner** before the first release, anything that costs money, and anything that can lose data.

## Tests

Only the essentials, and fast: what guards data, sign-in, security, money or somebody's safety, plus one check that the app
builds and starts. Don't test screens, wording or simple code. After a build, the whole check stays under a minute.
Never drop or weaken a test that guards one of those.

## AI in the app

A page can't keep a key secret, so a feature with AI needs a server first.

## The iPhone app

- **Only the owner signs, installs or uploads.** Without the owner's yes for this release, don't run
  `.template/ios/device.sh` with `sign`, `install` or `testflight`.
  Never change anything in the owner's Apple account: capabilities are switched on there, by the owner.
- **A change on the server that breaks older apps** raises `oldest_build` in the same pull request:
  [how](ios/README.md#when-the-app-is-too-old).
- **Screens follow Apple's guidelines** on every iPhone, above all on the iPhone Duo, closed and open: the
  [checklist](ios/design.md). After changing a screen, run `.template/ios/pictures.sh` on a Mac, once, and look at every picture.
- **Never print or commit** the team, a device's identifier, a profile or a `Local.xcconfig`.
- **A new permission or capability** is the owner's decision: say what it is for.
- **Rust or Swift:** rules that have to be right, or that the server or an Android app needs too, go in a Rust core, joined to
  Swift with [UniFFI](https://mozilla.github.io/uniffi-rs/). Swift keeps the screens and Apple's own systems: Bluetooth,
  Health, widgets, notifications. An app that is mostly screens is Swift alone. Rewriting is fine when it's needed: say in a
  line what it gets us, and go.

## Before calling work done

1. The app's own checks, in its `AGENTS.md`. CI runs them on the pull request, so once is enough.
2. Use the change yourself: the app's verify skill, and [what holds for every app](verify.md).
3. Update the doc your change makes wrong, in the same pull request.
