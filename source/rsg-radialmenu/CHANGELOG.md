# Changelog

All notable changes to rsg-radialmenu. Newest first.

## 3.3.1

### Fixed
- **Slower movement after going back to the normal walk:** the `normal` and `angry` styles forced the generic `default` loco archetype (an NPC archetype that walks and runs slower than the player's own). Every style change now clears the archetype and motion type first (`_CLEAR_PED_DESIRED_LOCO_FOR_MODEL`, `_CLEAR_PED_DESIRED_LOCO_MOTION_TYPE`), and `normal` only clears, so the player gets their original speed back. `Config.Walkstyles` entries accept `false` for "keep the ped's own default".
- **Medic emergency button alerted lawmen:** it was sent through `rsg-lawman:server:lawmanAlert`. It now goes to the new server event `rsg-radialmenu:server:medicEmergency`, which checks the caller's job and cooldown, builds the message itself and sends it to every other on-duty medic with a notification and a map blip. New `Config.EmergencyBlipTime` and locale key `emergency_blip` in all 11 languages.

### Documentation
- `DOCS.md` rewritten to the 14-section standard; generated technical reference removed.

## 3.3.0

### Added
- **Rebindable key in tap mode:** with `Config.HoldToOpen = false` the menu key is registered through rsg-core `RegisterKey`, so players can rebind it in the game's key settings. New `Config.UseKeyMapping` and locale key `key_open` in all 11 languages. Hold mode is unchanged and still polls `Config.Keybind`, because the NUI detects the key release by name.

### Changed
- Requires rsg-core 3.5.0 or newer for the rebindable key.

## 3.2.1

### Documentation
- `DOCS.md`: added a generated technical reference (dependencies, database, configuration, exports, callbacks, events, commands, items, locales) with code examples, read straight from the source.
