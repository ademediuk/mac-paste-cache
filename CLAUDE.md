# Mac Paste Cache

A menu bar clipboard history app for macOS: Swift, SwiftUI and AppKit, no third-party dependencies.
See `README.md` for features and usage.

## Working with the user

- Reply in Russian, briefly. Messages are often short: pick the sensible reading, do it, and state the assumption.
- A question ("can we…?", "how…?") gets an answer and a recommendation first, not code.
- Never quit the user's running copy of the app: quitting erases its history. Rebuild, then give them `scripts/run.sh --no-build`.
- Commands that need an administrator password are run by the user.

## Git

- Never commit unless the user explicitly asks for it in the current message. One request allows one commit.
- Never stage files. Leave new and changed files unstaged and list them in the reply.
- Never create or push tags, or publish a release, unless the user explicitly asks.
- Builds never go into the repository, they are attached to GitHub releases.

## Commands

- `swift build --build-tests`: must finish without warnings.
- `swift test`: must pass before work is reported as done.
- `scripts/build.sh`: builds and signs `build/Mac Paste Cache.app`.
- `scripts/run.sh`: builds and starts the app. It quits a running copy.
- `scripts/package.sh`: builds the universal app and packs it into `build/release/MacPasteCache-<version>.dmg`. The version comes from `APP_VERSION` or the latest `v*` git tag.
- `scripts/release-readme.sh`: puts the download link of a published version into `README.md`. GitHub runs it.
- `scripts/install-tools.sh`: installs Apple's Command Line Tools on macOS 13. Run by the user.

CI (`.github/workflows`): `ci.yml` tests and packages every push to `main` and every pull request; `release.yml` turns a pushed `vX.Y.Z` tag into a draft release; `release-readme.yml` updates the download link in `main` after a release is published, so pull before the next push.

## Done means

1. Tests cover the new behavior; build and tests pass.
2. New interface texts exist in all 20 languages.
3. UI changes were looked at in a real window, e.g. with a temporary test that captures it. Remove that test afterwards.
4. `README.md` and the in-app help still match the app.
5. `build/Mac Paste Cache.app` is rebuilt.
6. The reply lists the changed files, what was not verified, and short manual checks for the user.

## Architecture

- `Core`: history, capture rules, settings, layout math. No AppKit, no Carbon.
- `Platform`: system APIs (pasteboard, pasting, global hotkey, login item).
- `Localization`: interface texts, one JSON file per language.
- `MacPasteCache`: windows, menus and view models. `AppDelegate` creates all parts and passes them through initializers; no singletons. The system parts come from `SystemServices`, which tests replace.
- `Resources`: only the icon files the app really uses. `Resources/Branding` has images for the README, they are not packaged.
- UI and `NSPasteboard` code runs on `@MainActor`.

## Rules

- Clipboard history lives in memory only and is empty after each start. Never write it to disk, `UserDefaults` or logs.
- Never read the text of a clipboard change marked as concealed.
- Do not add dependencies or unrequested features without the user's agreement.
- Interface texts go through `StringKey`. Keep them short, above all in the help.
- Tests use private pasteboards and in-memory settings, never the user's clipboard, pointer or preferences.
- Write code comments in English. Explain why, not what.
- The only app name is "Mac Paste Cache" (repository `mac-paste-cache`). Earlier names must not appear anywhere.

## Product decisions

- The font size setting affects the history panel only. The settings window has a fixed size.
- ⌘V stays with the system. Taking it over would break ordinary pasting everywhere.
- Enter copies the entry and presses ⌘V for the user, which needs the Accessibility permission. Without it the entry is only copied and the user presses ⌘V.
- The default shortcut is ⇧⌘V. Modifiers are written in the macOS order ⌃⌥⇧⌘, in the app and in the documents.
- The quit confirmation is turned off only by "Do not ask again" in its dialog. The settings have no switch for it.
- Planned, but only on request: choosing entries with digits, search, pinning and deleting entries, tasks, a list of excluded apps.
- Out of scope: images and files, sync, the App Store.

## Environment

- The development Mac is an Intel Mac with macOS 13.7 and Xcode 15.1 (Swift 5.9). Never update its OS.
- The app must run on macOS 13 and newer, on Intel and Apple Silicon. Newer systems and Apple Silicon can only be tested in CI.
- `MainActor.assumeIsolated` is not available for macOS 13 with this SDK: use `Task { @MainActor in }`.
- There is no Apple Developer certificate: builds are signed ad hoc and not notarized.
