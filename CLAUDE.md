# Mac Paste Cache

A menu bar clipboard history app for macOS: Swift, SwiftUI and AppKit, no third-party dependencies.
See `README.md` for features and usage.

## Git

- Never commit unless the user explicitly asks for it in the current message. One request allows one commit.
- Never stage files. Leave new and changed files unstaged and list them in the reply.

## Commands

- `swift build --build-tests`: must finish without warnings.
- `swift test`: must pass before work is reported as done.
- `scripts/build-app.sh`: builds and signs `build/Mac Paste Cache.app`.
- `scripts/package.sh`: builds the universal app and packs it into `build/release/MacPasteCache-<version>.dmg`. The version comes from `APP_VERSION` or the latest `v*` git tag.
- `scripts/run.sh`: builds and starts the app. It quits a running copy, which erases its history.

## Releases

- `.github/workflows/ci.yml` tests and packages every push to `main` and every pull request.
- `.github/workflows/release.yml` turns a pushed `vX.Y.Z` tag into a draft release. Never create or push tags, or publish a release, unless the user explicitly asks.
- `.github/workflows/readme-download.yml` puts the link to the latest version into `README.md` after a release is published. Never edit the text between the `download:start` and `download:end` markers by hand.

## Architecture

- `Core`: history, capture rules, settings, layout math. No AppKit, no Carbon.
- `Platform`: system APIs (pasteboard, global hotkey, login item).
- `Localization`: interface texts, one JSON file per language.
- `MacPasteCache`: windows, menus and view models. `AppDelegate` creates all parts and passes them through initializers; no singletons.
- UI and `NSPasteboard` code runs on `@MainActor`.

## Rules

- Clipboard history lives in memory only. Never write it to disk, `UserDefaults` or logs.
- Never read the text of a clipboard change marked as concealed.
- The app must run on macOS 13 and newer. Never update the user's OS or raise the minimum version.
- Do not add dependencies or unrequested features without the user's agreement.
- Interface texts go through `StringKey` and must exist in all 20 language files.
- Tests use private pasteboards, never the user's clipboard.
- Write code comments in English. Explain why, not what.
- Reply to the user in Russian.
