# rsg-searchprops 3.0.0 - Technical Documentation

## Summary
Lets players search world props (crates, barrels, chests, trunks, furniture, trash bins) for cash or items. The player targets a prop with rsg-target, a progress bar runs, and the server rolls a reward from a loot table in config. The server owns every decision: reservation, timing, distance, cooldowns and rewards. Searched props are saved in the database so cooldowns survive restarts.

| | |
|---|---|
| Version | 3.0.0 |
| Dependencies | rsg-core, rsg-inventory, rsg-target, oxmysql |
| Optional | None |
| Database tables | `rsg_searchprops_searched` |
| Exports | None |
| Commands | None |
| Interface | rsg-target option, rsg-core progress bar and notifications (no NUI) |

## Contents
1. [Installation](#1-installation)
2. [Architecture](#2-architecture)
3. [How it works](#3-how-it-works)
4. [Configuration](#4-configuration)
5. [Items and commands](#5-items-and-commands)
6. [Exports](#6-exports)
7. [Events and callbacks](#7-events-and-callbacks)
8. [Data and database](#8-data-and-database)
9. [Security](#9-security)
10. [Integration examples](#10-integration-examples)
11. [Localisation](#11-localisation)
12. [Server owner how-tos](#12-server-owner-how-tos)
13. [Troubleshooting](#13-troubleshooting)
14. [Known limitations](#14-known-limitations)

## 1. Installation
1. Place the resource in your resources folder and add `ensure rsg-searchprops` after `rsg-core`, `rsg-inventory`, `rsg-target` and `oxmysql`.
2. Database: with `Config.AutoDatabase = true` (default) the table is created on start from `server/database.lua`. For a manual install set it to `false` and import `install.sql`.
3. No items or images are added by this resource. Loot uses items that must already exist in rsg-core shared items.

## 2. Architecture
| File | Side | Purpose |
|---|---|---|
| `fxmanifest.lua` | - | Manifest, dependencies, locale files |
| `shared/config.lua` | Shared | All settings, searchable props and loot tables |
| `shared/shared.lua` | Shared | `SearchProps.PropKey(model, x, y, z)` used by client and server |
| `client/client.lua` | Client | rsg-target option, search flow, progress bar, searched-prop sync |
| `server/database.lua` | Server | Table definition and `SearchProps.EnsureDatabase()` |
| `server/server.lua` | Server | Callbacks, validation, loot roll, persistence, cleanup |
| `locales/*.json` | Shared | 13 languages |
| `install.sql` | - | Manual install only, same schema as `database.lua` |

## 3. How it works
1. The client registers every model in `Config.Props` with `exports['rsg-target']:addModel`. The search option shows when the player is on foot, alive and the prop is not known to be searched; otherwise an "Already searched" option explains why.
2. On select, the client calls `rsg-searchprops:server:startSearch` with the model name and prop coords. The server checks the player, model, coords, cooldowns, distance and that nobody else holds the prop, then reserves it and answers `'ok'`. A prop counts as taken or searched when another searched prop or active search is within `Config.PropSpacing`.
3. The client turns to face the prop and runs the progress bar with `Config.Scenario` for `Config.SearchTime` ms.
4. If it completes, the client fires `rsg-searchprops:server:finishSearch`. If it is cancelled, it fires `rsg-searchprops:server:cancelSearch` and the reservation is released.
5. On finish the server checks a reservation exists, that at least 80% of `Config.SearchTime` has passed and that the player is still near the prop. It then marks the prop searched (even when nothing is found), saves it, syncs it to all clients, and rolls the result.
6. Roll: success chance (loot table `successChance`, else `Config.SuccessChance`), then one entry is picked by weight. Money pays cash through `AddMoney('cash', ...)`; items go through `CanAddItem` then `AddItem`.
7. A 30 second loop removes expired props from memory and the database and tells clients; it also frees reservations older than `SearchTime + 15s`.

A prop is identified by `model:x:y:z` with coordinates rounded to 0.5 units. Spacing and the hourly cap make re-searching by shifting the reported position impractical.

## 4. Configuration
| Option | Default | Description |
|---|---|---|
| `Config.AutoDatabase` | `true` | Create the table automatically. `false` = import `install.sql` |
| `Config.VersionCheck` | `true` | Check GitHub for a newer version on start |
| `Config.PropSpacing` | `1.5` | Props closer than this count as the same prop |
| `Config.MaxSearchesPerHour` | `30` | Finished searches per character per hour (0 = no limit) |
| `Config.SearchDistance` | `2.0` | Target distance, also the base server distance check |
| `Config.ServerDistanceTolerance` | `3.0` | Extra distance the server allows |
| `Config.SearchTime` | `6000` | Search duration in ms |
| `Config.PlayerCooldown` | `10` | Seconds between finished searches per player |
| `Config.PropCooldown` | `3600` | Seconds before the same prop can be searched again |
| `Config.Scenario` | `WORLD_HUMAN_CROUCH_INSPECT` | Scenario played during the search |
| `Config.SuccessChance` | `65` | Default success chance in percent |
| `Config.Props` | 15 models | `[model] = { loot = '<table>' }` |
| `Config.Loot` | 6 tables | `[name] = { successChance?, entries = {...} }` |

Loot entries: `{ type = 'money', weight, min, max }` (dollars, cents allowed) or `{ type = 'item', weight, name, min, max }`.

## 5. Items and commands
No items are created and no items are consumed. Reward items used by the default config (all present in rsg-core shared items): `bread`, `canned_beans`, `water`, `resource_rope`, `matchbox`, `apple`, `jerky_meat`, `resource_salt`, `resource_gold_nugget`, `cigarettes`, `outlaw_pocketwatch`, `outlaw_signet_ring`, `bandage`, `resource_cloth`, `resource_string`, `coffee`, `tea`, `sugar`. Cash is paid with `AddMoney`, not as an item.

No commands and no key bindings. The interaction is an rsg-target option named `rsg_searchprops:search`.

## 6. Exports
None. This resource has no exports.

## 7. Events and callbacks
| Name | Direction | Arguments | Notes |
|---|---|---|---|
| `rsg-searchprops:server:getSearched` (callback) | client to server | none | Returns an array of searched prop keys, or nil until the database has loaded (the client retries) |
| `rsg-searchprops:server:startSearch` (callback) | client to server | `model` string, `coords` `{x,y,z}` | Returns one string: `ok`, `invalid`, `busy`, `slow`, `limit`, `far`, `searched` or `taken`. Each failure matches an `err_*` locale key |
| `rsg-searchprops:server:finishSearch` | client to server | none | Internal. Ignored unless a reservation exists and timing and distance pass |
| `rsg-searchprops:server:cancelSearch` | client to server | none | Internal. Releases the caller's reservation |
| `rsg-searchprops:client:setSearched` | server to client | `keys` string[], `state` boolean | Internal. Updates which props show as searched |

Other resources should not call the internal events.

## 8. Data and database
Table `rsg_searchprops_searched`:

| Column | Type | Description |
|---|---|---|
| `prop_key` | VARCHAR(100) PK | `model:x:y:z` (rounded to 0.5) |
| `model` | VARCHAR(64) | Model name |
| `searched_by` | VARCHAR(50) | Citizen ID of the last searcher |
| `expires_at` | INT UNSIGNED | Unix time when the prop can be searched again (indexed) |

Rows are loaded on start, written on every finished search and deleted when expired. No server KVP is used.

## 9. Security
The server checks:
- The player exists and the database has loaded.
- The model exists in `Config.Props` and the coords are valid numbers.
- Distance at start and again at finish (`SearchDistance + ServerDistanceTolerance`).
- Per-character cooldown and hourly cap (kept by citizen ID, so reconnecting does not reset them), one active search per player, one searcher per area, and the prop cooldown.
- Searched or in-use props within `Config.PropSpacing` block a new search.
- The player is alive at start and finish.
- A reservation exists and at least 80% of the search time has passed before finishing.
- Rewards come only from server config. The client never sends amounts, items or results.
- `CanAddItem` before `AddItem`; items missing from shared items are skipped.

Not fully covered: the server cannot see world props, so prop coords come from the client. A player could report fake props near them. Distance, spacing, the per-character cooldown and the hourly cap limit how much this yields.

## 10. Integration examples
Add a new prop type (in `shared/config.lua`):
```lua
Config.Props.p_chest02x = { loot = 'chest' }
```
Make a rare loot table:
```lua
Config.Loot.treasure = {
    successChance = 30,
    entries = {
        { type = 'money', weight = 70, min = 20.00, max = 60.00 },
        { type = 'item',  weight = 30, name = 'resource_gold_nugget', min = 1, max = 3 },
    },
}
Config.Props.p_trunk02x = { loot = 'treasure' }
```

## 11. Localisation
`locales/` contains en, de, el, es, fr, ja, nl, pl, pt-br, ro, ru, zh-cn and zh-tw with identical keys. Set the language with `setr rsg:locale <code>`. `en.json` is the master file.

## 12. Server owner how-tos
- Change how often a prop can be searched: `Config.PropCooldown` (seconds).
- Make searches faster or slower: `Config.SearchTime` (ms).
- Reset all searched props: stop the resource, run `TRUNCATE TABLE rsg_searchprops_searched;`, start it again.
- Stop a prop type being searchable: remove it from `Config.Props`.

## 13. Troubleshooting
| Problem | Cause / fix |
|---|---|
| No target option on a prop | Model not in `Config.Props`, `rsg-target` not started before this resource, or the prop is marked searched |
| "unknown item" warning on start | An item in `Config.Loot` is missing from rsg-core shared items; fix the name |
| "database error" in console | oxmysql not started or no rights; check the connection or import `install.sql` with `Config.AutoDatabase = false` |
| Search always says too far | Prop is further than `SearchDistance + ServerDistanceTolerance` from the server-side player position |
| Props reset after restart | Table missing or the database errored; check the start-up console lines |

## 14. Known limitations
- Not run in game. Syntax was checked only; the rsg-core `ProgressBar` options and rsg-target `addModel` / `removeModel` calls follow the documented ox_lib / ox_target compatible signatures and should be tested in game.
- Props within `Config.PropSpacing` of each other count as one, so tightly packed props may need a smaller value.
- The searched list is sent to a client when it loads; a client that joins mid-search can still try and will be refused by the server.

Support: https://rexshack.tebex.store
