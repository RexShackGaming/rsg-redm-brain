# rsg-searchprops 3.0.0

Players target a prop (crate, barrel, chest, trunk, cupboard, trash bin...) and search it. A successful search pays cash or gives an item. Searched props are locked for a configurable time, saved in the database.

Dependencies: `rsg-core`, `rsg-inventory`, `rsg-target`, `oxmysql`. No ox_lib.

Full technical reference: [DOCS.md](DOCS.md)

## Features
- Target any prop listed in `Config.Props` with rsg-target
- Search scenario with a cancellable rsg-core progress bar
- Loot tables per prop type: weighted cash or item rewards, success chance per table
- Per-prop cooldown (saved in the database, survives restarts) and per-player cooldown
- Only one player can search a prop at a time; once searched, the target shows "Already searched" for everyone
- Props can't be re-searched by reporting them at a slightly different position (`Config.PropSpacing`)
- Hourly search cap per character (`Config.MaxSearchesPerHour`)
- Everything is validated on the server (distance, timing, cooldowns, rewards)
- Tables are built automatically; manual install stays available

## Installation
1. Put `rsg-searchprops` in your resources folder.
2. Add `ensure rsg-searchprops` to `server.cfg` after `rsg-core`, `rsg-inventory`, `rsg-target` and `oxmysql`.
3. The table `rsg_searchprops_searched` is created automatically on first start. To install manually, set `Config.AutoDatabase = false` and import `install.sql`.
4. Check the item names in `Config.Loot` exist on your server. Unknown items are skipped and a warning is printed to the server console on start.

## Configuration
| Option | Default | Description |
|---|---|---|
| `Config.AutoDatabase` | `true` | Build the database table automatically (false = import `install.sql`) |
| `Config.VersionCheck` | `true` | Check GitHub for a newer version on start |
| `Config.PropSpacing` | `1.5` | Props closer than this count as the same prop |
| `Config.MaxSearchesPerHour` | `30` | Finished searches per character per hour (0 = no limit) |
| `Config.SearchDistance` | `2.0` | Target distance |
| `Config.ServerDistanceTolerance` | `3.0` | Extra distance the server allows |
| `Config.SearchTime` | `6000` | Search duration (ms) |
| `Config.PlayerCooldown` | `10` | Seconds between searches per player |
| `Config.PropCooldown` | `3600` | Seconds before the same prop can be searched again |
| `Config.Scenario` | `WORLD_HUMAN_CROUCH_INSPECT` | Scenario played while searching |
| `Config.SuccessChance` | `65` | Default success chance (%) when a loot table has none |
| `Config.Props` | see file | Searchable models and their loot table |
| `Config.Loot` | see file | Loot tables with weighted money/item entries |

## How to use
Walk up to a configured prop, target it and choose **Search**. Stay still while the progress bar runs. Moving, dying or cancelling stops the search and the prop stays searchable.

## Adding props and loot
```lua
Config.Props.p_crate01x = { loot = 'crate' }
Config.Loot.crate = {
    successChance = 65,
    entries = {
        { type = 'money', weight = 35, min = 0.50, max = 3.00 },
        { type = 'item',  weight = 20, name = 'bread', min = 1, max = 2 },
    },
}
```
Verify model names before adding them (for example in femga/rdr3_discoveries `objects/object_list.lua`).

## Languages
en, de, el, es, fr, ja, nl, pl, pt-br, ro, ru, zh-cn, zh-tw. Set with `setr rsg:locale de`.

## License
GPL-3.0-or-later. See [LICENSE](LICENSE).

Support: https://rexshack.tebex.store
