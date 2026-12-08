---
description: "feather-routing server exports for RedM: create owned routing buckets, move players in and out, and clean up automatically. Replaces core instancing."
---

# Routing Buckets <Badge type="info" text="Server" />

`feather-routing` is the server-side authority over Cfx routing buckets (often called instances). A trusted server resource creates a route, then moves validated players into and out of it through named exports. Clients cannot create or join routes themselves.

::: info Replaces the core instancing API
The old `FeatherCore.Instance.create`, `FeatherCore.Instance.Leave` and `FeatherCore.Instance.getInstanceCharacters` functions are gone. Use the `feather-routing` exports on this page instead. Routes are opaque string handles owned by the resource that created them. You never pick or see the native bucket number.
:::

## Installation

The Feather recipe installs `feather-routing` and starts it after `feather-core`. To add it by hand, place the resource in your resources folder and ensure it before any resource that uses it:

```cfg
ensure feather-routing
ensure my-resource
```

Declare it in your resource's manifest:

```lua
dependency 'feather-routing'
```

This page documents version `0.1.0`, which implements contract `1`.

### Configuration

`config.lua` in the resource sets the native bucket range routes are allocated from and the defaults for new routes:

| Setting | Default | Description |
| --- | --- | --- |
| `Config.Buckets.first` | `1000` | First native bucket number routes may use. |
| `Config.Buckets.last` | `999999` | Last native bucket number routes may use. |
| `Config.Defaults.mode` | `'strict'` | Entity lockdown mode when `CreateRoute` omits `mode`. |
| `Config.Defaults.populationEnabled` | `false` | Ambient population when `CreateRoute` omits `populationEnabled`. |

Buckets already occupied by players are skipped during allocation.

## Result envelopes

Every export returns one of two shapes:

```lua
{ ok = true, value = ..., meta = { idempotent = true } }   -- meta is only set by some exports
{ ok = false, code = 'forbidden', message = 'The calling resource does not own this route.', details = nil }
```

Always check `result.ok` before reading `result.value`.

| Code | Meaning |
| --- | --- |
| `invalid_input` | A missing or wrong-typed argument, an unknown `CreateRoute` field, or an invalid `mode`. |
| `unauthenticated` | No calling resource could be identified. Call the exports from another server resource. |
| `not_found` | The route does not exist (or was deleted), or the player is not connected. |
| `forbidden` | The route, or the player's current route, belongs to another resource. |
| `conflict` | `CreateRoute` reused a key with different settings. |
| `route_limit` | No free bucket is left in the configured range. |
| `route_desynchronized` | The player's native bucket does not match what Routing recorded, or the player is in a non-zero bucket Routing does not manage. |

## Ownership

The owner of a route is the resource that called `CreateRoute`, taken from `GetInvokingResource()`. It cannot be passed in. A resource can inspect, join, leave and delete only its own routes, and it cannot pull a player out of a route another resource owns.

## Route snapshot

`CreateRoute`, `GetRoute` and `GetPlayerRoute` return a copied route snapshot:

| Field | Type | Description |
| --- | --- | --- |
| `routeId` | string | Opaque route handle. Pass it to the other exports. |
| `key` | string | Your logical key. |
| `mode` | string | `'strict'`, `'relaxed'` or `'inactive'`. |
| `populationEnabled` | boolean | Whether ambient population spawns in the route. |
| `owner` | string | Name of the owning resource. |
| `playerCount` | number | Players currently in the route. |
| `createdAt` | number | `os.time()` when the route was created. |

## CreateRoute

```lua
exports['feather-routing']:CreateRoute(spec)
```

Creates a route owned by your resource. Calling it again with the same key and the same settings returns the existing route with `meta.idempotent = true`. The same key with different settings fails with `conflict`.

| Field | Type | Description |
| --- | --- | --- |
| `key` | string | Required. Your logical name for the route, 1 to 128 characters. |
| `mode` | string | Entity lockdown mode for the bucket: `'strict'`, `'relaxed'` or `'inactive'`. Default `'strict'`. |
| `populationEnabled` | boolean | Enable ambient population in the bucket. Default `false`. |

No other fields are accepted.

