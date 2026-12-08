---
description: "Spawn and delete owned RedM peds with feather-toolkit CreatePed and RemoveEntity: model loading, heading, networking and automatic cleanup."
---

# Peds <Badge type="info" text="Client" />

`feather-toolkit` spawns peds for your resource, loading the model for you and deleting the ped automatically when your resource stops. See [Toolkit](/api/Toolkit) for result envelopes and ownership rules.

## CreatePed

```lua
exports['feather-toolkit']:CreatePed(spec)
```

Loads the model, creates the ped, applies a random outfit variation and releases the model.

| Field | Type | Default | Description |
| --- | --- | --- | --- |
| `model` | string or number | | Model name or hash. Required. Must be a valid model. |
| `x` | number | | World X coordinate. Required. |
| `y` | number | | World Y coordinate. Required. |
| `z` | number | | World Z coordinate. Required. |
| `heading` | number | `0.0` | Heading in degrees. |
| `networked` | boolean | `true` | Creates a networked ped. |
| `scriptHost` | boolean | `true` | Passed to the native's script-host argument. |
| `p7` | boolean | `false` | Passed to the native's `p7` argument. |
| `p8` | boolean | `false` | Passed to the native's `p8` argument. |
| `timeoutMs` | number | `10000` | Model load timeout in milliseconds, from `1` to `60000`. |

**Returns** `value = { id = string, entity = number, kind = 'ped' }`. `id` (for example `entity:10`) is the owned id for `RemoveEntity`. `entity` is the game handle for tasks, freezing, invincibility and other ped natives.

**Errors**

| Code | When |
| --- | --- |
| `invalid_input` | `spec` is not a table, a coordinate is missing, or the model or timeout is invalid. |
| `timeout` | The model did not load in time. `details.model` holds the hash. |
| `create_failed` | The game did not return a ped. |
| `unauthenticated` | No calling resource could be identified. |

::: info
The toolkit always applies a random outfit variation to the new ped. It does not freeze the ped, make it invincible or set any behaviour. Do that yourself with `result.value.entity`.
:::

Call `CreatePed` from a thread, because model loading waits.

```lua
CreateThread(function()
    local result = exports['feather-toolkit']:CreatePed({
        model = 'u_f_m_tumgeneralstoreowner_01',
        x = -324.28,
        y = 803.39,
        z = 116.88,
        heading = 285.0,
        networked = false
    })

    if not result.ok then
        print(('CreatePed failed: %s (%s)'):format(result.code, result.message))
        return
    end

    local shopkeeperId = result.value.id
    local shopkeeper = result.value.entity
    FreezeEntityPosition(shopkeeper, true)
    SetEntityInvincible(shopkeeper, true)
    SetBlockingOfNonTemporaryEvents(shopkeeper, true)
end)
```

## Horses and other animals

There is no separate horse or animal export, and the old `FeatherCore.Horse` and `FeatherCore.Ped` classes are not part of the toolkit. A horse is an ordinary ped model, so spawn it with `CreatePed` and set its behaviour with natives on `result.value.entity`.

```lua
CreateThread(function()
    local coords = GetOffsetFromEntityInWorldCoords(PlayerPedId(), 0.0, 3.0, 0.0)

    local result = exports['feather-toolkit']:CreatePed({
        model = 'a_c_horse_americanstandardbred_black',
        x = coords.x,
        y = coords.y,
        z = coords.z,
        heading = GetEntityHeading(PlayerPedId())
    })

    if not result.ok then
        print(('CreatePed failed: %s (%s)'):format(result.code, result.message))
        return
    end

    local horse = result.value.entity
    SetEntityInvincible(horse, true)
    SetPedAsGroupMember(horse, GetPedGroupIndex(PlayerPedId()))
end)
```

The toolkit only owns the spawned handle and its cleanup. Ownership records, stats, tack, storage and saving belong to a stable or horse resource.

## RemoveEntity

```lua
exports['feather-toolkit']:RemoveEntity(id)
```

Deletes a ped or object the calling resource created. This is the same export documented on [Objects](/api/Objects#removeentity). If the ped no longer exists in the world, the toolkit still drops its record and returns success.

| Parameter | Type | Description |
| --- | --- | --- |
| `id` | string | Owned id from `CreatePed` or `CreateObject`, for example `entity:10`. |

**Returns** `value = { removed = true, id = string }`.

**Errors** `not_found` if no entity has that id, `forbidden` if it belongs to another resource, `unauthenticated` if no calling resource could be identified.

```lua
local removed = exports['feather-toolkit']:RemoveEntity(shopkeeperId)
if not removed.ok then
    print('RemoveEntity failed:', removed.code)
end
```

Every ped your resource owns is deleted when the resource stops.
