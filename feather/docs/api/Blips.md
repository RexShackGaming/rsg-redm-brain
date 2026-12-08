---
description: "Create and remove owned RedM map blips with feather-toolkit CreateBlip and RemoveBlip: coordinates, blip style, sprite hash and name."
---

# Blips <Badge type="info" text="Client" />

`feather-toolkit` creates map blips at world coordinates and tracks them per resource. Blips are removed automatically when the resource that created them stops. See [Toolkit](/api/Toolkit) for result envelopes and ownership rules.

## CreateBlip

```lua
exports['feather-toolkit']:CreateBlip(spec)
```

Adds a blip for a coordinate, then optionally sets its sprite and name.

| Field | Type | Default | Description |
| --- | --- | --- | --- |
| `x` | number | | World X coordinate. Required. |
| `y` | number | | World Y coordinate. Required. |
| `z` | number | | World Z coordinate. Required. |
| `style` | number | `1664425300` | Blip style hash passed to `BLIP_ADD_FOR_COORDS`. |
| `sprite` | number | | Sprite hash applied with `SetBlipSprite`. Must be numeric. |
| `name` | string | | Label shown for the blip on the map. Converted with `tostring`. |

**Returns** `value = { id = string, handle = number }`. `id` (for example `blip:4`) is the owned id for `RemoveBlip`. `handle` is the raw game blip, which you can pass to other blip natives.

**Errors**

| Code | When |
| --- | --- |
| `invalid_input` | `spec` is not a table, a coordinate is missing or not numeric, or `sprite` is not numeric. |
| `create_failed` | The game did not return a blip. |
| `unauthenticated` | No calling resource could be identified. |

::: warning
`sprite` is passed through `tonumber`, so a sprite name such as `'blip_shop_store'` is rejected. Hash it first with `joaat('blip_shop_store')` or the backtick form `` `blip_shop_store` ``.
:::

```lua
local result = exports['feather-toolkit']:CreateBlip({
    x = -322.25,
    y = 803.97,
    z = 116.95,
    sprite = joaat('blip_shop_store'),
    name = 'General Store'
})

if not result.ok then
    print(('CreateBlip failed: %s (%s)'):format(result.code, result.message))
    return
end

local storeBlip = result.value.id
-- result.value.handle can be used with other blip natives, for example to change its color
```

::: tip
Do not delete `result.value.handle` with the `RemoveBlip` native. Use the `RemoveBlip` export with the owned id so the toolkit stops tracking it.
:::

## RemoveBlip

```lua
exports['feather-toolkit']:RemoveBlip(id)
```

Removes a blip the calling resource created.

| Parameter | Type | Description |
| --- | --- | --- |
| `id` | string | Owned id from `CreateBlip`, for example `blip:4`. |

**Returns** `value = { removed = true, id = string }`.

**Errors** `not_found` if no blip has that id, `forbidden` if it belongs to another resource, `unauthenticated` if no calling resource could be identified.

```lua
local removed = exports['feather-toolkit']:RemoveBlip(storeBlip)
if not removed.ok then
    print('RemoveBlip failed:', removed.code)
end
```

You do not need to call `RemoveBlip` in `onResourceStop`. The toolkit removes every blip your resource owns when it stops.
