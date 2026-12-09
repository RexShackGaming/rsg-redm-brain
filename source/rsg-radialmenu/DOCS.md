# rsg-radialmenu 3.3.1 - Technical Documentation

## Summary
A themed radial menu (NUI) opened with a key, with nested submenus, job-specific actions and synced walk styles. Players use it for everyday actions (clothing, walk styles, jobs); other resources add their own entries through two client exports. The menu only ever runs entries that exist in its own Lua tree, so a modified NUI cannot trigger arbitrary events.

| | |
|---|---|
| Version | 3.3.1 |
| Dependencies | rsg-core (3.5.0+ for the rebindable tap-mode key) |
| Optional | rsg-stables, rsg-telegram, rsg-lawman, rsg-medic, rsg-wardrobe, rsg-animations (uses the walk styles) |
| Database tables | None (walk style saved in character metadata) |
| Exports | Client: `AddOption`, `RemoveOption` |
| Commands | None registered. Default entries run other resources' commands |
| Interface | NUI radial menu (`html/`) |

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
1. Place `rsg-radialmenu` in your resources folder.
2. `ensure rsg-radialmenu` after `rsg-core` (and after any resource whose events or commands the menu calls, so those exist when players use it).
3. No items, images or SQL. Font Awesome icons load from cdnjs.

## 2. Architecture
| File | Side | Purpose |
|---|---|---|
| `config.lua` | shared | Settings, walk styles, default menu tree, job menus, entry builders |
| `client/main.lua` | client | Open/close, menu building, NUI callbacks, emergency alerts, exports |
| `client/walkstyles.lua` | client | Applies the synced walk style to every nearby player's ped |
| `server/server.lua` | server | Validates, rate-limits and stores walk styles (state bag + metadata) |
| `server/versionchecker.lua` | server | Console version check |
| `html/` | NUI | SVG radial menu (`index.html`, `css/main.css`, `js/main.js`, `js/RadialMenu.js`) |
| `locales/*.json` | shared | Translations |

## 3. How it works
**Opening.** Hold mode (`Config.HoldToOpen = true`) polls `Config.Keybind` through `RSGCore.Shared.Keybinds`, opens on press and the NUI closes on release of the same key name. Tap mode opens on release; with `Config.UseKeyMapping` it registers a rebindable key `rsgradialmenu_open` through `RSGCore.Functions.RegisterKey`. The menu only opens when logged in, not dead, not handcuffed and not in the pause menu, and closes itself (checked every 250 ms) if any of those change while it is open.

**Building.** On every open: the job submenu (`Config.JobInteractions[job]`) is added or removed, `Config.MenuItems` and the dynamic options are merged in the order they were added, entries whose `canOpen` returns false are dropped, and empty submenus are hidden. Functions are stripped before the tree is sent to the NUI.

**Selecting.** The NUI sends `{ id, event }`. The client looks that pair up in its own tree, then runs `action(item)`, or by `type`: `client` → `TriggerEvent(event, item)`, `server` → `TriggerServerEvent(event, plainData)`, `command` → `ExecuteCommand(event)`, `rsgcommand` → `RSGCore:CallCommand`.

**Walk styles.**
1. Selecting a style triggers `rsg-radialmenu:client:setWalkstyle`. The client checks the key and a cooldown, applies the style locally at once, and sends the key to the server.
2. The server checks the key and `Config.WalkstyleCooldown`, sets the replicated player state bag `walkstyle` and saves it in character metadata `walkstyle`.
3. Every client applies it to that player's ped on the state bag change, and a 1.5 s catch-up loop re-applies it to players who stream in, respawn or join later.
4. Applying a style always clears the ped's loco archetype and motion type first (`_CLEAR_PED_DESIRED_LOCO_FOR_MODEL` 0x4FD80C3DD84B817B, `_CLEAR_PED_DESIRED_LOCO_MOTION_TYPE` 0x58F7DB5BD8FA2288), then sets the archetype and motion type from config when they are not `false`. `normal` only clears, which returns the ped to its own walk and full speed.
5. On character load the saved key is restored; a character without one clears the state, which resets the ped to `normal`. The own style is re-applied 2 s after `RSGCore:Client:OnPlayerLoaded`, after `rsg-radialmenu:client:reapplyWalkstyle`, and when `rsg-appearance` starts.

