# Changelog

All notable changes to rsg-wardrobe. Newest first.

## 3.2.0

### Added
- **Outfit items:** **Pack** moves a saved outfit into the inventory as an `outfit_bundle` item. Using it anywhere swaps outfits: you change into the packed one and the outfit you were wearing is packed into the same item, keeping its name. **Return** moves a packed outfit back to the wardrobe. `Config.OutfitItem` options, item and image.
- **Wear** first saves your current look to the wardrobe if it isn't stored anywhere; it is blocked if the wardrobe is full.
- **Share** button on saved outfits, using rsg-character's sharing rules.
- **Rename** button on saved outfits (not the Default).
- With rsg-character 3.5.0, wardrobe furniture and cloakrooms open this menu on the Outfits tab.
- New locale keys in all 13 locale files.

### Changed
- `/wardrobe` only works next to wardrobe furniture or a cloakroom (`Config.Menu.RequireWardrobe`, on by default; `Config.Menu.RequireDistance`). Needs rsg-character 3.5.0.
- Outfit buttons sit on their own line under the outfit name.
- `rsg-inventory` is now a dependency.

### Fixed
- Outfit names are limited to 40 characters instead of 40 bytes, so accented and non-Latin names are no longer cut mid-character.

### Documentation
- `DOCS.md` rewritten in the standard 14-section layout; the generated technical reference was removed.
- Removed the claim that the menu can be dragged: the code does not do this.

## 3.1.0

### Documentation
- `DOCS.md`: added a generated technical reference (dependencies, database, configuration, exports, callbacks, events, commands, items, locales) with code examples, read straight from the source.
