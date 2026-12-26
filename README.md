<h1><img src="https://raw.githubusercontent.com/ademediuk/mac-paste-cache/main/docs/banner.svg" alt="Mac Paste Cache: everything you copied, one shortcut away" width="680"></h1>

A small macOS menu bar app that remembers the text you copy, so you can paste it again.

The history is kept in memory only: it is never written to disk and disappears when you quit the app.

## Download

<!-- download:start -->
**[Download Mac Paste Cache 0.1.0](https://github.com/ademediuk/mac-paste-cache/releases/download/v0.1.0/MacPasteCache-0.1.0.dmg)** (macOS 13 or later, Intel and Apple Silicon)

[Release notes](https://github.com/ademediuk/mac-paste-cache/releases/tag/v0.1.0) · [SHA-256 checksum](https://github.com/ademediuk/mac-paste-cache/releases/download/v0.1.0/MacPasteCache-0.1.0.dmg.sha256)
<!-- download:end -->

[All versions](../../releases)

To install the app, open the `.dmg` and drag Mac Paste Cache to Applications. If macOS blocks the first launch, allow it in System Settings → Privacy & Security.

## Features

- Keeps up to 1,000 text entries. Copying the same text again moves it to the top instead of adding a duplicate.
- A keyboard shortcut opens the history panel over any app, including full-screen ones.
- The panel can open in one of nine positions, at the mouse pointer, or anywhere you like: drag it with the mouse and it remembers the place.
- Shows 3 to 20 entries at a time.
- Pause: while it is on, the app does not read the clipboard.
- 20 interface languages, light and dark themes.
- Three font sizes for the history panel.
- Opens at login.
- Built-in help.

## Requirements

- macOS 13 Ventura or later.
- To build: Swift 5.8 or later. The project is tested with Xcode 15.1 on macOS 13.7.

There are no third-party dependencies.

## Build and Run

```bash
scripts/run.sh
```

The script builds the app and starts it. If the app is already running, that copy is closed and its history is erased. With `--no-build`, the script starts the version built earlier.

To only build `build/Mac Paste Cache.app`:

```bash
scripts/build-app.sh
```

By default, the script applies a local (ad-hoc) signature, which is enough for your own computer. To use another certificate, set `SIGN_IDENTITY`:

```bash
SIGN_IDENTITY="Apple Development: …" scripts/build-app.sh
```

### Building for Distribution

```bash
scripts/package.sh
```

The script builds a universal app for Intel and Apple Silicon, then creates `MacPasteCache-<version>.dmg` and its checksum in `build/release`. The version comes from the latest git tag of the form `v0.1.0`; set `APP_VERSION` to use a different one. The build number is the number of git commits; `BUILD_NUMBER` overrides it.

Without a Developer ID certificate, macOS blocks the first launch on other Macs. You can allow it in System Settings → Privacy & Security.

With a certificate, you can have the disk image notarized so that the app opens without being blocked. Save your credentials once with `xcrun notarytool store-credentials`, then pass the profile name:

```bash
SIGN_IDENTITY="Developer ID Application: …" NOTARY_PROFILE="profile-name" scripts/package.sh
```

### Releasing a Version

GitHub Actions runs the tests and builds the package on every push to `main` and on every pull request. To release a version, push a tag:

```bash
git tag v0.1.0
```

```bash
git push origin v0.1.0
```

GitHub runs the tests, builds the `.dmg`, and creates a draft release. Review it and click “Publish release”. After that, the link in [Download](#download) is updated automatically with a commit to `main`.

## Usage

1. Copy text as usual.
2. Press `⌘⇧V` in any app.
3. Select an entry with `↑` and `↓` and press `Enter`, or click it. The text is pasted into the window you were working in.

To paste for you, the app needs permission in System Settings → Privacy & Security → Accessibility. macOS asks for it the first time you choose an entry. Without it, the entry is only put on the clipboard, and you press `⌘V` yourself.

macOS ties this permission to the app’s signature. With the default ad-hoc signature it stops working after every rebuild: remove the app from the Accessibility list and allow it again. A signing certificate avoids this.

Press `Esc` or click outside the panel to close it.

The app does not appear in the Dock; its icon is in the menu bar. To get back to the settings, choose them from the icon’s menu or open the app again.

## Settings

| Tab | What you can change |
|---|---|
| General | saving and pause, keyboard shortcut, opening at login, showing the window at startup |
| History | number of entries, largest entry size (up to 1 MB), clearing the history |
| Appearance | language and theme; for the history panel: font size, position, number of visible entries |
| Help | how to paste an entry, what is not saved, where the history is kept |
| About | version, build number, links to the downloads, features and privacy notes |

The keyboard shortcut must include at least two modifier keys, one of them `⌃` or `⌘`. If the shortcut is already used by macOS or another app, the previous one stays in effect. Many apps use the default `⌘⇧V` for “Paste and Match Style”; while Mac Paste Cache is running, it opens the history instead. If you need that command, choose another shortcut on the General tab.

## Privacy

- Only the settings are saved to disk. Clipboard contents are never written to files or logs.
- The app does not access the network. The links on the About tab open in your browser.
- The Accessibility permission is used only to press `⌘V` after you choose an entry.
- Text that a password manager marks as concealed is neither read nor saved. The app recognizes the [nspasteboard.org](http://nspasteboard.org) markers.
- Empty text, text over the size limit, images, and files are not saved either.

Newer versions of macOS can prevent the app from reading the clipboard. In that case, no new entries are added and the app shows a warning. You can allow access in System Settings → Privacy & Security.

What the app cannot control:

- If a password manager does not mark a password, it is saved to the history.
- The last copied text stays on the macOS clipboard after you quit the app.
- When memory runs low, macOS may move part of any app’s memory to a swap file.

## Limitations

- Only plain text is saved, without formatting.
- The whole history holds at most 64 MB of text. When it exceeds that, the oldest entries are removed.
- A chosen entry replaces the current contents of the clipboard.
- Searching, pinning, and deleting individual entries are not available yet.
- Translations other than Russian and English have not been reviewed by native speakers.

## Development

```bash
swift build
```

```bash
swift test
```

`swift run MacPasteCache` starts the app without packaging it as an `.app`. Opening at login is not available in this mode.

### Project Structure

| Module | Purpose |
|---|---|
| `Core` | history, capture rules, settings, window size and position calculations; no AppKit or Carbon |
| `Platform` | clipboard, pasting, global keyboard shortcut, opening at login |
| `Localization` | interface texts in 20 languages |
| `MacPasteCache` | windows, menus, and `AppDelegate`, which puts all the parts together |

The app and menu bar icons are in `Resources`; `scripts/build-app.sh` copies them into the `.app`. The banner above is `docs/banner.svg`.

macOS does not notify apps about clipboard changes, so the app checks the clipboard’s change counter twice a second. It reads the clipboard itself only when the counter has changed.

The tests use separate pasteboards and never touch the user’s clipboard.

### Adding a Language

1. Add the language to `AppLanguage` in `Sources/Core/Appearance.swift`.
2. Create `Sources/Localization/Strings/<code>.json` with all the keys from `en.json`.
3. Add the code to `CFBundleLocalizations` in `scripts/build-app.sh`.
4. Update the expected number of languages in `LocalizationTests` and run `swift test`: the tests find missing keys and placeholders.

## License

[MIT](LICENSE)
