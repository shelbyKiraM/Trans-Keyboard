# Trans 🏳️‍⚧️ Keyboard

A custom keyboard for iPhone, with an app to change its settings.

This is a personal project. It is not on the App Store.

## What it does

- Glide typing: slide your finger across the letters to type a word.
- Suggestions and autocorrect, like Gboard. The keyboard learns your words.
- Emoji suggestions and an emoji page.
- Text styles, such as 𝚆𝚛𝚒𝚝𝚎𝚛 and 𝔊𝔬𝔱𝔥𝔦𝔠.
- A developer mode for code.
- A tools page, a number pad and side panels in landscape.
- Liquid Glass keys or flat keys. You can change the colors and fonts.

## Parts

| Folder | What it is |
|---|---|
| `Trans 🏳️‍⚧️ Keyboard/` | The keyboard extension |
| `Trans 🏳️‍⚧️ Keyboard App/` | The app. It holds the settings. |
| `Trans 🏳️‍⚧️ Share/` | A share sheet item. It sends text to a chat. |
| `Flux Sprocket Stickers/` | A sticker pack |

## Build

You need Xcode and an iPhone.

1. Open `Trans 🏳️‍⚧️ Keyboard.xcodeproj` in Xcode.
2. Select the scheme `Trans 🏳️‍⚧️ Keyboard App`.
3. Set the build configuration to Release. Glide typing is too slow in Debug.
4. Run the app on your iPhone.

### Use your own IDs

The project uses the bundle ID `com.testproject.UnwatchedUITests` and the App Group `group.com.testproject.UnwatchedUITests`. Xcode cannot sign these IDs for your Apple account. Change them to your own IDs before you build.

1. In Xcode, select each target. Open Signing & Capabilities.
2. Set Team to your team.
3. In the Bundle Identifier field, change the prefix `com.testproject.UnwatchedUITests` to your own prefix. Keep the end of each ID:

	| Target | Bundle ID |
	|---|---|
	| `Trans 🏳️‍⚧️ Keyboard App` | `<your prefix>` |
	| `Trans 🏳️‍⚧️ Keyboard` | `<your prefix>.keyboard` |
	| `Trans 🏳️‍⚧️ Share` | `<your prefix>.share` |
	| `Flux Sprocket Stickers` | `<your prefix>.stickers` |

4. In the App Groups list, use one group for the app, the keyboard and the share target: `group.<your prefix>`. The group name goes in these 3 files:
	- `MyApp.entitlements`
	- `Trans 🏳️‍⚧️ Keyboard.entitlements`
	- `Trans 🏳️‍⚧️ Share.entitlements`
5. Put the same group name in `appGroup` in `Trans 🏳️‍⚧️ Keyboard/SharedSettings.swift`.

If the group names are not all the same, the keyboard cannot read the settings from the app.

## Turn on the keyboard

1. On the iPhone, open Settings › General › Keyboard › Keyboards.
2. Tap Add New Keyboard. Then tap Trans 🏳️‍⚧️.
3. Tap Trans 🏳️‍⚧️ again. Turn on Allow Full Access.

Some features need Full Access, such as saving the words the keyboard learns.

## Notes

`NOTES.md` tells how the keyboard works and why. Read its Contents table first.

## License

The code is under the Mozilla Public License 2.0. Read `LICENSE`.

These parts are not under the MPL. They keep their own terms:

- The Source Code Pro fonts (`SourceCodePro*.ttf`) use the SIL Open Font License 1.1. Read `Trans 🏳️‍⚧️ Keyboard/OFL.txt`.
- `emoji.txt` comes from Unicode's `emoji-test.txt`. It uses the Unicode License.
- `words.txt` comes from [hermitdave/FrequencyWords](https://github.com/hermitdave/FrequencyWords) (OpenSubtitles 2018). It uses CC BY-SA 4.0.
- `bigrams.txt` comes from Peter Norvig's [`count_2w.txt`](https://norvig.com/ngrams/). Its source states no license.
- The Flux Sprocket stickers show Flux Sprocket, Shelby's original character. Vincent drew them and holds the copyright. All rights reserved. Do not reuse them.
- Some other stickers in the pack are memes and fan art by other people. They are not under the MPL.
