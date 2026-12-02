# Changelog

All notable changes to rsg-lumberjack. Newest first.

## 3.3.3

### Fixed
- The chop authorisation callback could hang forever if the server never answered; it now times out after 5 s and releases the busy state.
- Carry animation loop now follows the current player ped (respawn/model change).
- Planting heading is rejected if it is NaN/infinite.

### Changed
- Database schema moved to `server/database.lua` (with `install/database.sql` kept in sync).
- Resource stop now also removes the wild-tree and wagon target options and the sell-point blips.
- Wagon log count clamping shared between state-bag handler and periodic pass.

### Removed
- Unused locale keys `chop_log_label`, `chop_tree_label`, `planting_label`, `watering_label` (all 11 languages).

### Licence
- `license 'GPL-3.0-or-later'` in the manifest, GPL headers on source files, License sections in README.md and DOCS.md.

## 3.3.2

### Changed
- Removed the rsg-core progress bar from chopping, planting and watering. Actions now run as timed animations (axe prop kept) with controls disabled; the 3D tree growth bar is unchanged.

## 3.3.1

### Added
- `Config.AutoDatabase` (default `true`): the database tables are built automatically on start. Set it to `false` to skip the auto-build and import the bundled SQL file manually instead.

### Documentation
- `DOCS.md`: added a generated technical reference (dependencies, database, configuration, exports, callbacks, events, commands, items, locales) with code examples, read straight from the source.
