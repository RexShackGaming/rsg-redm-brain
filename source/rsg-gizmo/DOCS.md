# rsg-gizmo 3.1.0 - Technical Documentation

## Summary
rsg-gizmo is the standard prop placement tool for the RSG Framework. A calling script asks it to place a new prop, place a group of props, or move an existing entity; it shows a ghost preview and returns the chosen position and rotation. It saves nothing and changes no items or money: the calling script owns validation of its own rules, spawning and persistence. See [README.md](README.md) for an overview.

| | |
|---|---|
| Version | 3.1.0 |
| Dependencies | `rsg-core` |
| Optional | None |
| Database tables | None |
| Exports | Client: `Place`, `PlaceMany`, `Edit`, `IsActive`, `Cancel`, `GroupTransform`. Server: `IsPlacementValid`, `IsGroupPlacementValid`, `SanitiseRotation`, `GroupTransform` |
| Commands | `/gizmotest`, `/gizmotestgroup` (admin) |
| Interface | NUI HUD without focus |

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
```cfg
ensure rsg-core
ensure rsg-gizmo
# resources that use rsg-gizmo go after this
```
In a calling resource's `fxmanifest.lua`:
```lua
dependencies { 'rsg-core', 'rsg-gizmo' }
```

## 2. Architecture
| File | Side | Purpose |
|---|---|---|
| `fxmanifest.lua` | - | Manifest |
| `shared/config.lua` | shared | Defaults, limits, colours, controls, test commands |
| `shared/group.lua` | shared | `Gizmo.GroupTransform`, exported as `GroupTransform` |
| `client/client.lua` | client | Ghosts, placement loop, ray cast, drawing, client exports |
| `server/server.lua` | server | Validation exports and test commands |
| `server/versionchecker.lua` | server | Console version check |
| `html/` | NUI | HUD: mode, validity, coords, rotation, keys |
| `locales/*.json` | shared | Player-facing text |

## 3. How it works
1. The model is loaded (5 second timeout) and a local, non-networked ghost is spawned without collision. `Edit` uses the existing entity.
2. A loop runs each frame: reads controls, moves the prop, checks validity, draws the box, axes and range ring, and updates the HUD when values change.
3. On confirm with a valid position it returns a result. Otherwise it returns `nil`. Ghosts are deleted.

Only one session can run at a time on each client.

### Modes
- **Free:** the prop follows a camera ray that passes through the player and their mount. With `snapToGround`, the model's base sits on the surface hit.
- **Fine:** arrow keys move the prop relative to the camera; the mouse wheel changes height.

### Default controls
| Key | Action |
|---|---|
| LMB / Enter | Confirm |
| RMB / Backspace | Cancel |
| R | Switch free / fine |
| G | Snap to ground (with `rotation = 'all'`, also aligns to the ground) |
| Q | Reset pitch and roll |
| Mouse wheel | Rotate (free mode) or height (fine mode) |
| Arrow keys | Move (fine mode); left/right rotate in free mode |
| Shift (hold) | Rotate with arrows and wheel; up/down changes pitch with `'all'` |
| C (hold) | Roll (`'all'` only) |
| Ctrl (hold) | Precision |
| X | Grid and angle snapping |
| Z / V | Undo / redo |

Confirm and cancel are ignored for `Config.InputGrace` ms after a session opens.

### Validity checks, in order
Distance from the player, water, interior (the prop or the player), slope, then your `validate` function. The first failure is shown on the HUD.

### Placement memory
When enabled, the last rotation, mode and snap setting are remembered for each calling resource, model and group size. The last fine-mode position is reused if still in range. Memory is kept in the client's script state and is lost on restart. Options you pass explicitly take priority.

### Undo and redo
A change becomes one undo step after inputs are idle for `Config.HistoryDelay` ms. Up to `Config.History` steps are kept per session.

