---
title: "World"
description: "feather-world for RedM: population density, interior and IMAP fixes, stuck-wagon cleanup, loot prompt suppression, plus minimap, radar and GPS exports."
---

# World <Badge type="info" text="Server" /> <Badge type="info" text="Client" />

`feather-world` owns shared RedM world behavior: population density, curated interiors and IMAP states, ambient stuck-wagon cleanup, player input and HUD safeguards, random-loot prompt suppression, and minimap, radar and GPS helpers. This page covers version `0.2.0`.

## Installation

Start World after `feather-core`:

```cfg
ensure feather-core
ensure feather-world
```

Core does not depend on World and stays ready if World is stopped. Restart `feather-world` after config changes, and run `refresh` first after manifest or version changes.

## Configuration

All settings are in `config.lua`.

### General and player runtime

| Setting | Default | Purpose |
| --- | --- | --- |
| `DevMode` | `false` | Diagnostic logging and development commands. Keep it off in production. |
| `PlayerRuntime.clearChallengeFeed` | `true` | Clear unused Rockstar challenge notifications. |
| `PlayerRuntime.disableWeaponSoftlockControls` | `true` | Disable controls known to leave the player stuck. |
| `PlayerRuntime.disableFrameworkHudControls` | `true` | Disable Rockstar HUD shortcuts that conflict with Feather interfaces. |
| `PlayerRuntime.suppressRandomLootPrompts` | `true` | Hide ambient corpse and saddlebag loot prompts. Inventory resources can still add their own. |

### Map

| Setting | Default | Purpose |
| --- | --- | --- |
| `Map.gpsRouteColor` | `6` | Route color used by `StartGpsRoute`. |

### Interiors

| Setting | Default | Purpose |
| --- | --- | --- |
| `InteriorFix.enabled` | `true` | Apply the curated interior entity sets and IMAP states. |
| `InteriorFix.startupDelayMs` | `1` | Delay before entity sets activate. IMAP states apply immediately. |
| `InteriorFix.expected*` | catalog counts | Integrity counts used by the smoke tests. Do not edit. |

The catalog has 35 interiors, 494 entity sets and 400 IMAP states. Alternative entity sets (intact or broken, open or closed) are not activated automatically.

### Wagon cleanup

| Setting | Default | Purpose |
| --- | --- | --- |
| `WagonFix.enabled` | `true` | Detect and remove stuck ambient wagons. |
| `WagonFix.checkIntervalMs` | `1000` | Time between vehicle scans. |
| `WagonFix.orphanCheckIntervalMs` | `5000` | Time between scans for detached wagon parts. |
| `WagonFix.removeOrphanedComponents` | `true` | Remove allowlisted parts no longer near a vehicle. |
| `WagonFix.componentDistance` | `3.0` | Radius for linking a part to a wagon. |
| `WagonFix.occupantDistance` | `5.0` | Radius for finding NPC occupants. |
| `WagonFix.networkControl.maxAttempts` | `50` | Network-control attempts before skipping an entity. |
| `WagonFix.networkControl.waitMs` | `10` | Delay between attempts. |
| `WagonFix.components` | four models | Allowlist of detachable wagon part models. |

Cleanup only targets stopped ambient wagons whose harness horse keeps walking. Player-controlled, player-occupied and mission-owned entities are left alone.

### Population density

`DensityMultipliers` is enforced every frame. Use `0.0` to suppress a category and `1.0` for the game default. Values must be zero or greater.

| Key | Default |
| --- | --- |
| `ambientPeds` | `1.0` |
| `scenarioPeds` | `1.0` |
| `vehicles` | `1.0` |
| `parkedVehicles` | `1.0` |
| `randomVehicles` | `1.0` |
| `ambientAnimals` | `1.0` |
| `ambientHumans` | `1.0` |
| `scenarioAnimals` | `1.0` |
| `scenarioHumans` | `1.0` |

## Client exports

Each client export returns `{ ok = true }` on success. Failures use `{ ok = false, error = { code, message } }`.

### SetFogOfWar

```lua
exports['feather-world']:SetFogOfWar(hidden)
```

| Parameter | Type | Description |
| --- | --- | --- |
| `hidden` | boolean | `true` hides the minimap fog of war. Any other value shows it. |

### DisplayWorldRadar

```lua
exports['feather-world']:DisplayWorldRadar(visible)
```

| Parameter | Type | Description |
| --- | --- | --- |
| `visible` | boolean | `true` shows the radar. Any other value hides it. |

### StartGpsRoute

```lua
local result = exports['feather-world']:StartGpsRoute(startCoords, finishCoords)
```

Draws a GPS route between two points in the `Map.gpsRouteColor` color, replacing any previous route.

| Parameter | Type | Description |
| --- | --- | --- |
| `startCoords` | vector3 or table | Start point with `x`, `y`, `z`. |
| `finishCoords` | vector3 or table | End point with `x`, `y`, `z`. |

Returns `invalid_coordinates` in `result.error.code` if either point is missing a coordinate.

```lua
local playerCoords = GetEntityCoords(PlayerPedId())
local result = exports['feather-world']:StartGpsRoute(playerCoords, vector3(-297.48, 791.1, 118.33))

if not result.ok then
    print(('route failed: %s'):format(result.error.code))
end
```

### StopGpsRoute

```lua
exports['feather-world']:StopGpsRoute()
```

Clears the current GPS route.

## Server exports

### GetCapabilities

```lua
local caps = exports['feather-world']:GetCapabilities()
```

Returns `ok = true` with `resource`, `contract` (`1`), `version`, `state` (`'ready'`) and `features` (`population`, `interiors`, `wagonCleanup`, `map`, `playerSafeguards`, `lootPromptSuppression`, each `1`).

### GetDensityMultipliers

```lua
local density = exports['feather-world']:GetDensityMultipliers()
if density.ok then
    print(density.value.ambientPeds)
end
```

Returns `ok = true` with a copy of `DensityMultipliers`. Changing the copy does not change the running config.

The DataView and game-event runtime files in `client/runtime/` are internal and not a supported API.

## Commands and smoke tests

| Command | Where | Purpose |
| --- | --- | --- |
| `WorldContractSmokeTest` | Server console | Checks capabilities and every config section. |
| `WorldClientSmokeTest` | Client F8 | Checks the density loop, interior catalog, player safeguards, wagon cleanup and map config. |
| `WorldInteriorInspect <interiorId>` | Client F8, `DevMode` only | Prints an interior's name, coordinates, entity-set count and validity. |
