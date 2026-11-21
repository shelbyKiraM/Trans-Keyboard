# Project notes

What keyboard does, how built, why things are as they are. Read table of contents first, jump only to needed section.

## Contents

| Section | Read it when you need |
|---|---|
| [1. Overview](#1-overview) | What project is, who for |
| [2. Files](#2-files) | Which file owns what |
| [3. Build, install, debug](#3-build-install-debug) | Commands, device ID, logs |
| [4. Layout system](#4-layout-system) | Key frames, design space, layers, bottom row, side panels, numpad |
| [5. Field types](#5-field-types) | URL/email/number fields, return key titles |
| [6. Suggestion bar](#6-suggestion-bar) | Slots, bold pick, long words, dev bar, emoji, emoji page |
| [7. Typing logic](#7-typing-logic) | Glide, autocorrect, capitalization, learning, undo |
| [8. Settings and the app](#8-settings-and-the-app) | App Group, live reload, colors, learned-data JSON |
| [9. iOS quirks and fixes](#9-ios-quirks-and-fixes) | Dropped taps, height, layering, keyboards we never get |
| [10. Style and preferences](#10-style-and-preferences) | Code style, Gboard-like behavior, commit rules |
| [11. History](#11-history) | What added when |
| [12. Open items](#12-open-items) | Known gaps |

## 1. Overview

- Custom iOS keyboard extension "Trans 🏳️‍⚧️" + container app ("Trans 🏳️‍⚧️ Keyboard") for setup/settings.
- Personal project: only for Shelby's iPhone (iPhone 16 Pro Max, iOS 27.2). Not for release, so debug code stays (gated by app's Debug logging switch).
- Liquid Glass keys (or Flat style), glide typing, Gboard-style suggestions, developer mode for code, tools page, landscape side panels.

## 2. Files

Keyboard extension, `Trans 🏳️‍⚧️ Keyboard/`:

- `KeyboardLayout.swift`: every key frame. `KeySpec`, `KeyboardLayer` (letters, numbers, symbols, tools, numpad), `Tool`, `FieldKind`, `keys(for:showsGlobe:field:sidePanels:top:)`, `sidePanelKeys`, `numpadKeys`, `devKeys`, `domainEndings`, held-key alternates.
- `KeyboardViewController.swift` (~2300 lines). MARK sections: Keys (~462), Touches (~640), Actions (~953), Vocabulary (~1278), Glide typing (~1597), Space-bar cursor (~1868), Views (~2009: suggestion bar, popups, `AlternatesView`, `SizingInputView`).
- `SharedSettings.swift`: App Group defaults, `KeyboardTheme` (colors incl. accent), `LearnedData` (Codable JSON of learned state).
- `GlideDecoder.swift`: glide path → word candidates.
- `TouchModel.swift`: per-key tap aim (learned offsets).
- `NextWordPredictor.swift` + `bigrams.txt`: next-word predictions.
- `words.txt`: lexicon. `CodeWords.swift`: JS/DOM completions for developer mode.
- `EmojiWords.swift`: word → emoji map for emoji suggestions.
- `TextStyle.swift`: Unicode text styles (𝚆𝚛𝚒𝚝𝚎𝚛, 𝔊𝔬𝔱𝔥𝔦𝔠, Sᴍᴀʟʟ Cᴀᴘs, S̤̮m̤̮i̤̮l̤̮e̤̮…) and `plain(_:)` back.
- `EditHistory.swift`: keyboard's own undo/redo.
- `ScriptRunner.swift` + `format.js`: Format tool (JavaScriptCore runs user-editable script).

Container app, `Trans 🏳️‍⚧️ Keyboard App/`:

- `ContentView.swift`: all settings UI, Try it field, key colors, learned-data JSON editor, KeyAim picture.
- `Flux Sprocket Stickers/`: sticker pack extension target (`com.testproject.UnwatchedUITests.stickers`, product type messages-sticker-pack), embedded in the app beside the keyboard. Assets copied from the old Flux Sprocket project (`Stickers.xcassets`: `Flux Sprocket.stickerpack` + `iMessage App Icon`). `NSStickerSharingLevel = OS` puts the stickers in the system emoji keyboard's sticker drawer as well as iMessage. Replaces the standalone Flux Sprocket app (`cat.marvell.Flux-Sprocket`).
- `WordListView.swift`: a learned-data list as an A–Z indexed list.
- `ThemeFile.swift` (app): the theme as a shareable JSON file; import merges over the defaults.
- `SyncedNotes.swift`: the Advanced tab's notes field and its file (`NotesFile`).
- `TapMarkers.swift`: debug tap dots + tap counter.

Root: `CLAUDE.md` (hard tabs), `MyApp-Info.plist`, `MyApp.entitlements`, Xcode project.

## 3. Build, install, debug

- Bundle IDs reuse `com.testproject.UnwatchedUITests` (+ `.keyboard`). App Group `group.com.testproject.UnwatchedUITests`.
- Always build Release (Debug too slow for glide):

```
xcodebuild -project "Trans 🏳️‍⚧️ Keyboard.xcodeproj" -scheme "Trans 🏳️‍⚧️ Keyboard App" -configuration Release -destination 'generic/platform=iOS' -derivedDataPath <dd> -allowProvisioningUpdates build
xcrun devicectl device install app --device 00008140-000A501C3A38801C "<dd>/Build/Products/Release-iphoneos/Trans 🏳️‍⚧️ Keyboard App.app"
```

- Install relaunches app; Shelby tests in Try it field.
- Debug log: written only while app's Debug logging switch on (off by default; turning off deletes log, keeps last 2 minutes). File: App Group `Library/debug.log`. Fetch:

```
xcrun devicectl device copy from --device 00008140-000A501C3A38801C --domain-type appGroupDataContainer --domain-identifier group.com.testproject.UnwatchedUITests --source Library/debug.log --destination <file>
```

- Live syslog via pymobiledevice3 broken on iOS 27.2.

## 4. Layout system

- Design space ~1320 × 813 units; frames scale to real view. Helpers: `designMinX`, `designMaxX`, `viewRect()`, `designPoint()`, `viewPoint()`.
- `top` offsets every row (key-size setting). Suggestion bar on every page so keys keep one height.
- Four rows fill key area to bottom edge (813): tops 153, 322.5, 492, 661.5, key height 151.5, so rows sit 18 apart like columns. App `KeyAimPicture` mirrors this. No hairline at the bottom edge: the bottom row reaches it. A hairline runs along the top edge (80% wide, centered, `label` at 22%), fading in and out at its ends (`FadedLine`: opacity 0, 80, 80, 80, 0% at even stops). The suggestion bar's dividers fade the same way, top to bottom (`FadedLine(vertical:)`, 28 pt tall).
- Tools button (`.layer(.tools)`, `toolsButtonFrame`) sits at the suggestion bar's left like Gboard's G button; the bar starts right of it. A second tools key sits beside space (`SharedSettings.toolsKeySide`: left, right (default) or none, picked in the app's Typing section; kept with side panels too, beside emoji on the left or "." on the right); it works the same, slide included. Tool key colors. Icon: `KeyboardTheme.toolsIcon` (SF Symbol name or one character, default ⚧︎), picked in the app. Tap opens tools; on tools it goes back to `layerBeforeTools`. Drag from it onto a tool (or character) and release: performs it, returns to the page before. Developer mode: swipe right along the bar from it shows the code keys in the bar (mode `.consumed`). None on numpad (own tools key) or emoji page. The tools icon picker (⚧︎, the 🏳️‍⚧️ flag emoji, sliders, or one character) sits under the side picker in the Keyboard tab; the icon is stored in the main (dark) theme.
- Bottom row (letters): 123 | emoji | (globe) | space | extras (`/` or `@`) | `.` | return.
  - Space ends at 893 − 130 × extras; `.` at 911 w 112; return at 1041 w 260.
  - Held letters (`heldAlternates`): the plain letter plus accents, from the user's list (e.g. n ñ ń ņ ň ṉ ŋ; l ł ļ ľ ḻ; i į ı ī ĩ ï í ì î ǐ). Top-row letters start with their digit, which is the default (i holds to 8); other letters default to the plain letter. Popup cells are about a key in size (126 × 138 design px, 26 pt glyphs) in a pad with a 12 px margin (`AlternatesView.padding`) and 18 px corners, like the stock keyboard's long-press pad. Popup is one row like the stock keyboard (cells narrow to fit 12; two rows only past 12 or for long options like .com). Keys on the right half mirror the row so the plain letter sits over the key (n: ŋ ṉ ň ņ ń ñ n). Popups can't draw above the keyboard's top edge: tested 2026-11-14 with clipping off up the whole superview chain and a 420 px tall popup on a, and the host still cut it off. The stock keyboard can; third-party ones can't.
  - `.` uses special-key color (`specialTint`). Held `.` offers `domainEndings` (.com default) on URL/email fields, else `dotAlternates` with `?` default.
  - Two-row popups of single characters (`dotAlternates`, on the bottom-row "." or a `longDot` anywhere) run away from the nearer edge with their corner over the key: left of center the bottom row's first option (";") is the default, right of it the last ("?"). In the top row two rows don't fit above, so the top row's corner is the default ("&" or "@"). Popups clamp to `designMinX`/`designMaxX`, so side-panel keys get them right above the key.
  - Hold popup (`AlternatesView`) sits on system material, so its labels use `.label`, not the theme's key label color; with a theme popup color (`KeyboardTheme.popup`) both popups (held key and tap preview) are solid in that color and use the theme label color. A light haptic tick fires on each new cell the finger reaches.
- Space leaves the 123, #+= and tools pages for the letters, except the tools page in developer mode (indenting and arrows go on there).
- Color picker (`ColorPage.swift`, layer `.color`, tool `.colorPicker`, eyedropper icon): swatch, a mode switch above the sliders (OKLCH: L, C up to 0.4, H, A; HSL: H, S, L, A; RGB: R, G, B, A; `ColorPageView.Mode`, sliders kept in `values` so grays keep their HSL hue), and ‹ › nudge buttons beside each slider (a tap moves one step: 0.5% L, 0.002 C, 1° H, 1% S/L/alpha, 1/255 RGB; holding repeats after 0.4 s every 0.05 s, growing to 10 steps; hue wraps) ( the model is `ColorMath.LCHA`, so oklch() text round-trips exactly and hex/hsl() are clamped to sRGB) and the color as `#rrggbb(aa)`, `hsl(H S% L% / A)` and `oklch(L% C H / A)` (Ottosson's OKLab) in the suggestion bar (`ColorPageView.formats`, `showColorFormats`; a tap types it, `onChange` redraws the bar). The bar's tools key shows on this page. Covers the emoji grid's area (`emojiGridFrame`); ABC and ⌫ are keys below it (`ColorPageView.hitTest` lets touches outside `controlsFrame` reach the touch surface). Selected text that is a color (hex with or without # for 6/8 digits, hsl(), oklch()) opens in it, and selecting one while the page shows loads it (`selectionDidChange`); a format button then replaces the selection.
- #+= page: row 2 left key is 123 (holding #+= on the numbers page still opens tools).
- Tools layout (`ToolLayout.swift`, shared with the app): the tools page and both side panels are text, one line per key row (up to 4), keys by name with optional `:weight` (width relative to the row's other keys; rows fill their span; `:.` or a bare `:` means 1). `gap` is empty space with a weight like a key. `longDot` is the letters page's "." (special tint, held for `dotAlternates`, ? default). Any other single character types itself and holds what it holds on the letter and 123 pages (`KeyboardLayout.alternates(for:)`, so "/" offers \\). Names are case-insensitive, and 2+ leading letters that match one name only stand for it (`ToolLayout.name(for:)`: "lo" → longDot, "col" → colorPicker). `:R` (any case, before or after the weight: `longDot:1.2:R`) makes a tap go back to the letters afterwards (`KeySpec.returnsToLetters`, applied in `touchEnded` for taps and held popups). `colorPicker` opens the color page (bottom row: ABC, tools, space (3 wide), ←, →, ↑, ↓, ⌫; space stays on the color page). Saved in `SharedSettings.toolLayout` (area → text, in the settings backup); missing or empty uses `Area.defaultText`. App: Keyboard tab › Tools layout (`ToolLayoutView`), one editor per area, skipped tokens in red, Reset to default, key-name list. Keyboard: `KeyboardLayout.toolKeys` / `action(named:)`; tools page spans 20–1301 with 18 px gaps, and there abc, 123, emoji, space, longDot, return, backspace and bottom-row format take their letters-page widths (190, 190 in the bottom row or shift's 150 above it, 130, 387 or 257 beside a globe, 112, 260, 150, 112: `letterPageWidths`) whatever their weight, the other keys sharing the rest by weight (all weights if the fixed ones don't fit), panels as below with 12 px gaps; `globe` is skipped when iOS shows its own. Defaults (`Area.defaultText`) are the layout tuned on the phone on 2026-11-14: tools page rows of format, text style, copy, paste, open app, dev keys, auto-pair, side panels, color picker, dismiss / tab, undo, line start, word start, ↑ (wide), word end, line end, redo, ⌦ / 123, ← ↓ → (wide), ⌫ / ABC, emoji, format, space, longDot, return (format sits where the tools key sits beside space: before space unless `toolsKeySide` is right; format, copy, paste, undo and redo carry `:R`); left panel undo+tab, text style+?, format+!, side panels+/; right panel word start/end, ↑↓, ←→, dismiss+redo. Word moves (`wordStart`, `wordEnd`) work like Option-← / Option-→ (letters, digits, ' and _ make a word).
- Released above the keyboard (finger slid up off it): `touchEnded` cancels taps, held popups (return included) and page slides, and the bar doesn't pick the suggestion. Glides still count.
- Tab with a selection (`indentSelection`, from any tab key): puts a tab before every line the selection touches (the first line's start is found from the text before the selection), as one undo step. Keyboards can't select text, so the caret ends after the indented lines instead of reselecting them.
- Side panels (`leftPanelWidth`, `rightPanelWidth`, 250 by default, set by sliders under each panel in Tools layout: `SharedSettings.sidePanelWidth(right:)`, read in `reloadSettings`) at x < 0 and x > 1320 in design space, laid out from `ToolLayout`. They reach into the letter area's 19 px side margin (6 px gap to the outer letters, 12 px between panel keys). Default left: gear, dev, (); text style 𝙰𝓑𝑪, cut, copy; side panels, dismiss, tab; paste, format. Default right: undo, redo; line start, line end; ↑, ↓; ←, →. The tools key reads ABC while the tools page shows. Shown when view wider than 600 pt (landscape) or "side panels in portrait" setting on.
  - Left, 2 columns: undo/redo, cut/copy, paste/format, tab (special color)/side-panels toggle.
  - Right, 3 columns: dev keys, auto-pair, open app / line start, up, line end / left, down, right; dismiss across row 3.
- Numpad layer: Apple-style digits. Left column (x 20 w 190): + - , ABC. Digits 3 columns (x 228, pitch 294, w 276). Bottom: `.` 0 ⌫. Right column (x 1110): tools, space, tall return. Opens automatically for number fields we receive, not from 123 key (Shelby's choice).

## 5. Field types

- `FieldKind { text, url, email, social }` from `textDocumentProxy.keyboardType`; `updateFieldKind()` runs in viewWillAppear + textDidChange.
- URL: `/` key, held `.` gives .com .org .net .cat .edu .io .dev .gay. Email: `@`, domain endings too. Social (Twitter type): `@`, held gives `#` (default).
- Number types received → numpad layer.
- Return key shows capitalized title from `returnKeyType` ("Send", "Go", "Search", ...).
- App's Try it field has Field type + Return key pickers covering every `UIKeyboardType` and return type; refocuses on change, autocapitalization off for URL, email, web search.

## 6. Suggestion bar

- Gboard style: three slots max 33% each, faint dividers, typed word left, picked word middle. Picked word bold, no capsule.
- Tapping suggestion → next-word predictions (no space added, Gboard behavior).
- Words over 14 chars: 13 pt, 2 lines, centered; zero-width space before `@` so emails wrap there.
- Notices (toggle states etc.) show in bar; old toast gone.
- Developer mode bar: `devKeys` = `` \t ( => { } [ ] < > : , ` | ~ ``. Turning dev mode off in an empty field brings word predictions back (`showStartPredictionsIfAtWordStart`).
- Emoji: `EmojiWords` maps word → up to 3 emoji (woman, person, man order for gendered). `emoji(for:)` adds skin tone (`SharedSettings.skinTone`, 0 none … 5 dark) via `toned` to every modifier-base scalar. Emoji share last slot (`emojiSlot`), words get 2. While word at caret: tap replaces word, no space. After word's space: emoji stay, tap inserts at caret + space (`acceptEmoji`). None in dev mode or once emoji follows word.
- Emoji for words (app, `EmojiWordsView`, from the Emoji section): the user's own word → emoji list (`SharedSettings.customEmoji`, in the settings backup) above a searchable list of the built-in map (`EmojiWords.builtIn`); tapping a built-in row fills the word field. The keyboard sets `EmojiWords.custom` in `reloadSettings`; `emoji(for:)` puts custom emoji first, then built-in, deduped. "aw" + 2 or more w's counts as "aww" (🥰 first). Built-in map now has cat faces (😻😹😿😼🙀 on love, cute, lol, cry, sad, omg, smirk, cat…) and shower/bath/soap/clean.
- Text styles (`TextStyle`, tool `.textStyle` on the tools page, labeled 𝙰𝓑𝑪): tap toggles Regular ↔ Writer (any other style → Regular); hold shows every style in the bar (`showStylePicker`, an `EmojiResultsRow` with `itemWidth: nil`: names at their own width, 18 pt (about 2 characters) apart, starting at the current style). Back to Regular in `viewWillAppear`. `EditHistory.style` styles every insert (letters and digits only; idempotent), so taps, glides, picks and fixes all come out styled. Key labels, popup, layer keys (𝟷𝟸𝟹) and bar words show the style. Typing logic reads `beforeInput` (`TextStyle.plain` of the text before the caret, same character count) instead of the proxy, so words, autocorrect, learning and aim all see plain letters; only the up/down line code reads the raw text.
- Picking a style from the tool (`pickTextStyle`, tap or hold picker) with text selected restyles the selection: `TextStyle.plain` then the new style via `history.insert`, so styles convert into each other and undo brings the old text back. Caret ends after it (keyboards can't reselect); apps may give `selectedText` only up to its first line break.
- Text replacement phrases are suggested while typing their shortcut (`replacementMatches`): by the word, or by `currentToken` (back to the last space), so symbol shortcuts ("->") show too. Exact match first and picked; space, return and glides apply symbol shortcuts (`applyTextReplacement(symbols:)`), never in developer mode. Emoji phrases of other matching shortcuts ("hu" → 🫂, "huf" → 🥵) all go in the emoji slot. `shownReplacements` maps each phrase to the typed text it replaces. On the 123 pages the emoji slot also offers `EmojiWords.emoticon(endingAt:)` for the end of `currentToken` (";)" → 😉, "<3" → ❤️, "100" → 💯), suggested only, never applied by space; tapping it replaces the emoticon. Switching between ABC and 123 redraws the bar for that page.
- Casing (`styled`, `cased(_:shift:)`): caps lock shows every suggestion in capitals; `spellings` keeps a word's own case (added words like "nooOOOooOoooo", contact names that aren't dictionary words, learned addEventListener), capitalized at sentence starts. A glide's options use the shift the glide was made with. `pronounCased`: "i'm", "i'll", "i'd", "i've" always get a capital I (phones had learned lowercase copies, which as frequent learned words outranked "I'm" in the glide). `calendarNames`: weekdays and months that aren't words are always Title Case (in `spellings`, and typed ones fixed on space). `wordMonths` (may, march, august) stay lowercase unless the word before is a date word or number (`monthCased`, glides only); the other case is always offered beside it (`monthAlternate`). The bar dedupes options after casing and bolds the pick by exact spelling. A shift tap redraws the bar (`redrawBar`, set by `showSuggestions` and `showPredictions`): predictions follow shift ("the a it" → "The A It" → "THE A IT"), other bars follow caps lock.
- Emoji page (`EmojiPage.swift`, layer `.emoji`): emoji key opens it (keyboards can't open Apple's Emoji keyboard: private `UIKeyboardInputModeController.setCurrentInputMode:` ignored, `advanceToNextInputMode` skips Emoji). Horizontal grid over rows 0-2 (5 rows), category SF Symbol buttons between ABC and ⌫, recents section first (`SharedSettings.recentEmoji`, 40 max, written with Full Access). Data `emoji.txt` from Unicode `emoji-test.txt` via root `make-emoji-list.swift` (keeps emoji Apple Color Emoji on this Mac draws; `~` marks tonable). Rerun script after iOS emoji updates. `emoji.txt` format: `# Category` lines, then `emoji[~]<TAB>name`. Script keeps emoji up to newest Emoji version the Mac draws.
- Symbols page: the emoji page's last strip button (√ / ☺) swaps `emojiPage.categories` between `EmojiCatalog.categories` and `SymbolCatalog.categories` (`showSymbols`): Unicode blocks (gender & planets, Greek, arrows, lines & boxes, shapes, math, punctuation, super/subscripts, currency, letterlike, technical, misc, dingbats, braille), assigned scalars only, U+FE0E after any with an emoji form so they draw as text. Own recents (`SharedSettings.recentSymbols`). Its strip keeps only recents and the switch; the bar has 🔍 and the block names in a sliding row (`showSymbolsBar`). Search matches Unicode names (`EmojiCatalog.search(_:tone:in:)`). Back to emoji when the keyboard appears.
- Emoji page bar: no suggestions, a Search Emoji field. Tap: `emojiSearch` state, letters page types into query (`typeIntoEmojiSearch` in `perform`, backspace in `deleteBackward`, glides append words in `commitGlide`). Bar: ✕ | query | up to 60 results in `EmojiResultsRow` (slide to scroll via handleBarTouch, edges fade where more) (released mid-slide, a row coasts and slows: `EmojiResultsRow.coast(velocity:)`, a display link with UIScrollView's 0.998/ms deceleration; a new touch stops it) (`EmojiCatalog.search`: `EmojiWords` keyword hits, then names where each query word prefixes a name word). Return or ✕ goes to the letters (`SharedSettings.emojiSearchExitsToLetters`, on by default; Emoji section toggle "Leaving emoji search goes to ABC") or back to the emoji page; the emoji key always goes back to the emoji page. Search also matches query words of 3+ letters inside longer name words ("ball" → basketball, football), after the prefix matches. The built-in map has a sports section ("ball" → ⚽🏀🏈) and more everyday words (snowman, fireworks, cheese, trophy…).
- Emoji for words (app): focusing the word field asks our keyboard for the letters, the emoji field for the emoji page (`SharedSettings.requestPage`, a Darwin notification `pageRequestNotification` the keyboard answers in `showRequestedPage`).

## 7. Typing logic

- Glide: `GlideDecoder` builds without waiting for the supplementary lexicon (iOS sometimes never returns it, e.g. Discord). Glided words attach to symbols without a space; a glide finishes the tapped word before it.
- Glide options show the glided word's emoji too. `wordBars` keeps the bar of recent glided, picked and autocorrected words (autocorrect offers "typed" back; the typed word is shown in straight quotes). Backspace or a caret move to the end of one shows that bar again. Return and a new field clear it.
- Autocorrect on space (off in developer mode); contractions; text replacements; contact names. An unknown word of 5+ letters gets its completions before spelling guesses ("epilep" → epilepsy, epileptic); shorter unknown words get guesses only. An unknown word with no suggestions still shows itself in quotes.
- `learnedPairs` keys match their first word in any case, and anything after the first space is offered as one phrase: "Shelby Kira Marvell 3" offers "Kira Marvell" after "shelby". Learning only writes two-word lowercase pairs.
- Dictionary: `UITextChecker` language from `SharedSettings.dictionaryLanguage` (default `en_AU`, app picker), falls back to en_US. Info.plist PrimaryLanguage `en-AU`.
- Capitalization: `capitalizedFirst` and `cased` handle sentence starts; a bar at a sentence start is capitalized only while shift is on (or the word or pick has a capital), so turning shift off there gives lowercase suggestions. `isWebAddress` keeps email addresses ("shelby@marvell.cat") in their saved case, and `http://` / `https://` and replacements like "sw" → `https://swo.re/` lowercase, and keeps caps lock off for URLs. In an email address's domain after a dot (`a@g.`, `a@g.co`, any field type), the bar offers .com, .net, .org, .edu, .cat starting with what follows the dot instead of words, all of them in equal shares of the bar (`showSuggestions(all:)`) (`showEmailEndings`, checked first in `showTypingSuggestions` and `showPredictions`); a tap replaces the dot and that text through `shownReplacements`.
- Learning: `learnedWords` (with a lowercased mirror `learnedWordsLowercased` for lookup), `learnedPairs`, `missedWords` (glide results the user corrected; ranked down a little, each real use removes one miss), `keyAim` (TouchModel offsets). Words with a capital after the first letter (addEventListener) keep their case; all-caps words (typed with caps lock) are learned lowercase, and old all-caps entries are left out of `spellings` so "THE" can't make every later "the" capitals.
- Auto-close pairs (brackets, quotes) with step-over, empty-pair backspace, and wrapping a selection.
- Undo/redo: `EditHistory` records the keyboard's own edits; history clears when text changes outside the keyboard.
- A tap in the text away from a glided or picked word clears `lastPick` (`selectionDidChange`), and no auto space goes after whitespace, so typing there gets no extra space.
- Key aim (`KeyAim`): per key [x, y, width scale, height scale]. Offsets clamp at 28 × 30 design px; past that the spread (scale 0.7–1.6) grows instead, and `resolveTap` divides by it (plus a log term so wide keys don't win by size). App's KeyAim picture draws the scale. Three sets, one per layout (`KeyAim.Layout`: portrait, portrait with side panels, landscape), stored as `keyAim`, `keyAimSidePanels`, `keyAimLandscape`; the keyboard swaps sets in `rebuildKeys` when the layout changes and saves on disappear. Before 2026-11-04 one set learned from all layouts, so landscape taps moved portrait targets. Taps teach the aim only once their word is kept: `recordAim` holds the word's letter taps, backspace drops the last one, and `learnAim(autocorrected:)` at space, return or punctuation learns them only if they spell the finished word and autocorrect didn't replace it. Learning every tap let mistaken taps pull targets toward wrong keys. The key popup and highlight follow `resolveTap`, so the popup shows the letter a release types.
- Space-bar cursor: 2D drag with edge repeat; double-space period (also after a closing bracket or quote: "(see above)  " gives "(see above). "). Up/down guess line wrapping at ~40 characters.

## 8. Settings and the app

- Settings live in App Group defaults; the app posts a Darwin notification and the keyboard's `reloadSettings` re-reads everything live (including learned data).
- Key colors: glass or flat style, letter/special key colors and borders, glide trail color, accent color (default #9370DB) for the picked option in held-key popups.
- Emoji section (below Add a word, above JSON): skin tone picker, 6 tones of 🤷‍♀️. `EmojiWords.swift` also built into app target.
- JSON field Share button exports `Learned data.json` (`LearnedFile` Transferable). Add a word saves first, then reloads JSON.
- Toggles: developer mode, auto-close, side panels in portrait, debug logging.
- Learned data: one editor per `LearnedData.Part` (customWords, learnedWords, learnedPairs, missedWords, keyAim offsets, recentEmoji) as plain text: a word per line, or `word count` per line (count after the last space, so pairs work); no brackets or quotes, added back on Apply. keyAim stays JSON, one key per line. A field starting with [ or { still reads as JSON (`parts`, `init(parts:)`). Apply on focus loss or Apply bar. Share exports one combined JSON; pasting that file into any field fills all. learnedWords counts: only 3+ threshold matters (glide-able, not misspelled). learnedPairs counts rank next words. Emoji section has Clear recent emoji. Each word list has a "Browse A–Z" button: `WordListView` shows it sorted in letter sections with the side index (`sectionIndexLabel`, iOS 26), search, and swipe to delete (applied at once). Each entry is a text field (renames apply on return); counted parts show the count right-aligned with − and + (applied at once, minimum 1). Select turns on edit mode: checkboxes on the left (drag along them to pick many), Cancel and Delete (n) in the toolbar. Swipe to delete stays.
- Format script: a file in Files, edited in any editor. Default: the app's Documents/format.js (On My iPhone › Trans 🏳️‍⚧️ Keyboard; `UIFileSharingEnabled`, `LSSupportsOpeningDocumentsInPlace`), created from the bundled script. The app can pick another file (iCloud). `ScriptFile` (app) keeps a bookmark in `formatScriptBookmark`; the keyboard's `FormatScript.readFile` tries it, else uses `formatScript`, the copy the app saves whenever it becomes active. Debug log says which ("format script: file" or "saved copy"). Scripts can call `expandURL(url)` (`ScriptRunner.expandURL`): a blocking request (5 s timeout) that returns the URL after redirects, or the target of an interstitial page (lnkd.in external link, meta refresh); the link itself on failure. The bundled script expands lnkd.in, t.co, bit.ly, tinyurl.com, buff.ly and ow.ly links, and TikTok links without an @ (tiktok.com/t/…, vm.tiktok.com/…), which lead to tiktok.com/@/video/<id>. A script may skip the top-level return and define `format(text)`; the runner then calls it. That lets one file serve the keyboard, Actions.app (Shortcuts "Run JavaScript", which needs `return format($text)` pasted on top) and BetterTouchTool's clipboard transform (calls `clipboardManips()`, can't take a top-level return). The bundled format.js is that shared file (~/Documents/Userscripts/repl-all.js on the Mac).
- Notes (Advanced tab, `SyncedNotes.swift`): a free-text field (fixed 260 pt tall: a growing editor drew its lines over each other) saved to a file, Documents/notes.md by default. "Move to iCloud Drive…" (`fileMover`) moves it and keeps a bookmark in the app's own defaults; another device picks that same file, so both edit one synced file. Saved a second after typing stops, on focus loss and on leaving the app; reloaded when the app comes back. iCloud key-value storage was the first idea, but the personal team can't sign the iCloud capability.
- Backup (`SettingsBackup`): Share exports `Trans Keyboard.json` with `settings` (`AppSettings`: theme, toggles, skin tone, dictionary), the learned-data parts, and `transformScript: ()=>{ … }` (script as code, so the file is JavaScript, read with JavaScriptCore). Import button, or pasting a backup into any learned-data field, restores everything.
- Theme tab: key colors, key style, borders, trail, accent, Dark themes and Light themes lists (`ThemePresets`: shelbyKiraM, Catppuccin Mocha, Dracula, Dracula Pro and its Blade, Buffy, Lincoln, Morbius, Van Helsing and Nosferatu variants (exact colors from the Dracula PRO palette.md: background, selection, dim black for tool keys, comment for borders), Tomorrow Night Eighties; shelbyKiraM Light, Catppuccin Latte, Dracula Pro Alucard, Tomorrow; flat keys; tapping one keeps key size and tools icon; the one in use is checked), a name (`KeyboardTheme.name`, saved in theme files and used as the file name), and "Match light and dark mode" (`SharedSettings.autoTheme`, on by default; with no light theme set, light mode uses the main one: the main theme is the dark one, `KeyboardTheme.loadLight`/`saveLight` the light one; the keyboard's `KeyboardTheme.current(dark:)` picks by `appearsDark` (field asks for dark, or system dark mode), keeps the main theme's key size and tools icon, and `applyAppearance` reloads on a change, also on trait changes; in the app an Editing picker swaps `theme`/`otherTheme`, and either preset list sets the slot being edited, so a light preset can be the dark-mode theme and the other way round), a theme file (Share / Import, `ThemeFile`; the tools icon is left out of exports and kept on import). `KeyboardTheme.RGBA` encodes as a hex code ("#1e1e2e", "#1e1e2e88" with alpha; `RGBA(hex:)` also takes #rgb/#rgba) and still decodes the old {red, green, blue, alpha} objects, so saved themes and backups load.
- App tabs: Keyboard (setup, try it, custom words, key colors (letter, special, tool kinds via `KeyboardTheme.KeyKind`; tool falls back to special (letter before 2026-11-21); per-border width sliders), typing, emoji, Dictionary picker last) and Advanced (learned data, format script, debug logging, credits).
- Keyboard hiding (`KeyboardDismisser`): a tap recognizer on the app window ends editing on any tap outside a text field or a form row holding one. It lets touches through, so buttons and pickers still work on the same tap. Off on the Theme tab (`selectedTab`) so the keyboard stays up while you change colors. The tab bar's keyboard button (`AppTab.showKeyboard`, a `.search`-role tab whose selection the binding turns into `toggleKeyboard()`) focuses a hidden 1 pt field, or hides any keyboard that's up. A color picker takes focus when it opens; `restoreAfterPicker` waits for it to close (`KeyboardDismisserView.isPresenting`) and focuses the hidden field again. The keyboard covers the tab bar, so while it's up (`keyboardUp`, from keyboard show/hide notifications) a glass capsule copy (`keyboardTabBar`: the three tabs and a hide-keyboard button) sits above it. Its frame goes to `KeyboardDismisser.keep`, so taps on it don't hide the keyboard.
- KeyAim picture: Canvas with gray key outlines and accent-colored learned targets.

## 9. iOS quirks and fixes

- Dropped taps: iOS silently drops a still tap where the keyboard draws nothing. Fix: touch surface with a 1% black fill. Never make keyboard areas fully clear. A background color on the UIInputView root did not work.
- Height: iOS keeps 224 pt until the view holds a subview laid out with Auto Layout constraints. `requestHeightAgain()` adds an invisible constrained "heightNudge" view in viewDidAppear (and 0.2 s later); 271 pt then sticks.
- Layering (old keyboard visible through ours): fixed by `SizingInputView(frame: .zero, inputViewStyle: .keyboard)`, which gives the system backdrop.
- Keyboards can only insert plain text (`UITextDocumentProxy` has no attributed insert), so paste is always plain.
- iOS always uses Apple's keyboard for numberPad, decimalPad, phonePad and namePhonePad; third-party keyboards never appear there. Our numpad only shows for number-ish fields that still reach us.

## 10. Style and preferences

- Hard tabs in all source (`CLAUDE.md`). Match surrounding comment density and naming.
- Default new behavior to Gboard where it differs from Apple. Shelby often sends Gboard recordings as reference; check for the G logo.
- Commit to `master`, exclude `*xcuserdata*`, one commit per feature, messages end with `Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>`.

## 11. History

- 2026-10-18: initial keyboard (glass keys, glide, suggestions, tools page, settings app); developer mode, auto-close, emoji suggestions, text replacement suggestions, undo/redo, line-wrap guessing, debug logging switch, height fix, dropped-tap fix.
- 2026-10-20: target + folder renames; suggestion area restored.
- 2026-10-21: suggestion bar every page; tools key, field-type keys, numpad; landscape side panels; suggestion bar polish; keyboard input view style; accent color; learned data as JSON; tools key hidden with side panels.
- 2026-10-22: hard-tab indentation fix.

## 12. Open items

- Old lowercase learned entries (like "addeventlistener") must be deleted by hand in JSON.
- Intermediate 2026-10-21 commits may not build alone; only final state built.
- Next: emoji work.