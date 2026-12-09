# rsg-doorlock 3.4.1 - Technical Documentation

## Summary
rsg-doorlock locks doors on an RSG RedM server. Admins create and edit locks in game with `/doorlock`. Players open them by job, gang, key item or lockpick. The server owns every lock state and checks each request. Clients only show prompts and apply the state they are sent.

| | |
|---|---|
| Version | 3.4.1 |
| Dependencies | `rsg-core`, `oxmysql` |
| Optional | `rsg-lockpick` (lockpicking), `rsg-reputation` (theft region), `rsg-society` (gangs), `rsg-weather` (opening hours in game time), `rsg-inventory` (key items) |
| Database tables | `rsg_doorlocks` |
| Exports | Server: `GetDoors`, `GetDoor`, `GetDoorIdByName`, `IsLocked`, `SetLocked`, `LockDoor`, `UnlockDoor`, `SetGroupLocked`, `HasAccess` |
| Commands | `/doorlock` (`Config.AdminCommand`, needs `Config.AdminPermission`) |
| Interface | NUI admin editor (`html/`) and native prompts |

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
1. Start it after `rsg-core` and `oxmysql`. The optional resources above should start before it if you use them.
2. **Database, automatic (default):** with `Config.AutoDatabase = true` the table is created on start, and columns added in later versions are added to older tables. Nothing is ever dropped.
3. **Database, manual:** set `Config.AutoDatabase = false` and import `installation/rsg_doorlocks.sql` once. When upgrading, run the `ALTER TABLE` lines at the top of that file.
4. On first start with an empty table, the locks in `server/seed_doors.lua` are imported once (`Config.ImportConfigDoors`).
5. Set Discord webhook URLs in `server/sv_config.lua` if you want logs.

No items or images are required. A key item is any item name you enter in the editor.

## 2. Architecture
| File | Side | Purpose |
|---|---|---|
| `fxmanifest.lua` | both | Manifest; locales via `@rsg-core/shared/locale.lua` |
| `shared/config.lua` | both | All gameplay and editor settings, `Config.JailDoors` |
| `shared/doorhashes.lua` | client | Built-in list of RedM door-system hashes for the editor picker |
| `shared/doorhashes_custom.lua` | client | Your own door hashes (`CustomDoorHashes`), merged into the picker and locked with the game's door system |
| `client/main.lua` | client | Applies lock states, hold and lockpick prompts, key animation, sync events |
| `client/editor.lua` | client | Admin editor: aim-and-pick doors, NUI callbacks, editor blips |
| `server/main.lua` | server | Database, lock state, access checks, toggles, lockpicking, opening hours, exports, admin callbacks |
| `server/seed_doors.lua` | server | `SeedDoors`, imported once into an empty table |
| `server/sv_config.lua` | server | `SvConfig.Webhooks` (URLs, log types, identifiers). Never add it to `shared_scripts` |
| `server/webhooks.lua` | server | Batched Discord logging |
| `server/versionchecker.lua` | server | GitHub version check |
| `html/` | NUI | Editor (`index.html`, `style.css`, `app.js`) |
| `installation/rsg_doorlocks.sql` | - | Manual database install and upgrade lines |
| `locales/*.json` | both | 13 languages |

## 3. How it works
- **Locks:** each row in `rsg_doorlocks` is one lock with one or more doors (up to `Config.MaxDoorsPerLock`), a text position, access lists, a distance and a locked state.
- **Loading:** each client asks `rsg-doorlock:server:getDoors` on start and retries every 2 seconds until the server has loaded the database. State changes are broadcast to everyone with `rsg-doorlock:client:setState`.
- **Applying a state:** every 500 ms the client applies the lock state to doors within `Config.SyncDistance` and finds the nearest lock within its `distance`.
  - **Door-system doors** (from `doorhashes.lua` or `doorhashes_custom.lua`) are registered with the game's door system and set to state 1 (locked) or 0 (unlocked). These are true locks.
  - **Custom (MLO) doors** picked as objects are not in the door system. They are found by model near their saved position and locked by turning them to their saved heading and freezing them in place. The freeze is local to each player's game, so it is re-applied every pass while locked, and custom doors are also kept frozen out to `Config.CustomDoorRange`. This matters for animals and NPCs, which are moved by whichever player's game controls them.
