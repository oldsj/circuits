# Circuits

An iPhone and iPad app for children to switch lights and motors on and off, and to program them with blocks.

It is being written to work with the Bluetooth controller in the Snap Circuits® coding kits. That controller's commands
aren't published, so they were recorded from a real one: [what is known](docs/protocol.md). An earlier version has been
used with a real controller. **The newest one, with a stronger Stop, hasn't been tried on one yet.** It also has a pretend
one on the screen.

- Five switches, a low/high level for the outputs that have one, and a Stop button that turns everything off.
- Programs made of blocks: on, off, level, wait, repeat and random.
- No accounts, no ads, no tracking. The app talks to the controller and to nothing else, unless a grown-up turns on
  [AI help](#ai-help). Backups of your device may include the programs.

**Two things to know about Stop.** In some circuits off is not silent: in project 17 of the kit, a sound plays until
D3 is on. And while the connection is lost, the app can't turn anything off. Use the green slide switch in the circuit.

## AI help

Off until a grown-up turns it on, with the device's Face ID, Touch ID or passcode. A child can then ask about the program
and the lights on the screen. The AI explains, asks back and gives a hint. It doesn't write the program and can't switch
anything. The app works fully without it.

- **Who answers:** Anthropic or OpenAI with your own key, or a server of your own that speaks like OpenAI's, such as
  Ollama. A pretend one shows how it feels, and sends nothing. Google isn't offered, because the
  [Gemini API's terms](https://aistudio.google.com/docs/terms) rule out apps that people under 18 are likely to use.
- **What is sent:** the question, the last few before it, the blocks, which one is playing, what is on, and whether the toy is
  connected. Not the program's name. The app keeps nothing once the talk is closed. A provider may keep questions for a
  while, under its own rules.
- **The key** is in that device's Keychain only, is sent only to its provider, and isn't shown again.
- **Checks in the app**, the same for every provider: personal details, danger, and a child who writes about being hurt aren't
  sent, and the child is told to go to a grown-up. Finished programs, links and personal questions in an answer aren't shown.
  There are at most 30 questions a day.

**These checks look for words, in English.** They catch what is obvious, not everything, and an AI can be wrong. Stay near.

[Anthropic](https://support.claude.com/en/articles/9307344-responsible-use-of-anthropic-s-models-guidelines-for-organizations-serving-minors)
and [OpenAI](https://developers.openai.com/api/docs/guides/safety-checks/under-18-api-guidance) have rules for apps that children
use. Read them before you turn this on, above all for children who aren't your own.

Snap Circuits® is a trademark of Elenco Electronics. Circuits is an independent project. It is not made, endorsed or
supported by Elenco, and contains none of Elenco's code, artwork, sounds or text.

## Build it

You need a Mac with Xcode 26 or later (27.1 for the fold of an iPhone Duo), [rustup](https://rustup.rs) and [XcodeGen](https://github.com/yonaskolb/XcodeGen).

```sh
make app     # builds the Rust core and the app, for the simulator
make check   # format, lint and tests of the Rust core
```

To open it in Xcode: `make project`, then `open ios/Circuits.xcodeproj`. Xcode doesn't build the Rust core, so run
`make project` again after changing it, and after `make app`, which builds the core for the simulator only.

To run it on your own iPhone or iPad, copy `ios/Config/Local.xcconfig.example` to `ios/Config/Local.xcconfig` and fill
in your team and a bundle ID of your own. Then see [Put it on your own iPhone or iPad](.template/ios/README.md), which also
works with the device plugged into another Mac.

## License

Source available under the [Business Source License 1.1](LICENSE). You may use, change and share it, and install it for
your own household, family, school or organization. You may not offer it to others as a hosted or managed service.
You may not publish it, a changed version or a substantial part of it in an app store, free or paid.
Each version becomes available under the Apache License 2.0 four years after it is published.
