# rsg-beekeeper 3.2.0 - Technical Documentation

## Summary
rsg-beekeeper lets players place beehives, add a queen bee, keep the colony fed and watered, and harvest honeycomb and beeswax. Full hives show a bee swarm that stings nearby players unless calmed with a smoker. All hive state, item changes and timers are handled by the server and saved in the database. See [README.md](README.md) for installation and player instructions.

| | |
|---|---|
| Version | 3.2.0 |
| Dependencies | `rsg-core`, `rsg-inventory`, `rsg-target`, `rsg-gizmo`, `oxmysql` |
| Optional | Discord webhooks |
| Database tables | `rsg_beehives` |
| Exports | None |
| Commands | `/beehivewebhook` (ACE restricted) |
| Interface | NUI management panel, rsg-target on hive models |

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
1. Place `rsg-beekeeper` in your resources, keeping its `stream/` folder.
2. Add the entries from `installation/items.lua` to `rsg-core/shared/items.lua`, if not already there.
3. Copy `installation/images/` into `rsg-inventory/html/images/`.
4. Make sure `bucket` and `fullbucket` exist in your shared items.
5. Start it after its dependencies:
```cfg
ensure rsg-beekeeper
```
6. The table is created on start. For a manual install set `Config.AutoDatabase = false` and import `install.sql`.

## 2. Architecture
| File | Side | Purpose |
|---|---|---|
| `fxmanifest.lua` | - | Manifest and hive `ytyp` registration |
| `shared/config.lua` | shared | All settings |
| `client/client.lua` | client | Hive streaming, swarm effects, stings, placement, target, NUI bridge |
| `server/server.lua` | server | Database build, usable items, hive actions, upkeep and timers |
| `server/webhook.lua` | server | Queued Discord logging and test command |
| `server/versionchecker.lua` | server | Console version check |
| `html/` | NUI | Management panel |
| `stream/` | client | Beehive assets |
| `locales/*.json` | shared | Player-facing text |
| `install.sql` | - | Manual schema |
| `installation/` | - | Item entries and images |

## 3. How it works
### Hive lifecycle
```
item used -> placed (empty) -> queen added (growing) -> full colony (upkeep + honey)
                  ^                                          |
                  +------------- health reaches 0 -----------+
```

### Placement
Using a hive item opens rsg-gizmo (heading only, no interiors or water). The server checks distance, spacing (`minHiveSpacing`) and `maxHivesPerPlayer`, removes the item, then saves the hive. The item is refunded if the insert fails.

### Population
Population is not stored. It is calculated from `activated_at`:
```lua
population = math.min(max, math.floor(elapsed / growthIntervalSeconds) * beesPerInterval)
```
With the defaults (200 bees, 5 per 60 s) a colony is full after **40 minutes**. Growth continues while the server is off.

### Upkeep and honey
Every `tickIntervalSeconds` (default 300) one SQL `UPDATE` processes all **full** active hives:
- Food and water drop by their decay values (not below 0).
- If both are above 0 after decay, health rises by `healthRegenPerTick` and honey by `honeyPerTick` (both capped at 100).
- Otherwise health drops by `healthDecayPerTick`.
- At 0 health the colony and queen die. The hive stays, reset to empty.

Growing colonies use no food or water. With the defaults and a constantly fed colony, honey takes 20 ticks (100 minutes of server uptime). Food and water each last 19 ticks with a value above 0 from 100%, reaching 0 on the 20th. Ticks do not run while the server is off.

### Feeding
- Only full colonies can be topped up, and not when the value is already 100.
- One `beefood` adds `foodPerItem`.
- A `fullbucket` has several uses. Each use adds `waterPerItem`; remaining uses are stored in metadata. After the last use, `waterReturnItem` is given if it exists in the shared items.

### Harvest
Only the owner can harvest, at 100% honey, while carrying `honey_scrapper` (not consumed) and with room for both rewards. Honey resets to 0.

