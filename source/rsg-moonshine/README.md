# rsg-moonshine

Version 3.0.0. Player-placed copper moonshine stills for the RSG Framework: pick a recipe, load the hopper, feed the firebox, then bottle the result.

Requires `rsg-core`, `rsg-inventory`, `rsg-target`, `rsg-gizmo` and `oxmysql`. See [DOCS.md](DOCS.md) for technical details.

## Features
- Place a still anywhere on dry ground with rsg-gizmo (limit per character, minimum spacing between stills)
- 12 recipes, all editable in the config
- Hopper holds up to 10 batches of each ingredient
- Wood or coal firebox. Fuel only burns while a batch is cooking
- Brewing runs in real time, including across restarts
- Smoke and fire effects while brewing
- One empty jug is needed for each bottle collected
- Movable menu that remembers its position
- Only the owner sees the "Check Still" target and can use the still

## Installation
1. Copy `rsg-moonshine` into your resources folder.
2. Add the items from `installation/shared_items.lua` to `rsg-core/shared/items.lua`, skipping any you already have, and add their images to `rsg-inventory/html/images/`.
3. Add `ensure rsg-moonshine` to `server.cfg` after its dependencies.
4. The database table is created and upgraded automatically on start. For a manual install, set `Config.AutoDatabase = false` and import `installation/rsg-moonshine.sql`.

### Upgrading from an earlier build
With `Config.AutoDatabase = true` there is nothing to do. For a manual install, run:
```sql
ALTER TABLE `rsg_moonshine_stills` ADD COLUMN `fuel_mix` LONGTEXT DEFAULT NULL;
```
Fuel already in a firebox before the update is refunded as the first fuel in `Config.Fuels` (wood by default).

## How to use
1. Use the `moonshine_still` item, position the still and confirm.
2. Target the still and choose **Check Still**.
3. Pick a recipe, load ingredients and add fuel.
4. When bottles are in the tank, bring empty jugs and choose **Bottle & Collect**. If you can't carry them all, you collect as many as fit.
5. **Pack Up Still** works once the hopper, pot and tank are empty. Whole unburned fuel items are returned in the type you loaded. Part-burned fuel, and fuel you can't carry, is lost.

Drag the menu by its title bar to move it. The position is remembered on your PC, and double-clicking the title bar centres it again.

In the menu, press Enter in an amount box to load or add it, and Esc to close. If the cursor ever gets stuck, run `moonshine_unfocus` in the F8 console.

## Configuration (`shared/config.lua`)
| Option | Default | Description |
|---|---|---|
| `AutoDatabase` | `true` | Create and upgrade the table on start |
| `StillItem` | `moonshine_still` | Usable item that places a still |
| `StillProp` | `mp001_p_mp_still02x` | Still prop model |
| `MaxStills` | `2` | Stills per character |
| `MinStillDist` | `10.0` | Minimum distance between stills |
| `InteractDist` | `3.0` | Maximum distance for still actions |
| `PlaceDist` | `5.0` | Maximum placement distance (rsg-gizmo allows a small margin on the server) |
| `SpawnDist` | `120.0` | Prop spawn range |
| `SyncDist` | `200.0` | Range in which a player is told about a still |
| `MaxBatches` | `10` | Hopper capacity in batches |
| `EmptyJug` | `moonshine_jug_empty` | Jug used for each bottle |
| `OutputCap` | `50` | Output tank size |
| `TickInterval` | `15` | Seconds between server brewing ticks |
| `ImagePath` | rsg-inventory images | Item image path for the menu |
| `AllowPushToTalkWhileOpen` | `true` | Keep push-to-talk working in the menu |
| `PushToTalkControls` | push to talk | Controls left enabled while the menu is open |
| `Fuels` | wood 300s, coal 900s | Fuel items and burn time. Listed order is burn order |
| `MaxFuel` | `7200` | Firebox capacity in seconds |
| `BrewFx` | enabled | Smoke and fire particle effects |
| `Recipes` | 12 recipes | `key`, `label`, `time`, `ingredients`, `output` |

Recipe names come from the `recipe_<key>` locale entry, falling back to `label`.

## Locales
`en`, `de`, `el`, `es`, `fr`, `ja`, `nl`, `pl`, `pt-br`, `ro`, `ru`. Set the language with `setr rsg:locale <code>`.

Support: https://rexshack.tebex.store