## 4. Configuration
| Option | Default | Description |
|---|---|---|
| `Config.Debug` | `false` | Console debug messages |
| `Config.Defaults` | see below | Per-call option defaults |
| `Config.Snap` | `{ grid = 0.25, angle = 15.0 }` | Grid (m) and angle (degrees) steps |
| `Config.Remember` | `true` | Master switch for placement memory |
| `Config.History` | `30` | Undo steps |
| `Config.HistoryDelay` | `350` | Idle ms that ends an undo step |
| `Config.Limits` | `{ enabled = true, maxDistance = 30.0, minZ = -250.0, maxZ = 1500.0 }` | Hard distance cap and world height range |
| `Config.Colours` | table | RGBA for `valid`, `invalid`, axes and range ring |
| `Config.Controls` | table | Control hashes for the keys above |
| `Config.KeyLabels` | table | HUD key captions (display only) |
| `Config.InputGrace` | `250` | ms before confirm/cancel are accepted |
| `Config.BlockControls` | table | Extra controls disabled during placement |
| `Config.TestCommand` | table | `enabled`, `name`, `groupName`, `permission`, `model`, `group` |

### Options table
All options are optional. They are passed to `Place`, `PlaceMany` and `Edit`.

| Key | Type | Default | Description |
|---|---|---|---|
| `title` | string | locale `hud_title` | HUD title |
| `rayDistance` | number | `12.0` | Free-mode ray length |
| `maxDistance` | number | `10.0` | Maximum player to prop distance, capped by `Config.Limits` |
| `alpha` | number | `170` | Preview transparency |
| `rotation` | `'z'` \| `'all'` | `'z'` | Heading only, or pitch, roll and yaw |
| `snapToGround` | boolean | `true` | Sit the model's base on the surface |
| `allowInterior` | boolean | `true` | Allow interiors |
| `allowWater` | boolean | `false` | Allow water |
| `moveSpeed` | number | `1.5` | Fine mode, m/s |
| `rotateSpeed` | number | `90.0` | Degrees per second |
| `scrollRotate` | number | `7.5` | Degrees per wheel tick |
| `scrollHeight` | number | `0.05` | Metres per wheel tick |
| `precision` | number | `0.2` | Multiplier while Ctrl is held |
| `startMode` | `'free'` \| `'fine'` | `'free'` (`Edit`: `'fine'`) | Starting mode |
| `startCoords` | vector3 | 1.5 m ahead (`Edit`: current) | Starting position |
| `startRotation` | vector3 | player heading (`Edit`: current) | Pitch, roll, yaw |
| `snap` | boolean | `false` | Start with snapping on |
| `showRange` | boolean | `true` | Draw the range ring |
| `maxSlope` | number \| nil | `nil` | Reject steeper surfaces (degrees) |
| `remember` | boolean | `true` | Use placement memory |
| `validate` | function | none | `function(coords, rotation) return ok, reason end`. Runs every frame; keep it cheap. An error counts as invalid |

## 5. Items and commands
No items.

| Command | Permission | Action |
|---|---|---|
| `/gizmotest [model]` | `admin` | Places `model` (default `p_chair05x`) with `rotation = 'all'` and `maxSlope = 35.0`; prints the result to F8 |
| `/gizmotestgroup` | `admin` | Places `Config.TestCommand.group`; prints each item to F8 |

## 6. Exports
In these examples `Config.CampLayout` is a placeholder for your own group table, and `coords`, `heading` and `entity` are values from your script.

### Result format
```lua
{
    coords   = vector3,
    rotation = vector3(pitch, roll, yaw),
    heading  = number,
    items    = { { model, coords, heading }, ... }, -- PlaceMany with two or more items only
}
```

### Client: `Place(model, options)`
- `model`: string or hash. Returns a result or `nil`.
- **Blocks** until the session ends, so call it inside a thread.
```lua
CreateThread(function()
    local res = exports['rsg-gizmo']:Place('p_chair05x', { maxDistance = 5.0, allowInterior = false })
    if not res then return end
    print(res.coords, res.heading)
end)
```
`nil` means: cancelled, invalid model, player died, another session active, an internal error, or `Cancel()`.