### Smoker and stings
- Using `beesmoker` calms the closest active hive in range if it is full and not already calm, for `calmDurationSeconds`.
- Each success spends one use. The smoker is removed after the last.
- An angry full hive within `dangerRadius` deals `damageAmount` every `damageIntervalMs`, never below `minHealthFraction` of maximum health. Only one hive stings per interval.
- Calm time is saved in `smoked_until` and its expiry timer is restored on start.

### Pickup
Only the owner can pick up a hive. A living colony also returns its queen. With `blockPickupWithHoney`, pickup is refused while honey is ready.

### Streaming
The client creates hive entities only within `renderDistance`, checked once per second.

## 4. Configuration
All options are in `shared/config.lua`.

### General
| Option | Default | Description |
|---|---|---|
| `Config.AutoDatabase` | `true` | Create the table on start |
| `Config.ProximityBuffer` | `3.0` | Extra metres allowed on server distance checks |
| `Config.Placement.maxDistance` | `6.0` | Player to hive placement distance |
| `Config.Placement.minHiveSpacing` | `2.0` | Minimum distance between hives |
| `Config.BeeHiveProps` | 6 entries | `{ prop, item, label, price }`. `prop` must be a string. `price` is not read by this resource |

### `Config.Beehive`
| Option | Default | Description |
|---|---|---|
| `queenBeeItem` | `'queen_bee'` | Consumed to start a colony |
| `prop` | `'bee_house_gk_1'` | Fallback model |
| `maxHivesPerPlayer` | `5` | `0` = unlimited |
| `blockPickupWithHoney` | `true` | Protect ready honey |
| `renderDistance` | `100.0` | Spawn distance (m) |
| `target.icon` / `target.distance` | `'fas fa-bug'` / `2.5` | Target option |
| `population.max` | `200` | Full colony |
| `population.growthIntervalSeconds` | `60` | Growth interval |
| `population.beesPerInterval` | `5` | Bees per interval |
| `upkeep.foodItem` / `waterItem` | `'beefood'` / `'fullbucket'` | Upkeep items |
| `upkeep.waterReturnItem` | `'bucket'` | `''` gives nothing back |
| `upkeep.waterTotalUses` | `5` | Uses when the bucket has no metadata |
| `upkeep.waterUsesKey` | `'uses'` | Metadata key |
| `upkeep.tickIntervalSeconds` | `300` | Upkeep interval |
| `upkeep.foodDecayPerTick` / `waterDecayPerTick` | `5` / `5` | % lost per tick |
| `upkeep.healthDecayPerTick` / `healthRegenPerTick` | `1` / `1` | Health per tick |
| `upkeep.foodPerItem` / `waterPerItem` | `25` / `25` | % added per use |
| `honey.harvestTool` | `'honey_scrapper'` | Required, not consumed |
| `honey.honeyCombItem` / `beeswaxItem` | `'honey_comb'` / `'beeswax'` | Rewards |
| `honey.honeyCombAmount` / `beeswaxAmount` | `2` / `1` | Reward amounts |
| `honey.honeyPerTick` | `5` | % per fed tick |
| `smoker.item` | `'beesmoker'` | Smoker item |
| `smoker.totalUses` | `20` | Uses per smoker |
| `smoker.calmDurationSeconds` | `900` | Calm duration |
| `smoker.angryPtfx` / `calmPtfx` | `'ent_amb_insect_bee_swarm'` / `'ent_amb_insect_bees'` | Effects from the `core` dictionary |
| `smoker.dangerRadius` | `4.0` | Sting range (m) |
| `smoker.damageAmount` / `damageIntervalMs` | `5` / `3000` | Sting damage and interval |
| `smoker.minHealthFraction` | `0.3` | Health floor for stings |
| `smoker.animScenario` / `animDurationMs` | `'WORLD_HUMAN_CROUCH_INSPECT'` / `4000` | `''` disables the animation |

