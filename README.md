# Kezar Keyboard

A plain iOS keyboard that doesn't do stupid stuff.

- **You get the key you hit.** Every point belongs to the nearest drawn key. No hidden tap-target resizing.
- **Space never corrects spelling.** Spelling fixes are suggestions in the bar; tap one to use it.
- **Only formatting is automatic:** `dont` → `don't`, `i` → `I`, plus your own Text Replacements. Backspace right after puts your word back.
- **`:` emoji search**, Slack style: `:tac` shows 🌮, `:taco:` converts.
- **Frequent emoji** in the bar between words, ranked by how often and how recently you use them.
- No Full Access. Nothing leaves the phone.

## Build

Targets iPhone running iOS 18 or later. Needs Xcode and [XcodeGen](https://github.com/yonaskolb/XcodeGen).

```bash
brew install xcodegen
xcodegen
open KezarKeyboard.xcodeproj
```

Run the `KezarKeyboard` scheme, then turn the keyboard on in Settings (the app shows how).

For device builds, select your signing team for both targets. If you change the bundle IDs in `project.yml`, also update `SetupView.extensionID` and regenerate the project.

Run `bash scripts/test-ios.sh` after generation with an iPhone simulator installed. See [Testing](TESTING.md) for device checks and [Architecture](ARCHITECTURE.md) for the typing flow.

## Layout

```
App/        the home-screen app: setup steps and a test field
Keyboard/   the keyboard extension (UIKit)
Core/       plain logic shared with tests: layout and hit-testing, fixes, emoji search, frecency
Tests/      unit tests for Core
scripts/    build-emoji.mjs regenerates Keyboard/Resources/emoji.json
```

## Emoji data

`Keyboard/Resources/emoji.json` is built from [emojibase-data](https://github.com/milesj/emojibase) (MIT), with Slack and GitHub shortcodes:

```bash
npm pack emojibase-data@17.0.0 && tar xzf emojibase-data-17.0.0.tgz
node scripts/build-emoji.mjs package
```

## License

MIT
