<p align="center"><img src="docs/icon.png" width="128" alt="Clipline icon" /></p>

<h1 align="center">Clipline</h1>
<p align="center"><b>Clipboard history for your Mac.</b><br/>A tiny native menu bar app that remembers what you copy, free and open source.</p>

<p align="center">
  <a href="../../releases/latest"><b>⬇️ Download</b></a> ·
  <a href="https://tikacrazy.github.io/clipline/">🌐 Website</a> ·
  <a href="../../issues">🐛 Report a bug</a> ·
  <a href="../../issues">💡 Request a feature</a>
</p>

<p align="center">
  <img src="https://img.shields.io/badge/version-1.0.0-10B981?style=flat-square" alt="version 1.0.0" />
  <img src="https://img.shields.io/badge/macOS-14%2B-111827?style=flat-square&logo=apple" alt="macOS 14+" />
  <img src="https://img.shields.io/badge/Apple%20Silicon%20%2B%20Intel-universal-0EA5E9?style=flat-square" alt="Universal" />
  <img src="https://img.shields.io/badge/license-MIT-22C55E?style=flat-square" alt="MIT license" />
</p>

<p align="center"><img src="docs/screenshot.png" width="560" alt="Clipline's history window: search box and a list of copied text, images and files" /></p>

## Why Clipline?

The Mac clipboard holds one thing. Copy something new and the last thing is gone. (macOS 26 adds a short clipboard history to Spotlight, but it keeps items for only 8 hours and has to be turned on.)

Clipline keeps the things you copy, text, links, images and files, and brings any of them back with one shortcut: press **⌃⌥V**, type a few letters, press **↩**, and it is pasted where you were typing.

It is written in plain Objective-C and AppKit, stays in the menu bar, and keeps everything on your Mac.

## ✨ Features

- **Everything you copy**: text, links, images (screenshots too) and files from Finder. Copying the same thing again moves it to the top instead of adding it twice.
- **One shortcut, anywhere**: ⌃⌥V opens the history in the middle of the screen, over any app. Other shortcuts (such as ⇧⌘V) can be picked in Settings.
- **Search as you type**, then **↩ to paste** into the app you were using, or **⌘1–9** for the first nine items.
- **Pin** the snippets you use often (⌘P). Pinned items stay on top and are never removed.
- **Recent items in the menu bar** too, for a paste with the mouse.
- **Passwords are skipped**: copies from 1Password, Bitwarden, Apple Passwords, Keychain Access and other password managers, and anything an app marks as secret, are never saved.
- **Pause recording** whenever you like, **clear the history** (pinned items stay), choose how many items to keep (50 to 1000).
- **Settings window**, launch at login and a daily **update check** (can be turned off).
- **7 languages**: English, Vietnamese, Spanish, French, German, Japanese and Simplified Chinese. The UI follows your macOS language, or pick one in Settings.

## 📋 Requirements

- macOS 14 Sonoma or later, on Apple Silicon or Intel
- **Accessibility** permission, only if you want Clipline to paste for you (it presses ⌘V). Without it, choosing an item copies it and you press ⌘V yourself.
- To build from source: Xcode Command Line Tools (`xcode-select --install`)

## 🚀 Installation

### Download (recommended)

