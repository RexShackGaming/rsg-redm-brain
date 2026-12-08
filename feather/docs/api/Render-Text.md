---
description: "Draw 2D screen text and 3D world text each frame in RedM with feather-toolkit DrawText2D and DrawText3D: position, scale, color, shadow."
---

# Render Text <Badge type="info" text="Client" />

`feather-toolkit` draws text on screen or at a world position. Text only lasts one frame, so call these exports every frame from a loop. They keep no state and have no owner. See [Toolkit](/api/Toolkit) for result envelopes.

## DrawText2D

```lua
exports['feather-toolkit']:DrawText2D(spec)
```

Draws text at a screen position.

| Field | Type | Default | Description |
| --- | --- | --- | --- |
| `text` | string | `''` | Text to draw. Converted with `tostring`. |
| `x` | number | `0.5` | Horizontal screen position, from `0.0` (left) to `1.0` (right). |
| `y` | number | `0.5` | Vertical screen position, from `0.0` (top) to `1.0` (bottom). |
| `scale` | number | `0.35` | Text scale. |
| `color` | table | `{ r = 255, g = 255, b = 255, a = 255 }` | RGBA color. Missing channels default to `255`. |
| `shadow` | boolean | `false` | Adds a black drop shadow. |

**Returns** `value = { drawn = true }`.

**Errors** `invalid_input` if `spec` is not a table.

```lua
CreateThread(function()
    while true do
        Wait(0)
        local result = exports['feather-toolkit']:DrawText2D({
            text = 'Press G to open the shop',
            x = 0.5,
            y = 0.9,
            scale = 0.4,
            color = { r = 247, g = 241, b = 231, a = 230 },
            shadow = true
        })

        if not result.ok then
            print('DrawText2D failed:', result.message)
            break
        end
    end
end)
```

## DrawText3D

```lua
exports['feather-toolkit']:DrawText3D(spec)
```

Projects a world coordinate onto the screen and draws text there. When the point is off screen nothing is drawn.

| Field | Type | Default | Description |
| --- | --- | --- | --- |
| `x` | number | | World X coordinate. Required. |
| `y` | number | | World Y coordinate. Required. |
| `z` | number | | World Z coordinate. Required. |
| `text` | string | `''` | Text to draw. |
| `scale` | number | `0.35` | Text scale. |
| `color` | table | `{ r = 255, g = 255, b = 255, a = 255 }` | RGBA color. Missing channels default to `255`. |
| `shadow` | boolean | `false` | Adds a black drop shadow. |

**Returns** `value = { drawn = boolean }`. `drawn` is `false` when the coordinate is not visible on screen.

**Errors** `invalid_input` if `spec` is not a table or a coordinate is missing.

```lua
local stashCoords = vector3(-324.28, 803.39, 117.5)

CreateThread(function()
    while true do
        local sleep = 500
        if #(GetEntityCoords(PlayerPedId()) - stashCoords) < 10.0 then
            sleep = 0
            exports['feather-toolkit']:DrawText3D({
                x = stashCoords.x,
                y = stashCoords.y,
                z = stashCoords.z,
                text = 'Supply Stash',
                scale = 0.3,
                shadow = true
            })
        end
        Wait(sleep)
    end
end)
```

::: info
The toolkit does not provide font, alignment or background options, and does not draw markers, sprites or rectangles. Use the game natives directly for those.
:::
