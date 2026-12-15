# Changelog

All notable changes to Clipline are documented here.
The format is based on [Keep a Changelog](https://keepachangelog.com/en/1.1.0/),
and this project follows [Semantic Versioning](https://semver.org/spec/v2.0.0.html).

## [Unreleased]

## [1.0.1] - 2026-12-15

### Fixed
- Settings: when the window is scrolled, rows no longer slide under the close and minimize buttons, and the window opens at the top.

### Changed
- The Settings window shows only the close button; minimize and zoom did nothing useful there.

## [1.0.0] - 2026-12-15

First public release.

### Added
- Clipboard history for text, links, images and files, saved on your Mac only.
- History window that opens with ⌃⌥V (or another shortcut picked in Settings), with search, ↩ to paste and ⌘1–9 for the first nine items.
- Pasting straight into the app you were using, with Accessibility access. Without it, items are copied and you press ⌘V.
- Pinned items that stay on top and are never removed by the history limit.
- Recent items in the menu bar menu.
- Copies from password managers, and copies marked as secret, are never saved.
- Pause recording, clear history, and a choice of 50 to 1000 items to keep.
- Settings window with language, launch at login and update options.
- Daily update check against GitHub releases (can be turned off).
- English, Vietnamese, Spanish, French, German, Japanese and Simplified Chinese.