- **Using a door:** standing at a lock shows a hold prompt (`Config.HoldDuration`). The client asks `rsg-doorlock:server:canUse` every 3 seconds; when the answer is no, the prompt is disabled and the title says **No key**. Completing the hold sends `rsg-doorlock:server:requestToggle`. The server checks it (section 9), flips the state of the lock and every lock in its group, saves it, and plays the key animation for the player. Clients see the new state 1 second later.
- **Access:** admin bypass (`Config.AdminBypass`), a listed job (on duty when `Config.RequireOnDuty`), a listed gang (`PlayerData.gang`, then `rsg-society:GetPlayerGang`), or carrying the key item (`rsg-inventory:HasItem`). Any one is enough.
- **Groups:** locks with the same group name lock and unlock together. Only the lock being used needs access.
- **Opening hours:** a lock with `open_from` and `open_to` (hours 0-23, may wrap past midnight) is checked every `Config.Schedule.CheckInterval` seconds. The server only acts when the open/closed state changes, so a manual toggle holds until the next opening or closing. Scheduled states are not saved.
- **Lockpicking:** a locked lock with a difficulty shows **Pick lock** to players without access. The server starts an `rsg-lockpick` attempt; on success the lock is unlocked in memory only and locks again after `Config.Lockpick.RelockAfter` seconds. A manual toggle, edit or delete cancels the relock. rsg-lockpick reports the `theft` action to rsg-reputation in the lock's region.
- **Jail doors:** the hashes in `Config.JailDoors` (Sisika front gates) are locked by every client on start.

## 4. Configuration
`shared/config.lua`:

| Option | Default | Description |
|---|---|---|
| `AutoDatabase` | `true` | Create and upgrade the table on start |
| `DefaultDistance` | `1.25` | Interaction range when a lock has none |
| `DistanceTolerance` | `2.0` | Extra server-side leeway for the distance check |
| `SyncDistance` | `30.0` | Locks within this range are kept in their synced state |
| `CustomDoorRange` | `120.0` | Custom (MLO) doors stay frozen within this range so animals and players controlled from further away can't push them open |
| `Cooldown` | `1500` | ms between door uses per player (server) |
| `HoldDuration` | `750` | ms to hold ENTER |
| `RequireOnDuty` | `false` | Job access needs the player on duty |
| `AdminPermission` | `'admin'` | RSG permission for the editor |
| `AdminCommand` | `'doorlock'` | Editor command name |
| `AdminBypass` | `true` | Admins can open every lock |
| `MaxDoorsPerLock` | `8` | Doors per lock |
| `PickRange` | `2.0` | Aim tolerance when picking a door in the editor |
| `Debug` | `false` | Print custom door lookups to F8 |
| `AllowPushToTalkWhileOpen` | `true` | Keep push-to-talk working while the editor has focus |
| `PushToTalkControls` | `{ 0x4BC9DABB }` | Controls left enabled while the editor has focus |
| `AllowCustomDoors` | `true` | Allow picking door objects that are not in the hash lists |
| `Lockpick.Enabled` | `true` | Lockpickable locks (needs `rsg-lockpick`) |
| `Lockpick.Key` | `'G'` | Key from `RSGCore.Shared.Keybinds` for **Pick lock** |
| `Lockpick.HoldDuration` | `750` | ms to hold the key |
| `Lockpick.Presets` | `{ 'easy', 'medium', 'hard' }` | Difficulties offered in the editor; must exist in rsg-lockpick's `Config.Presets` |
| `Lockpick.Cooldown` | `5000` | ms between lockpick requests per player |
| `Lockpick.RelockAfter` | `300` | Seconds before a picked lock locks again (0 = never) |
| `Lockpick.Alert` | `nil` | Lawman alert chance 0.0-1.0; `nil` = rsg-lockpick's own, `false` = never |
| `Lockpick.Reputation` | `'theft'` | rsg-reputation action on a successful pick (`nil` = none) |
| `Schedule.Enabled` | `true` | Opening hours on/off |
| `Schedule.UseGameTime` | `true` | Use `rsg-weather:getTime()`; `false` = server clock |
| `Schedule.CheckInterval` | `20` | Seconds between schedule checks |
| `EditorBlips.Enabled` / `Sprite` / `Scale` | `true` / `'blip_proc_home_locked'` / `0.6` | Map blip per lock while the editor is open |
| `ImportConfigDoors` | `true` | Import `server/seed_doors.lua` once into an empty table |
| `JailDoors` | 4 Sisika gate hashes | Door-system hashes locked on every client at start |

`server/sv_config.lua` (`SvConfig.Webhooks`): `Enabled`, `BotName`, `AvatarUrl`, `ServerName`, `Urls` (`Default`, `DoorUse`, `Denied`, `Lockpick`, `Admin`, `Security`, `System`; empty falls back to `Default`), `Log` (same types, on/off), `SecurityMention`, `DeniedThrottle` (60 s), `ShowLicense`, `ShowDiscord`, `ShowSteam`, `ShowIp`, `Colors`.

