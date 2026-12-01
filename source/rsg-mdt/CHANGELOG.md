# Changelog

All notable changes to rsg-mdt. Newest first.

## 3.1.4

### Fixed
- The 14 default charge templates were added again every time the automatic database setup ran. They are now added only when `mdt_charge_templates` is empty. Re-importing `sql/mdt.sql` no longer duplicates them either. No schema changes.
- Existing duplicates are not removed automatically. See `sql/cleanup_duplicate_charges.sql` (optional, back up first).

## 3.1.3

### Fixed
- Automatic database setup no longer reads `sql/mdt.sql` while running, so a missing or empty file no longer stops it. The definitions are now in `server/database.lua`; the `.sql` file is for manual installs only. No schema changes.

## 3.1.2

### Security
- `RSGCore:Server:PlayerLoaded` and `RSGCore:Server:OnJobUpdate` were registered as net events, which let any client trigger those core events for every resource. They are now server-only handlers.

### Fixed
- Law roles now refresh when a player's job changes (the job update handler read the wrong player id).

## 3.1.1

### Added
- Automatic database setup: `server/database.lua` runs `sql/mdt.sql` on start (tables plus default roles and charge templates, all `IF NOT EXISTS` / `INSERT IGNORE`). `Config.AutoDatabase = false` keeps the manual import.

### Documentation
- `DOCS.md`: added a generated technical reference (dependencies, database, configuration, exports, callbacks, events, commands, items, locales) with code examples, read straight from the source.
