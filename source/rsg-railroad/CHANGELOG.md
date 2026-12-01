# Changelog

All notable changes to rsg-railroad. Newest first.

## 3.3.1

### Fixed
- Automatic database setup no longer reads `install/rsg_railroad_full.sql` while running, so a missing or empty file no longer stops it. The definitions are now in `server/database.lua`; the `.sql` file is for manual installs only. No schema changes.

## 3.3.0

### Documentation
- `DOCS.md`: added a generated technical reference (dependencies, database, configuration, exports, callbacks, events, commands, items, locales) with code examples, read straight from the source.