### `Config.Webhooks`
`enabled` (default `false`), `url`, `botName`, `botAvatar`, and `events.<name>` with `enabled`, `url` (overrides the default) and `color`. Event names: `placed`, `activated`, `harvested`, `died`, `pickedup`, `test`.

## 5. Items and commands
| Item | Usable | Consumed | Metadata |
|---|---|---|---|
| `beehive_gk_1` to `beehive_gk_6` | Yes | On placement, returned on pickup | - |
| `queen_bee` | No | On adding; returned if picked up while alive | - |
| `beefood` | No | One per food top-up | - |
| `fullbucket` | Not by this resource | One use per water top-up | `uses` |
| `bucket` | Not by this resource | Returned after the last water use | - |
| `honey_scrapper` | No | Never | - |
| `beesmoker` | Yes | One use per smoke | `uses` |
| `honey_comb`, `beeswax` | No | Harvest rewards | - |

| Command | Permission | Action |
|---|---|---|
| `/beehivewebhook` | ACE `command.beehivewebhook` | Queues a test webhook (in game only) |

```cfg
add_ace group.admin command.beehivewebhook allow
```
Players manage a hive with the rsg-target option on it. There are no key bindings.

## 6. Exports
None.

## 7. Events and callbacks
These events are internal. They are listed for debugging and maintenance; other resources should not call them. No rsg-core callbacks are used.

### Client to server
All names start with `rsg-beekeeper:server:`.

| Event | Arguments | Server checks |
|---|---|---|
| `placeBeehive` | `coords, heading, prop` | Action lock, configured prop, `IsPlacementValid`, spacing, hive limit, item removal |
| `requestBeehives` | - | Player loaded, 10 s throttle |
| `getHiveInfo` | `id, isRefresh` | Player, 1 s throttle, distance |
| `addQueenBee` | `id` | Lock, distance, hive empty, has queen |
| `addHiveResource` | `id, 'food'\|'water'` | Lock, distance, full colony, below 100, has item |
| `harvestHoney` | `id` | Lock, distance, owner, honey 100, tool, space |
| `pickupBeehive` | `id` | Lock, distance, owner, honey rule, space |

### Server to client
All names start with `rsg-beekeeper:client:`.

| Event | Arguments | Target |
|---|---|---|
| `startPlacement` | `prop` | One player |
| `loadBeehives` | `list` | One player |
| `spawnBeehive` | `data` | All |
| `removeBeehive`, `beehiveActivated`, `beehiveFull`, `hiveSmoked`, `hiveCalmExpired`, `colonyDied` | `id` | All |
| `openHiveUI`, `updateHiveUI`, `actionResult` | `data` | One player |
| `hiveGone` | `id, message` | One player |
| `playSmokerAnim` | `hiveCoords` | One player |

Hive entry (`spawnBeehive`, `loadBeehives`):
```lua
{ id = 1, citizenid = 'ABC12345', x = 0.0, y = 0.0, z = 0.0, heading = 0.0,
  prop = 'bee_house_gk_1', active = false, isFull = false, isCalm = false }
```
Panel data (`openHiveUI`, `updateHiveUI`, successful `actionResult`):
```lua
{ id = 1, active = true, isOwner = true, population = 200, max = 200,
  food = 100, water = 100, health = 100, honey = 0 }
```
A failed `actionResult` is `{ id, success = false, message }`.

### NUI callbacks
`nuiReady`, `closeBeehiveUI`, `refreshHiveInfo`, `hiveAction` with `{ id, action }` where `action` is `addQueenBee`, `addFood`, `addWater`, `harvestHoney` or `pickupBeehive`. Only the open hive's ID is forwarded.