## 5. Items and commands
- **Items:** none required. A lock's key item is any item name; carrying one grants access.
- **Command:** `/doorlock` (name from `Config.AdminCommand`, permission `Config.AdminPermission`) opens the editor.
- **Keys:** hold ENTER to use a door; hold `Config.Lockpick.Key` (G) to pick a lock.
- **Editor:** search locks, create, edit, duplicate, delete, teleport. Aim at a door and press ENTER to add it; a door can belong to only one lock. Fields: name, doors, jobs, gangs, key item, group, opening hours, distance, default state, lockpick difficulty and reputation region.

## 6. Exports
All exports are server side.

| Export | Returns | Description |
|---|---|---|
| `GetDoors()` | `table[]` | Every lock: `{ id, name, locked, group, jobs, gangs, keyItem, openFrom, openTo }` |
| `GetDoor(id)` | `table?` | One lock, same fields |
| `GetDoorIdByName(name)` | `number?` | Lock id by editor name (case-insensitive) |
| `IsLocked(id)` | `true?` | `true` when locked; `nil` when unlocked or unknown (see section 14) |
| `SetLocked(id, locked, persist?)` | `boolean` | Set one lock for everyone; `persist = true` saves it |
| `LockDoor(id, persist?)` / `UnlockDoor(id, persist?)` | `boolean` | Shortcuts for `SetLocked` |
| `SetGroupLocked(group, locked, persist?)` | `number` | Set every lock in a group; returns how many changed |
| `HasAccess(src, id)` | `boolean` | Whether the player would be allowed to use the lock |

```lua
local id = exports['rsg-doorlock']:GetDoorIdByName('Valentine Sheriff - Cells') -- your lock's name
if id then exports['rsg-doorlock']:LockDoor(id, true) end
```

## 7. Events and callbacks
| Name | Type | Arguments | Notes |
|---|---|---|---|
| `rsg-doorlock:server:getDoors` | callback | - | Returns the lock list (nil until the database has loaded) |
| `rsg-doorlock:server:canUse` | callback | `doorID` | `true` / `false`; `nil` when asked again within 200 ms. Read only |
| `rsg-doorlock:server:requestToggle` | server net event | `doorID` | Internal. Validated as in section 9 |
| `rsg-doorlock:server:requestLockpick` | server net event | `doorID` | Internal. Starts an rsg-lockpick attempt after the checks in section 9 |
| `rsg-doorlock:server:admin:check` | callback | - | Editor permission check |
| `rsg-doorlock:server:admin:save` | callback | `data` | Create or update a lock (validated) |
| `rsg-doorlock:server:admin:delete` | callback | `id` | Delete a lock |
| `rsg-doorlock:server:admin:teleported` | server net event | `id` | Internal. Logs an editor teleport |
| `rsg-doorlock:server:stateChanged` | server local event | `id, locked` | Fired after any state change. Safe to listen to |
| `rsg-doorlock:client:setState` | client net event | `doorID, locked` | Internal |
| `rsg-doorlock:client:syncAll` | client net event | `all` | Internal |
| `rsg-doorlock:client:syncDoor` | client net event | `id, door, old` | Internal. A lock was created, edited or deleted |
| `rsg-doorlock:client:playKeyAnim` | client net event | `doorID` | Internal |
| `rsg-doorlock:client:openEditor` | client net event | - | Internal. Sent by the command |
| `rsg-doorlock:client:editorRefresh` | client local event | - | Internal |

NUI callbacks (editor): `close`, `pick`, `save`, `delete`, `teleport`.

## 8. Data and database
```sql
CREATE TABLE IF NOT EXISTS `rsg_doorlocks` (
    `id` INT NOT NULL AUTO_INCREMENT,
    `name` VARCHAR(64) NOT NULL,
    `doors` LONGTEXT NOT NULL,
    `text_coords` LONGTEXT NOT NULL,
    `jobs` LONGTEXT NOT NULL,
    `distance` FLOAT NOT NULL DEFAULT 1.25,
    `locked` TINYINT(1) NOT NULL DEFAULT 1,
    `lockpick` VARCHAR(16) NULL DEFAULT NULL,
    `region` VARCHAR(32) NULL DEFAULT NULL,
    `key_item` VARCHAR(64) NULL DEFAULT NULL,
    `gangs` LONGTEXT NULL,
    `group_name` VARCHAR(32) NULL DEFAULT NULL,
    `open_from` TINYINT NULL DEFAULT NULL,
    `open_to` TINYINT NULL DEFAULT NULL,
    PRIMARY KEY (`id`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;
```
- `doors` is a JSON list of `{ hash, coords, object?, heading? }`. `object` (model hash) and `heading` are only set for custom doors; `heading` is the closed position the door is turned to when locked.
- `jobs` and `gangs` are JSON lists of names.
- **Persisted:** player toggles, `persist = true` exports and editor saves. **Not persisted:** lockpicked, scheduled and non-persist export states.