### Client: `PlaceMany(items, options)`
- `items`: `{ { model, offset = vector3, heading = number }, ... }`. Item 1 is the anchor and its offset and heading are ignored.
- Blocking. Rotation is forced to `'z'`. `validate` receives only the anchor.
- With a single item the result has no `items` field.
```lua
local group = {
    { model = 'p_chair05x' },
    { model = 'p_chair05x', offset = vector3(1.0, 0.0, 0.0) },
}
local res = exports['rsg-gizmo']:PlaceMany(group, { maxDistance = 6.0 })
if res then
    for _, item in ipairs(res.items) do print(item.model, item.coords, item.heading) end
end
```

### Client: `Edit(entity, options)`
- Moves an existing local or networked entity. Returns a result or `nil`.
- On cancel, position and rotation are restored. Alpha and frozen state are restored on both cancel and confirm, and collision is switched back on.
- With `rotation = 'z'`, existing pitch and roll are kept.
- For a networked entity it requests control for up to 1 second and returns `nil` if not granted. You must still save and sync the final position.
```lua
local res = exports['rsg-gizmo']:Edit(entity, { rotation = 'all' })
if res then print(res.coords, res.rotation) end
```

### Client: `IsActive()` and `Cancel()`
`IsActive()` returns whether a session is running. `Cancel()` ends it, and the waiting call returns `nil`.
```lua
if exports['rsg-gizmo']:IsActive() then exports['rsg-gizmo']:Cancel() end
```

### Shared: `GroupTransform(items, coords, heading)`
Returns `{ { model, coords, heading }, ... }` for a group at an anchor position. Pass offsets for every non-anchor item and none for the anchor, because any offset given on item 1 is applied here.
```lua
local placed = exports['rsg-gizmo']:GroupTransform(Config.CampLayout, coords, 90.0)
```

### Server: `IsPlacementValid(src, coords, maxDistance?)`
Returns `ok, reason`. Checks that coords are finite numbers, inside the height range and within `maxDistance + 2.0` of the player's ped. `maxDistance` falls back to the default and is capped by `Config.Limits`.

| Reason | Meaning |
|---|---|
| `bad_coords` | Not a vector or table, or not finite |
| `out_of_bounds` | Outside `minZ` / `maxZ` |
| `no_player` | No ped for `src` |
| `too_far` | Outside the allowed distance |
```lua
local ok, reason = exports['rsg-gizmo']:IsPlacementValid(source, coords, 5.0)
if not ok then return end
```

### Server: `IsGroupPlacementValid(src, items, coords, heading, maxDistance?)`
Returns `ok, reason, placed`. Validates the anchor, then rebuilds every position on the server. Also returns `bad_items`. **`items` must come from your server config.** The height range is checked for every item; distance only for the anchor.
```lua
local ok, reason, placed = exports['rsg-gizmo']:IsGroupPlacementValid(source, Config.CampLayout, coords, heading, 6.0)
if not ok then return end
```

### Server: `SanitiseRotation(rot)`
Returns a `vector3` with each axis wrapped to 0-360; invalid values become 0.
```lua
rot = exports['rsg-gizmo']:SanitiseRotation(rot)
```

## 7. Events and callbacks
No rsg-core callbacks and no NUI callbacks used for input.

| Event | Type | Arguments | Purpose |
|---|---|---|---|
| `rsg-gizmo:client:place` | client local event | `model, options, cb(result)` | Non-blocking form of `Place` |
| `rsg-gizmo:client:placeMany` | client local event | `items, options, cb(result)` | Non-blocking form of `PlaceMany` |
| `rsg-gizmo:client:test` | client net event | `model` | Used by `/gizmotest` |
| `rsg-gizmo:client:testgroup` | client net event | - | Used by `/gizmotestgroup` |

```lua
TriggerEvent('rsg-gizmo:client:place', 'p_chair05x', { maxDistance = 5.0 }, function(res)
    if res then print(res.coords) end
end)
```
The exports identify the calling resource for placement memory; these events do not, so event calls share one memory entry per model and group size.

### State bag
While placing, `LocalPlayer.state.gizmoActive` is `true` (local, not replicated). Resources that read keys through key mappings or commands should check it:
```lua
if LocalPlayer.state.gizmoActive then return end
```

## 8. Data and database
No tables and no saved data.