## 4. Configuration
| Option | Default | Description |
|---|---|---|
| `Config.Keybind` | `'F6'` | Key name from `RSGCore.Shared.Keybinds`. In tap mode with key mapping it is the default of a rebindable key |
| `Config.HoldToOpen` | `true` | `true`: hold key, release to close. `false`: tap to open |
| `Config.UseKeyMapping` | `true` | Tap mode only: rebindable key via rsg-core `RegisterKey` (rsg-core 3.5.0+). Hold mode always polls `Config.Keybind` |
| `Config.EmergencyCooldown` | `60` | Seconds between emergency button presses (client side; also enforced on the server for the medic alert) |
| `Config.EmergencyBlipTime` | `120` | Seconds the medic emergency blip stays on other medics' maps |
| `Config.WalkstyleCooldown` | `2` | Seconds between walk style changes (enforced on server and client) |
| `Config.LawJobs` | `{ vallaw, rholaw, blklaw, strlaw, stdenlaw }` | Jobs that get the law job menu and can send the lawman emergency alert |
| `Config.MedicJobs` | `{ medic = true }` | Jobs that can send the medic emergency alert, and that receive it when on duty |
| `Config.Walkstyles` | 7 styles | `key = { locoArchetype, motionType }`. `false` keeps the ped's own default. The server only accepts these keys. Defaults: `normal { false, false }`, `angry { false, 'angry' }`, `war_veteran`, `gold_panner`, `lost_man` (`lost_Man`), `murfree`, `primate` (archetype, motion type `normal`) |
| `Config.MenuItems` | table | Default menu tree: Horse, User (walk styles, jobs, address book, search player), Clothing, Fix Character, Your Info |
| `Config.JobInteractions` | table | `job name = { entries }`. Medic and every `Config.LawJobs` job by default |

Menu entry fields:

| Field | Description |
|---|---|
| `id` | Unique id (used to match NUI selections) |
| `title` | Label, use `locale('key')` |
| `icon` | Font Awesome 6 name or full class |
| `type` | `client`, `server`, `command`, `rsgcommand` |
| `event` | Event or command name |
| `shouldClose` | `false` keeps the menu open after selecting |
| `items` | Makes the entry a submenu |
| `canOpen` | Function checked every time the menu opens; empty submenus are hidden |
| `action` | Function run instead of `type`/`event` |

Builders in `config.lua`: `cmd(id, title, icon, command)`, `cl(id, title, icon, event)`, `walk(key, title)`. Keep each ring to about 10 entries and group extras into submenus.

## 5. Items and commands
- No items.
- No commands registered by this resource. Default entries run: `myjobs`, `searchplayer`, `dress`, `undress`, `hat`, `vest`, `boots`, `pants`, `gunbelt`, `mask`, `shirt`, `sleeve`, `collar1`, `collar2`, `coat`, `closedcoat`, `loadskin`, `info`, `lawbadge`, `mdt`, `medic`. An entry does nothing if its resource is not started.
- Key: `Config.Keybind` (F6). In tap mode with key mapping it can be rebound in the game key settings (`rsgradialmenu_open`).

## 6. Exports
**`exports['rsg-radialmenu']:AddOption(data, id)`** (client)
- `data` table: a menu entry (fields in section 4).
- `id` optional: reuse an id to replace that option in the same slot. Omit for a new numeric id.
- Returns the id, or nil when `data` is not a table.

**`exports['rsg-radialmenu']:RemoveOption(id)`** (client): removes a dynamic option. Unknown ids are ignored.

```lua
local id = exports['rsg-radialmenu']:AddOption({
    id = 'my_shop', title = 'Open Shop', icon = 'store',
    type = 'client', event = 'my-shop:client:open', shouldClose = true, -- placeholder event
})
exports['rsg-radialmenu']:RemoveOption(id)
```

## 7. Events and callbacks
| Event | Direction | Arguments | Notes |
|---|---|---|---|
| `rsg-radialmenu:client:onRadialmenuOpen` | fired on client | none | Menu opened |
| `rsg-radialmenu:client:onRadialmenuClose` | fired on client | none | Menu closed (also when it closes itself) |
| `rsg-radialmenu:client:setWalkstyle` | client | `key` or `{ walkstyle = key }` | Applies locally and sends to server. Client cooldown mirrors the server |
| `rsg-radialmenu:client:reapplyWalkstyle` | client | none | Re-apply own style after 2 s (call after skin or clothing reloads) |
| `rsg-radialmenu:client:noPlayers` | server → client | none | "No one nearby" notification |
| `rsg-radialmenu:client:SendLawmanEmergencyAlert` | client | none | Law job check + cooldown, sends `rsg-lawman:server:lawmanAlert` |
| `rsg-radialmenu:client:SendMedicEmergencyAlert` | client | none | Medic job check + cooldown, sends `rsg-radialmenu:server:medicEmergency` |
| `rsg-radialmenu:server:medicEmergency` | client → server | none | Internal. Checks the caller's job in `Config.MedicJobs` and `Config.EmergencyCooldown`, builds the message, sends it to every other on-duty medic |
| `rsg-radialmenu:client:medicEmergency` | server → client | `coords`, `text` | Internal. Notification + map blip for `Config.EmergencyBlipTime` seconds |
| `rsg-radialmenu:server:setWalkstyle` | client → server | `key` | Internal. Checks key in `Config.Walkstyles` and the cooldown, sets state bag and metadata |