## 9. Security
- `requestToggle`: server ready, lock exists (otherwise a Security log), player loaded, `Config.Cooldown`, not dead or handcuffed, within `distance + DistanceTolerance`, and access. Denials are logged and throttled.
- `requestLockpick`: lock exists, not dead or handcuffed, `Lockpick.Cooldown`, one attempt per player, lock is locked and has a difficulty, rsg-lockpick started, distance, and the player has no access already. The difficulty comes from the saved lock; the result comes from rsg-lockpick's ticket system.
- Admin callbacks check `Config.AdminPermission` and are logged. Door hashes, coordinates and headings are validated, a door already used by another lock is rejected, difficulties must be in `Config.Lockpick.Presets`, and regions must exist in rsg-reputation.
- Clients never decide a lock's state. **Note:** the server can only decide the state. Custom doors are physically held shut by each player's game, so a modified client can still walk through them on its own screen.
- Other scripts calling `SetLocked` / `LockDoor` / `UnlockDoor` must do their own permission checks.

## 10. Integration examples
```lua
-- server: lock a sheriff's office group when a lockdown starts (group name is your own)
local changed = exports['rsg-doorlock']:SetGroupLocked('valentine_sheriff', true, true)

-- server: only let a player use your own feature if they could open the lock
local id = exports['rsg-doorlock']:GetDoorIdByName('Ranch Barn') -- your lock's name
if id and exports['rsg-doorlock']:HasAccess(source, id) then
    -- your code
end

-- server: react to any lock changing
AddEventHandler('rsg-doorlock:server:stateChanged', function(id, locked)
    print(('lock %s is now %s'):format(id, locked and 'locked' or 'unlocked'))
end)
```

## 11. Localisation
`locales/`: `cs`, `de`, `el`, `en`, `es`, `fr`, `it`, `ja`, `nl`, `pl`, `pt-br`, `ro`, `ru`, `zh-cn`, `zh-tw`. Set the language with `setr rsg:locale "de"` in server.cfg.

## 12. Server owner how-tos
- **Lock an MLO door:** `/doorlock`, create, aim at the door, ENTER, set access, save. **Close the door before you pick it:** a custom door saves its current heading as the closed position.
- **Make a custom door a true lock:** if the door has a game door-system hash, add it to `shared/doorhashes_custom.lua` and pick it from the list. Door-system doors are locked by the game itself rather than frozen.
- **Ranch or pen gates:** use a lock with no jobs (or a key item) and keep `Config.CustomDoorRange` at or above the distance players usually stand from the pen.
- **Double door:** select both doors in one lock.
- **Shop hours:** set `open_from` / `open_to` in the editor.

## 13. Troubleshooting
| Problem | Cause / fix |
|---|---|
| A locked custom door can be pushed open | Set `Config.Debug = true` and look in F8 for `MLO door ... not found`: the saved model or position doesn't match, so re-pick the door. If it locks in an open position, close it and pick it again. If the door has a door-system hash, use `doorhashes_custom.lua` instead |
| Animals walk through a locked custom gate | Raise `Config.CustomDoorRange`; the player whose game moves the animal may be further away |
| Can't pick a door | Check `AllowCustomDoors`; add the hash to `doorhashes_custom.lua` |
| "Door already belongs to another lock" | Remove it from the other lock first |
| Prompt says **No key** | The player has no listed job, gang or key item, or is off duty with `RequireOnDuty` |
| No Discord logs | Check `server/sv_config.lua` URLs and `Log` switches |
| Table not created | Import `installation/rsg_doorlocks.sql` |
| Editor won't open | You need `Config.AdminPermission` |

## 14. Known limitations
- Custom doors are held shut on each player's game, not by the server. A player or animal whose controlling game hasn't streamed the door (beyond about `CustomDoorRange`) can still pass. Door-system hashes don't have this problem.
- A custom door's closed heading is taken when it is picked, so picking an open door saves it as open.
- `IsLocked(id)` returns `nil` for an unlocked lock as well as an unknown one (`d and d.locked or nil`).

Support: https://rexshack.tebex.store