To spawn from a saved result:
```lua
SetEntityCoordsNoOffset(obj, coords.x, coords.y, coords.z, false, false, false)
SetEntityRotation(obj, rot.x, rot.y, rot.z, 2, true) -- rotation order 2
```
For heading-only props, `SetEntityHeading(obj, heading)` is enough.

## 9. Security
- Everything the client sends back is **untrusted**. `validate` runs only on the client.
- Always call `IsPlacementValid` or `IsGroupPlacementValid` on the server.
- The calling script must also check items, money, job or permission, zones, spacing and per-player limits.
- Never accept child positions or a group layout from the client.
- Test commands use rsg-core command permissions.

## 10. Integration examples
A complete item-based placement. `my-script`, `my_tent_item` and `Config.TentModel` are placeholders for your own resource.

```lua
-- client
local RSGCore = exports['rsg-core']:GetCoreObject()

RegisterNetEvent('my-script:client:place', function()
    CreateThread(function()
        local res = exports['rsg-gizmo']:Place(Config.TentModel, {
            title = locale('place_tent'),
            maxDistance = 6.0,
            maxSlope = 25.0,
            allowInterior = false,
        })
        if not res then return end
        TriggerServerEvent('my-script:server:place', res.coords, res.heading)
    end)
end)
```
```lua
-- server
local RSGCore = exports['rsg-core']:GetCoreObject()

RSGCore.Functions.CreateUseableItem('my_tent_item', function(source)
    TriggerClientEvent('my-script:client:place', source)
end)

RegisterNetEvent('my-script:server:place', function(coords, heading)
    local src = source
    local Player = RSGCore.Functions.GetPlayer(src)
    if not Player then return end

    local ok = exports['rsg-gizmo']:IsPlacementValid(src, coords, 6.0)
    if not ok then return end
    heading = exports['rsg-gizmo']:SanitiseRotation(vector3(0.0, 0.0, tonumber(heading) or 0.0)).z

    -- your own checks here: cooldown, per-player limit, spacing
    if not exports['rsg-inventory']:RemoveItem(src, 'my_tent_item', 1, nil, 'my-script-place') then return end

    -- save to your database, then tell clients to spawn it
end)
```

## 11. Localisation
13 languages with JSON files in `locales/`: en, de, el, es, fr, ja, nl, pl, pt-br, ro, ru, zh-cn, zh-tw.
```cfg
setr rsg:locale de
```

## 12. Server owner how-tos
- **Get coords for a config:** run `/gizmotest p_chair05x`, place it and copy the line from F8.
- **Change keys:** edit `Config.Controls` using hashes from `data/rdr3_discoveries/Controls/README.md` in the RedM brain, and update `Config.KeyLabels`.
- **Change the voice range block:** the last `Config.BlockControls` entry must match the rsg-voice `Config.CycleKey`.
- **Disable test commands:** `Config.TestCommand.enabled = false`.

## 13. Troubleshooting
| Problem | Cause / fix |
|---|---|
| Export returns `nil` immediately | Another session is active, or the model is invalid ("Invalid model" notification) |
| Calling code stops responding | `Place`, `PlaceMany` and `Edit` block; call them inside a thread |
| Prop floats or sinks | Unusual model origin; use fine mode and the wheel, or `snapToGround = false` |
| Prop does not move in free mode | The ray must hit a surface; aim at solid ground |
| `Edit` returns `nil` on a networked prop | Network control was not granted within 1 second |
| X, C, Z or V do nothing | Another resource uses the key, or `Config.Controls` changed |
| `validate` always fails | Set `Config.Debug = true` and test your function; errors count as invalid |
| Restarted during placement | Ghosts are deleted and an edited entity is restored |

## 14. Known limitations
- The free-mode ray skips only your ped and mount, not wagons or other entities.
- Server validation does not check routing buckets, water, interiors or slope.
- Groups are heading-only.
- Placement memory is lost when the resource restarts.
- `fxmanifest.lua` loads the version checker, but the config does not set `Config.VersionCheck`, so no check runs.

Support: https://rexshack.tebex.store