Returns a [route snapshot](#route-snapshot).

```lua
local created = exports['feather-routing']:CreateRoute({
    key = 'heist:bank-interior',
    mode = 'strict',
    populationEnabled = false,
})
if not created.ok then
    print('CreateRoute failed:', created.code, created.message)
    return
end
local routeId = created.value.routeId
```

## JoinRoute

```lua
exports['feather-routing']:JoinRoute(routeId, source)
```

Moves a connected player into one of your routes. Returns `{ routeId }`, with `meta.idempotent = true` if the player was already there.

| Parameter | Type | Description |
| --- | --- | --- |
| `routeId` | string | A route your resource owns. |
| `source` | number | Server ID of a connected player. |

A player already in another of your routes is moved. The call fails with `forbidden` if the player is in a route owned by a different resource, and with `route_desynchronized` if the player is in a non-zero bucket that Routing does not manage.

```lua
RegisterNetEvent('my-heist:enterVault', function()
    local src = source
    -- validate that this player is allowed in before routing them
    local joined = exports['feather-routing']:JoinRoute(routeId, src)
    if not joined.ok then
        print('JoinRoute failed:', joined.code)
    end
end)
```

## LeaveRoute

```lua
exports['feather-routing']:LeaveRoute(source)
```

Moves a player out of your route and back to bucket `0`. Returns `{ routeId }` with the route they left. A player with no managed route is a success with no `routeId`; that player is still set to bucket `0`. Fails with `forbidden` if the player's route belongs to another resource.

| Parameter | Type | Description |
| --- | --- | --- |
| `source` | number | Server ID of the player. |

```lua
local left = exports['feather-routing']:LeaveRoute(src)
if not left.ok then
    print('LeaveRoute failed:', left.code)
end
```

## GetPlayerRoute

```lua
exports['feather-routing']:GetPlayerRoute(source)
```

Returns the [route snapshot](#route-snapshot) for the player's current route, or `value = nil` if the player is not in a managed route. Fails with `forbidden` if another resource owns that route, and with `route_desynchronized` if the player's native bucket no longer matches it.

| Parameter | Type | Description |
| --- | --- | --- |
| `source` | number | Server ID of the player. |

```lua
local current = exports['feather-routing']:GetPlayerRoute(src)
if current.ok and current.value and current.value.routeId == routeId then
    print('Player is inside the vault route')
end
```

## GetRoute

```lua
exports['feather-routing']:GetRoute(routeId)
```

Returns the [route snapshot](#route-snapshot) for one of your routes.

| Parameter | Type | Description |
| --- | --- | --- |
| `routeId` | string | A route your resource owns. |

## GetRoutePlayers

```lua
exports['feather-routing']:GetRoutePlayers(routeId)
```

Returns a sorted array of the server IDs currently in one of your routes. The array is a copy.

| Parameter | Type | Description |
| --- | --- | --- |
| `routeId` | string | A route your resource owns. |

```lua
local players = exports['feather-routing']:GetRoutePlayers(routeId)
if players.ok then
    for _, playerSource in ipairs(players.value) do
        TriggerClientEvent('my-heist:alarm', playerSource)
    end
end
```

## DeleteRoute

```lua
exports['feather-routing']:DeleteRoute(routeId)
```

Moves every member back to bucket `0`, invalidates the handle and frees the bucket. Returns `{ routeId, releasedPlayers }`. Later calls with the same handle return `not_found`.

| Parameter | Type | Description |
| --- | --- | --- |
| `routeId` | string | A route your resource owns. |

```lua
local deleted = exports['feather-routing']:DeleteRoute(routeId)
if deleted.ok then
    print(('Released %d player(s)'):format(deleted.value.releasedPlayers))
end
```

## GetCapabilities

```lua
exports['feather-routing']:GetCapabilities()
```

Returns `{ resource, contract, version, state, features }`. `contract` is `1` and `features` is `{ routes = 1, ownership = 1, cleanup = 1, opaqueHandles = 1 }`.

## Events

Routing triggers server-local events after a change has happened. They report completed state; triggering them yourself does nothing.

| Event | Payload |
| --- | --- |
| `routing.route.created.v1` | Route snapshot |
| `routing.route.deleted.v1` | Route snapshot |
| `routing.player.joined.v1` | `{ routeId, source, owner }` |
| `routing.player.left.v1` | `{ routeId, source, owner }` |
| `routing.ready.v1` | The `GetCapabilities` value, sent once the resource has fully started |

## Cleanup and restarts

- When a player disconnects, their membership is removed.
- When your resource stops, its players return to bucket `0` and its routes are deleted.
- When `feather-routing` stops, every managed player returns to bucket `0` and all handles become invalid.

After a Routing restart your stored `routeId` values are stale. Listen for `routing.ready.v1`, recreate your routes, and rejoin any players who should still be inside:

```lua
local routeId

local function EnsureRoute()
    local created = exports['feather-routing']:CreateRoute({ key = 'my-resource:lobby' })
    if created.ok then routeId = created.value.routeId end
    return created
end

AddEventHandler('onResourceStop', function(resource)
    if resource == 'feather-routing' then routeId = nil end
end)

AddEventHandler('routing.ready.v1', function()
    EnsureRoute()
    -- rejoin validated players your resource still tracks here
end)

CreateThread(EnsureRoute)
```

## Console tests

Two server console commands check the resource:

- `RoutingContractSmokeTest` runs ownership and lifecycle checks without moving any player.
- `RoutingLiveSmokeTest <source>` briefly routes a connected player and returns them to bucket `0`. Run it only while that player is not in another route.