1. Download `Clipline-x.y.z.zip` from the [latest release](../../releases/latest) and unzip it.
2. Move **Clipline.app** to your **Applications** folder.
3. Open it. Clipline is free and not notarized by Apple, so the first time macOS may say it can't verify the developer. Go to **System Settings → Privacy & Security** and click **Open Anyway**, or run:
   ```bash
   xattr -dr com.apple.quarantine /Applications/Clipline.app
   ```
   Stuck? The [step-by-step guide](https://github.com/tikacrazy/tikacrazy/blob/main/help/install-mac-apps.md) ([Tiếng Việt](https://github.com/tikacrazy/tikacrazy/blob/main/help/install-mac-apps.vi.md)) explains every message macOS shows, and why it may ask for your password.
4. Press **⌃⌥V** and pick an item. The first time, Clipline asks for **Accessibility** access so it can paste for you: click **Open Accessibility Settings** and turn on Clipline.

On first launch Clipline turns on **Launch at Login**, so your history keeps growing after a restart. You can turn this off in the menu or in Settings.

### Homebrew

```bash
brew tap tikacrazy/tap
brew trust tikacrazy/tap        # newer Homebrew versions ask you to trust third-party taps once
brew install --cask clipline
```

### Build from source

```bash
git clone https://github.com/tikacrazy/clipline.git
cd clipline
make install      # builds a universal app and installs it to /Applications
```

| Command | What it does |
|---|---|
| `make` | Build `build/Clipline.app` |
| `make run` | Build and launch from the build folder |
| `make install` / `make uninstall` | Install to or remove from `/Applications` |
| `make dist` | Build a release zip in `dist/` |
| `make version` | Print the current version |

## 🧭 Usage

| Key | In the history window |
|---|---|
| ⌃⌥V | Open or close the history (from any app) |
| Type | Search |
| ↑ ↓ | Choose an item |
| ↩ | Paste it into the app you were using |
| ⌘↩ | Copy it without pasting |
| ⌘1 … ⌘9 | Paste one of the first nine items |
| ⌘P | Pin or unpin |
| ⌘⌫ | Delete the item |
| esc | Clear the search, then close |

You can also click an item, right-click it for more, or pick one of the recent items from the **clipboard icon** in the menu bar.

## 🗑 Uninstall

1. Choose **Quit Clipline** from the menu, then delete `/Applications/Clipline.app`.
2. Delete your history: `~/Library/Application Support/Clipline`.
3. Optionally remove Clipline from **System Settings → Privacy & Security → Accessibility** and from **General → Login Items**.

## 🔒 Privacy

The clipboard can hold anything, so Clipline is careful with it:

- Your history is saved only on your Mac, in `~/Library/Application Support/Clipline`, a folder only your user account can read. Clipline never uploads it.
- Copies from password managers and anything marked as secret ([nspasteboard.org](http://nspasteboard.org) types) are skipped. You can also pause recording from the menu.
- The Accessibility permission is used only to press ⌘V for you after you choose an item.
- Its only network request is the update check: once a day it asks `api.github.com` for the latest Clipline release, without sending anything about you or your Mac. You can turn it off in Settings.

## 🛠 Project structure

```
src/                  Objective-C sources
  AppDelegate.m       Menu bar menu, shortcut, pasting an item
  ClipStore.m         Watches the clipboard, keeps and saves the history
  HistoryPanel.m      The history window with search
  Paster.m            Presses ⌘V (needs Accessibility)
  SettingsWindowController.m  The Settings window
  HotkeyManager.m     The global shortcut
  UpdateChecker.m     Daily check for a new GitHub release
Resources/            App icon and localizations
scripts/              Icon rendering and release scripts
build.sh, Makefile    Build without Xcode
```

## 🤝 Contributing

Issues and pull requests are welcome. The non-English translations other than Vietnamese were machine-assisted, so corrections from native speakers are very welcome.

To release a new version, add a section to `CHANGELOG.md` and run `scripts/release.sh 1.2.0 --publish`. It builds the app on your Mac, then pushes and creates the GitHub release (with the [GitHub CLI](https://cli.github.com)).

## 🧠 How it was built

Clipline was designed and tested by me, with an AI assistant (Claude) writing much of the code.

Sister apps: [Taskline](https://github.com/tikacrazy/taskline), a Windows-style taskbar, [Menuline](https://github.com/tikacrazy/menuline), which hides the menu bar icons you don't need, and [Crispline](https://github.com/tikacrazy/crispline), for sharp text on external displays.

## ⭐ Support

Clipline is free. If it saves you from copying the same thing twice, give the repo a ⭐, report bugs or share it with a friend. It really helps.

## 📄 License

[MIT](LICENSE) © 2026 Tika Crazy

<sub>Apple, Mac and macOS are trademarks of Apple Inc. Clipline is an independent project and is not affiliated with or endorsed by Apple.</sub>
