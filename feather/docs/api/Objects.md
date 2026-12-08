---
description: "Spawn and delete owned RedM props with feather-toolkit CreateObject and RemoveEntity: model loading, ground placement, offsets and freezing."
---

# Objects <Badge type="info" text="Client" />

`feather-toolkit` spawns props (objects) for your resource, loading the model for you and deleting the object automatically when your resource stops. See [Toolkit](/api/Toolkit) for result envelopes and ownership rules.

## CreateObject

```lua
exports['feather-toolkit']:CreateObject(spec)
```

Loads the model, creates the object, sets its heading, places it on the ground, applies an optional height offset, freezes it and releases the model.

| Field | Type | Default | Description |
| --- | --- | --- | --- |
| `model` | string or number | | Model name or hash. Required. Must be a valid model. |
| `x` | number | | World X coordinate. Required. |
| `y` | number | | World Y coordinate. Required. |
| `z` | number | | World Z coordinate. Required. |
| `heading` | number | `0.0` | Heading in degrees. |
| `placeOnGround` | boolean | `true` | Calls `PlaceObjectOnGroundProperly`. Set `false` to keep the exact `z`. |
| `groundOffset` | number | `0.0` | Metres added to the object's Z after placement, from `-5` to `5`. |
| `frozen` | boolean | `true` | Freezes the object in place. Set `false` to let physics move it. |
| `networked` | boolean | `true` | Creates a networked object. |
| `scriptHost` | boolean | `true` | Passed to the native's script-host argument. |
| `dynamic` | boolean | `false` | Passed to the native's dynamic argument. |
| `p7` | boolean | `false` | Passed to the native's `p7` argument. |
| `p8` | boolean | `false` | Passed to the native's `p8` argument. |
| `timeoutMs` | number | `10000` | Model load timeout in milliseconds, from `1` to `60000`. |

**Returns** `value = { id = string, entity = number, kind = 'object' }`. `id` (for example `entity:9`) is the owned id for `RemoveEntity`. `entity` is the game handle for use with other natives.

**Errors**

| Code | When |
| --- | --- |
| `invalid_input` | `spec` is not a table, a coordinate is missing, the model or timeout is invalid, or `groundOffset` is outside `-5` to `5`. |
| `timeout` | The model did not load in time. `details.model` holds the hash. |
| `create_failed` | The game did not return an object. |
| `unauthenticated` | No calling resource could be identified. |

::: info
`groundOffset` is checked after the object has been created. An out-of-range value deletes the new object and returns `invalid_input`.
:::

Call `CreateObject` from a thread, because model loading waits.

```lua
CreateThread(function()
    local ped = PlayerPedId()
    local coords = GetOffsetFromEntityInWorldCoords(ped, 0.0, 1.5, 0.0)

    local result = exports['feather-toolkit']:CreateObject({
        model = 'p_package09',
        x = coords.x,
        y = coords.y,
        z = coords.z,
        heading = GetEntityHeading(ped),
        networked = false
    })

    if not result.ok then
        print(('CreateObject failed: %s (%s)'):format(result.code, result.message))
        return
    end

    local packageId = result.value.id
    local packageEntity = result.value.entity
    SetEntityAlpha(packageEntity, 200, false)
end)
```

## RemoveEntity

```lua
exports['feather-toolkit']:RemoveEntity(id)
```

Deletes an object or ped the calling resource created. Objects are removed with `DeleteObject`, peds with `DeleteEntity`. If the entity no longer exists in the world, the toolkit still drops its record and returns success.

| Parameter | Type | Description |
| --- | --- | --- |
| `id` | string | Owned id from `CreateObject` or `CreatePed`, for example `entity:9`. |

**Returns** `value = { removed = true, id = string }`.

**Errors** `not_found` if no entity has that id, `forbidden` if it belongs to another resource, `unauthenticated` if no calling resource could be identified.

```lua
local removed = exports['feather-toolkit']:RemoveEntity(packageId)
if not removed.ok then
    print('RemoveEntity failed:', removed.code)
end
```

Every object your resource owns is deleted when the resource stops, so you do not need cleanup code in `onResourceStop`.