Handled from rsg-core: `RSGCore:Client:OnPlayerLoaded`, `RSGCore:Server:PlayerLoaded`. NUI callbacks: `closeRadial`, `selectItem` (`{ itemData = { id, event } }`).

## 8. Data and database
- No tables.
- Player state bag `walkstyle` (replicated): current key or nil.
- Character metadata `walkstyle`: saved on every accepted change, restored on character load and for all online players when the resource starts.

## 9. Security
- NUI selections are matched against the client's own tree; anything else is ignored.
- `type = 'server'` entries send only plain data (strings, numbers, booleans). The target server event must check job, distance and cooldown itself.
- Walk styles: the server rejects unknown keys and rate-limits each player.
- Medic emergency: the server checks the caller's job and cooldown and builds the message; the client sends no data.
- Lawman emergency: the cooldown and job check are client-side. `rsg-lawman:server:lawmanAlert` must check the caller's job, rate limit and build the message itself.
- The menu cannot be opened, and selections are ignored, while dead, handcuffed or in the pause menu.

## 10. Integration examples
```lua
-- re-apply the walk style after your resource reloads the player's skin
TriggerEvent('rsg-radialmenu:client:reapplyWalkstyle')

-- set a walk style from another client script
TriggerEvent('rsg-radialmenu:client:setWalkstyle', 'war_veteran')

-- add an entry only visible to players with a placeholder check
exports['rsg-radialmenu']:AddOption({
    id = 'camp', title = 'Camp', icon = 'campground',
    type = 'command', event = 'camp',              -- placeholder command
    canOpen = function() return IsMyCampNearby() end, -- placeholder function
}, 'camp')
```

## 11. Localisation
Languages in `locales/`: de, el, en, es, fr, ja, nl, pl, pt-br, ro, ru, zh-cn, zh-tw. Set with `setr rsg:locale "en"`. Menu labels are read when `config.lua` loads, so restart the resource after changing language.

## 12. Server owner how-tos
- **Add a walk style:** add `key = { 'archetype', 'motionType' }` to `Config.Walkstyles` (use `false` for either to keep the ped's own), add `walk('key', locale('walk_key'))` to the Walk Styles submenu and the locale key. To show it in rsg-animations, add the key to its `Config.Walkstyles` list too. Avoid the `default` archetype: it is the generic NPC loco and is slower than the player's own.
- **Add a job menu:** `Config.JobInteractions.myjob = { cl(...), cmd(...) }`.
- **Change the key:** set `Config.Keybind` to a key in `RSGCore.Shared.Keybinds`.

## 13. Troubleshooting
| Problem | Cause / fix |
|---|---|
| Menu never opens, red console error on start | `Config.Keybind` is not a key in `RSGCore.Shared.Keybinds` |
| Menu stays open after releasing the key | Hold mode matches the key name; use a key listed in `KEY_ALIASES` in `html/js/main.js` or add yours |
| Icons missing | Font Awesome loads from cdnjs; host it locally |
| A command entry does nothing | That command's resource (e.g. rsg-wardrobe) is not started |
| Walk style resets after clothing/skin change | Trigger `rsg-radialmenu:client:reapplyWalkstyle` from that resource |
| Medic emergency reaches nobody | No other player with a `Config.MedicJobs` job is on duty |
| Player slower after going back to normal walk | Fixed in 3.3.1. A custom style using the `default` archetype causes it; use `false` instead |

## 14. Known limitations
- The lawman emergency alert's job check and cooldown are client-side only, and its text is built on the client.
- The medic emergency alert only reaches medics who are on duty; if none are, nobody gets it but the sender still sees "Emergency alert sent".
- Walk style natives were checked against the RDR3 natives database, not tested in game on every style. `angry` now sets only the motion type on the player's own archetype.

Support: https://rexshack.tebex.store