## 8. Data and database
### `rsg_beehives`
| Column | Type | Default | Notes |
|---|---|---|---|
| `id` | INT, primary key | auto | |
| `citizenid` | VARCHAR(50) | NULL | Owner (indexed) |
| `x`, `y`, `z` | FLOAT | - | Position |
| `heading` | FLOAT | 0 | |
| `active` | TINYINT(1) | 0 | Has a queen |
| `activated_at` | INT UNSIGNED | NULL | Unix time the queen was added |
| `food`, `water`, `health` | TINYINT UNSIGNED | 100 | Percent |
| `honey` | TINYINT UNSIGNED | 0 | Percent |
| `smoked_until` | INT UNSIGNED | NULL | Unix time calm ends |
| `prop` | VARCHAR(50) | `bee_house_gk_1` | Model name |
| `created_at` | TIMESTAMP | now | |

Every action writes to the database immediately. On start, growth and calm timers are rescheduled, and an active hive without `activated_at` is given the current time.

## 9. Security
- Item changes happen only on the server.
- Placement, queen, upkeep, harvest, pickup and smoker actions hold a per-player lock.
- Queen, smoker, harvest and pickup use a conditional SQL statement so two requests cannot both succeed.
- Server distance checks use the real ped position, with `ProximityBuffer` leeway.
- Metadata items are removed and re-added with new values, trying the old slot first and then any free slot.
- Stings and the smoker animation run on the client, so a modified client can ignore them.
- Anyone near a hive can add a queen, food or water. Only the owner can harvest or pick it up.

## 10. Integration examples
The resource has no exports or events for other scripts. These examples use shared systems.

### Sell or reward a hive item (server)
```lua
if exports['rsg-inventory']:CanAddItem(src, 'beehive_gk_1', 1) then
    exports['rsg-inventory']:AddItem(src, 'beehive_gk_1', 1, nil, nil, 'my-shop')
end
```
Charge the player on the server before giving it. `my-shop` is a placeholder reason.

### Count a player's hives (server, read only)
```lua
local count = MySQL.scalar.await(
    'SELECT COUNT(*) FROM rsg_beehives WHERE citizenid = ?', { citizenid })
```

### List hives that are ready to harvest (server, read only)
```lua
local ready = MySQL.query.await(
    'SELECT id, citizenid, x, y, z FROM rsg_beehives WHERE active = 1 AND honey >= 100') or {}
```
Avoid editing rows while the server is running: connected clients are not told about direct database changes.

## 11. Localisation
13 languages with JSON files in `locales/`: en, de, el, es, fr, ja, nl, pl, pt-br, ro, ru, zh-cn, zh-tw.
```cfg
setr rsg:locale de
```

## 12. Server owner how-tos
- **Add a hive style:** add an entry to `Config.BeeHiveProps`, add its item to the shared items and stream the model.
```lua
{ prop = 'my_hive_model', item = 'beehive_custom', label = 'My Bee House', price = 250 }, -- placeholders
```
- **Test quickly:** lower `population.growthIntervalSeconds` and `upkeep.tickIntervalSeconds`.
- **Enable logging:** set `Config.Webhooks.enabled = true` and a URL, restart, then run `/beehivewebhook`.

## 13. Troubleshooting
| Problem | Cause / fix |
|---|---|
| "Failed to create/verify the rsg_beehives table" | The database user may lack `CREATE`; import `install.sql` and set `Config.AutoDatabase = false` |
| Using a hive item does nothing | Check the item entry and that `rsg-gizmo` is started |
| Hives are invisible | Check `stream/` and the `DLC_ITYP_REQUEST` entry |
| Cannot add food or water | The colony is still growing, or the value is already 100 |
| Smoker does nothing useful | The closest active hive must be in range, full and not already calm |
| Panel closes | The player moved more than `target.distance + 2` m from the hive |

## 14. Known limitations
- `Config.BeeHiveProps[].price` is not used; the resource has no shop.
- `fxmanifest.lua` loads the version checker, but the config does not set `Config.VersionCheck`, so no check runs.
- Spacing is checked against saved hives only, not other world objects.
- A growing hive's population increases while the server is offline, but upkeep and honey do not.

Support: https://rexshack.tebex.store
