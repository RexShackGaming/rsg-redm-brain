# Changelog

All notable changes to rsg-loading. Newest first.

## 3.0.7

### Changed
- `auto_close_seconds` now defaults to `0`, so slow connections are not cut off.
- The footer shows the server name; the top bar shows the player count only. Locale key `ui_footer_resource_name` is now `ui_footer_name`.
- The ready state stays visible for 1.2 seconds (needs rsg-character 3.5.1 at session start).
- Below 1200px wide the news panel moves under the main panel instead of being hidden.
- Added copyright headers.

## 3.0.6

### Fixed
- A screen that closed before its files loaded no longer starts tips, particles or music afterwards.
- The progress bar no longer jumps backwards when real progress arrives.
- Fireworks stop when the screen closes, and rockets now glow in their own colour.
- An unterminated `[[ ]]` string in `config.lua` can no longer hang the screen.
- The music hint only shows when the music file can play.

### Removed
- `client/client.lua` and `Config.CloseOnPlayerLoaded`: rsg-core already closes the screen on player load.
- Unused and duplicate JavaScript and CSS.

### Changed
- Added the GPL-3.0-or-later manifest entry and License sections.

## 3.0.5

### Changed
- Background images are now WebP: default paths in `config.lua` and `html/config.json` point to the `.webp` files.
- README.md and DOCS.md updated to match.

## 3.0.4

### Documentation
- `DOCS.md`: added a generated technical reference (dependencies, database, configuration, exports, callbacks, events, commands, items, locales) with code examples, read straight from the source.
