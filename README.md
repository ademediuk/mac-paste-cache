<h1><img src="https://raw.githubusercontent.com/ademediuk/mac-paste-cache/main/Resources/Branding/banner.svg" alt="Mac Paste Cache: everything you copied, one shortcut away" width="680"></h1>

A small macOS menu bar app that remembers the text you copy, so you can paste it again.

The history is kept in memory only and is erased when you quit.

## Download

<!-- download:start -->
**[Download Mac Paste Cache 1.0.0](https://github.com/ademediuk/mac-paste-cache/releases/download/v1.0.0/MacPasteCache-1.0.0.dmg)** (macOS 13 or later, Intel and Apple Silicon)

[Release notes](https://github.com/ademediuk/mac-paste-cache/releases/tag/v1.0.0) · [SHA-256 checksum](https://github.com/ademediuk/mac-paste-cache/releases/download/v1.0.0/MacPasteCache-1.0.0.dmg.sha256)
<!-- download:end -->

[All versions](../../releases)

To install, open the `.dmg` and drag Mac Paste Cache to Applications. If macOS blocks the first launch, allow it in System Settings → Privacy & Security.

## Features

- Keeps up to 1,000 text entries. Copying the same text again moves it to the top.
- Opens over any app with a keyboard shortcut, even in full screen.
- Appears at the mouse pointer, in one of nine positions, or wherever you drag it.
- Shows 3 to 20 entries at a time, in three font sizes.
- Can be paused: the clipboard is not read until you resume.
- 20 languages, light and dark themes.
- Opens at login.
- Asks before quitting, because this erases the history. “Do not ask again” in the dialog turns this off.
- Built-in help.

## Requirements

- macOS 13 Ventura or later.
- To build: Swift 5.8 or later (tested with Xcode 15.1 on macOS 13.7). No third-party dependencies.

## Build and Run

```bash
scripts/run.sh
```

This builds and starts the app. A running copy is closed first, which erases its history. Add `--no-build` to start the previous build.

To only build `build/Mac Paste Cache.app`:

```bash
scripts/build.sh
```

The default ad-hoc signature is enough for your own Mac. To use a certificate, set `SIGN_IDENTITY`:

```bash
SIGN_IDENTITY="Apple Development: …" scripts/build.sh
```

### Building for Distribution

```bash
scripts/package.sh
```

This builds a universal app for Intel and Apple Silicon and puts `MacPasteCache-<version>.dmg` and its checksum in `build/release`. The version comes from the latest `v1.2.3`-style git tag, and the build number is the number of commits. Override them with `APP_VERSION` and `BUILD_NUMBER`.

Without a Developer ID certificate, macOS blocks the first launch on other Macs. To avoid this, notarize the disk image: save your credentials once with `xcrun notarytool store-credentials`, then pass the profile name:

```bash
SIGN_IDENTITY="Developer ID Application: …" NOTARY_PROFILE="profile-name" scripts/package.sh
```

### Releasing a Version

GitHub Actions tests and packages every push to `main` and every pull request. To release a version, push a tag with the new version, for example:

```bash
git tag v1.2.3
```

```bash
git push origin v1.2.3
```

GitHub then creates a draft release with the `.dmg`. Review it and click “Publish release”. A commit to `main` then updates the [Download](#download) link automatically.

## Usage

1. Copy text as usual.
2. Press `⇧⌘V` in any app.
3. Select an entry with `↑` and `↓` and press `Enter`, or click it. It is pasted into the active window.

Press `Esc` or click outside the panel to close it.

Pasting requires permission in System Settings → Privacy & Security → Accessibility. macOS asks for it the first time you select an entry. Without it, the entry is only copied, and you press `⌘V` yourself.

With the ad-hoc signature, this permission stops working after every rebuild: remove the app from the Accessibility list and allow it again. A signing certificate avoids this.

The app has a menu bar icon but no Dock icon. To open the settings, use the icon’s menu or open the app again.

## Settings

| Tab | Contents |
|---|---|
| General | pause, keyboard shortcut, startup options |
| History | entries to keep, largest entry size (up to 1 MB), clearing the history |
| Appearance | language, theme; panel font size, position, and visible entries |
| Help | how to paste, what is not saved, where history is kept |
| About | version, build number, links to this page |

The shortcut needs at least two modifier keys, including `⌃` or `⌘`. If it is already in use, the previous one stays in effect.

Many apps use the default `⇧⌘V` for “Paste and Match Style”. While Mac Paste Cache is running, it opens the history instead. If you need that command, choose another shortcut.

## Privacy

- Only settings are saved to disk. Clipboard contents are never written to files or logs.
- The app does not access the network. The links on the About tab open in your browser.
- The Accessibility permission is used only to press `⌘V` after you select an entry.
- Text that a password manager or another app marks as concealed, temporary, or generated is neither read nor saved ([nspasteboard.org](http://nspasteboard.org) markers).
- Empty text, text over the size limit, images, and files are not saved.

Newer macOS versions can block clipboard access. The app then shows a warning and adds no entries until you allow access in System Settings → Privacy & Security.

What the app cannot control:

- Passwords that are not marked as concealed are saved to the history.
- The last copied text stays on the clipboard after you quit.
- When memory runs low, macOS may write part of any app’s memory to a swap file.

## Limitations

- Only plain text is saved, without formatting.
- The history holds up to 64 MB of text. Beyond that, the oldest entries are removed.
- Selecting an entry replaces the clipboard contents.
- Entries cannot be searched, pinned, or deleted individually yet.
- Translations other than Russian and English have not been reviewed by native speakers.

## Development

```bash
swift build
```

```bash
swift test
```

`swift run MacPasteCache` starts the app without packaging it. Opening at login is not available in this mode.

### Project Structure

| Module | Purpose |
|---|---|
| `Core` | history, capture rules, settings, panel layout; no AppKit or Carbon |
| `Platform` | clipboard, pasting, global keyboard shortcut, opening at login |
| `Localization` | interface texts in 20 languages |
| `MacPasteCache` | windows, menus, and `AppDelegate`, which connects the parts |

The app and menu bar icons are in `Resources`; `scripts/build.sh` copies them into the `.app`. The banner above is `Resources/Branding/banner.svg`.

macOS does not notify apps about clipboard changes, so the app checks the change counter twice a second and reads the clipboard only when it changes.

The tests never touch the user’s clipboard.

### Adding a Language

1. Add the language to `AppLanguage` in `Sources/Core/Appearance.swift`.
2. Create `Sources/Localization/Strings/<code>.json` with all the keys from `en.json`.
3. Add the code to `CFBundleLocalizations` in `scripts/build.sh`.
4. Update the language count in `LocalizationTests` and run `swift test`, which finds missing keys and placeholders.

## License

[MIT](LICENSE)
