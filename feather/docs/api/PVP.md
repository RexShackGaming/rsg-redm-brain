---
title: "PVP"
description: "feather-pvp for RedM: client exports GetState, SetEnabled and Toggle for the local friendly-fire and player relationship state, plus its config."
---

# PVP <Badge type="info" text="Client" />

`feather-pvp` owns client-side friendly-fire and player relationship enforcement. This page covers version `0.1.0`.

PVP is a client-local preference. Each player controls their own state, and there is no server-side PVP authority or mutual-consent check. The [Settings](/api/Settings) menu uses these exports for its PVP toggle.

## Installation

PVP has no dependencies.

```cfg
ensure feather-pvp
```

## How it works

Every frame, PVP applies the current state to the game with `NetworkSetFriendlyFireOption` and the relationship between players in the `PLAYER` group. While PVP is enabled, players can fight each other.

When the player presses the mount control, PVP pauses for about 4 seconds so getting on a horse does not mark the player hostile mid-mount. It resumes once the player is mounted, in a vehicle or fully dismounted.

## Configuration

`config.lua`:

| Setting | Default | Purpose |
| --- | --- | --- |
| `Config.DefaultEnabled` | `true` | Whether PVP is on when the resource starts. |

## Client exports

### GetState

```lua
local state = exports['feather-pvp']:GetState()
```

Returns `{ enabled = boolean, paused = boolean }`. `paused` is true during the short mount pause.

### SetEnabled

```lua
local enabled = exports['feather-pvp']:SetEnabled(enabled)
```

| Parameter | Type | Description |
| --- | --- | --- |
| `enabled` | boolean | `true` turns PVP on. Any other value turns it off. |

Returns the new enabled state.

### Toggle

```lua
local enabled = exports['feather-pvp']:Toggle()
```

Flips the enabled state and returns the new value.

### Example

```lua
-- Turn PVP off while the player is inside a safe zone
local enabled = exports['feather-pvp']:SetEnabled(false)
print(('PVP enabled: %s'):format(tostring(enabled)))

local state = exports['feather-pvp']:GetState()
if state.enabled and not state.paused then
    -- PVP is active right now
end
```

These exports return plain values, not result envelopes.

## Smoke test

Run `PvpContractSmokeTest` in the client F8 console. It toggles the state twice and expects 3/3 passes, leaving the original state in place.
