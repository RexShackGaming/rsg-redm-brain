---
description: "Resolve RedM control names to hashes and register owned key listeners with feather-toolkit ResolveControl, RegisterKeyListener and RemoveKeyListener."
---

# Keys and Controls <Badge type="info" text="Client" />

`feather-toolkit` maps readable control names to RedM control hashes and runs callbacks when a control is pressed. Key listeners belong to the resource that registered them and are dropped when it stops. See [Toolkit](/api/Toolkit) for result envelopes and ownership rules.

## ResolveControl

```lua
exports['feather-toolkit']:ResolveControl(control)
```

Turns a control name into its hash.

| Parameter | Type | Description |
| --- | --- | --- |
| `control` | string or number | A name from the [named controls](#named-controls) table (case-insensitive), or a hash. Numbers are returned unchanged. |

**Returns** `value = number`, the control hash. Note that `value` is the number itself, not a table.

**Errors** `invalid_input` with message `Unknown control name.` for names not in the table.

```lua
local result = exports['feather-toolkit']:ResolveControl('pgdn')
if result.ok then
    print(('PGDN = 0x%X'):format(result.value)) -- PGDN = 0x3C3DD371
end
```

## RegisterKeyListener

```lua
exports['feather-toolkit']:RegisterKeyListener(control, callback, mode)
```

Checks the control every frame and runs `callback` when it fires.

| Parameter | Type | Default | Description |
| --- | --- | --- | --- |
| `control` | string or number | | Control name or hash, resolved with `ResolveControl`. |
| `callback` | function | | Called with no arguments when the control fires. |
| `mode` | string | `'just_pressed'` | `'just_pressed'` or `'pressed'`. See [Edge modes](#edge-modes). |

**Returns** `value = { id = string, mode = string }`. `id` (for example `key:6`) is the owned id for `RemoveKeyListener`.

**Errors**

| Code | When |
| --- | --- |
| `invalid_input` | The control cannot be resolved, the callback is not callable, or `mode` is not one of the two values. |
| `limit_exceeded` | 128 listeners already exist. The limit (`Config.MaxKeyListeners`) is shared by all resources. |
| `unauthenticated` | No calling resource could be identified. |

Errors thrown inside your callback are caught and printed as `[feather-toolkit] key callback failed: ...`. They do not stop other listeners. The callback runs inside the toolkit's frame loop, so keep it short and start a thread for anything that waits.

```lua
local listener = exports['feather-toolkit']:RegisterKeyListener('F6', function()
    TriggerEvent('my-camp:toggleMenu')
end)

if not listener.ok then
    print(('RegisterKeyListener failed: %s (%s)'):format(listener.code, listener.message))
    return
end

local campMenuKey = listener.value.id
```

## RemoveKeyListener

```lua
exports['feather-toolkit']:RemoveKeyListener(id)
```

Removes a listener the calling resource registered.

| Parameter | Type | Description |
| --- | --- | --- |
| `id` | string | Owned id from `RegisterKeyListener`. |

**Returns** `value = { removed = true, id = string }`.

**Errors** `not_found` if no listener has that id, `forbidden` if it belongs to another resource, `unauthenticated` if no calling resource could be identified.

```lua
local removed = exports['feather-toolkit']:RemoveKeyListener(campMenuKey)
if not removed.ok then
    print('RemoveKeyListener failed:', removed.code)
end
```

All listeners your resource owns are removed when the resource stops.

## Edge modes

| Mode | Behaviour |
| --- | --- |
| `just_pressed` (default) | Fires once each time the control goes down. Checked with `IS_DISABLED_CONTROL_JUST_PRESSED`, so it also fires when the control is disabled. |
| `pressed` | Meant for callbacks that should run while the control is held. |

::: warning
In feather-toolkit `0.3.0`, `pressed` mode checks `IS_CONTROL_JUST_PRESSED` and falls back to `IS_DISABLED_CONTROL_JUST_PRESSED`. Both are edge checks, so in this version `pressed` also fires once per press, not every frame while held. If you need code to run every frame while a control is held, poll `IsControlPressed` in your own loop instead of relying on `pressed`.
:::

## Named controls

Names are matched case-insensitively. Any control not listed here can still be used by passing its hash.

| Name | Hash | Name | Hash | Name | Hash |
| --- | --- | --- | --- | --- | --- |
| `A` | `0x7065027D` | `B` | `0x4CC0E2FE` | `C` | `0x9959A6F0` |
| `D` | `0xB4E465B4` | `E` | `0xCEFD9220` | `F` | `0xB2F377E8` |
| `G` | `0x760A9C6F` | `H` | `0x24978A28` | `I` | `0xC1989F95` |
| `J` | `0xF3830D8E` | `L` | `0x80F28E95` | `M` | `0xE31C6A41` |
| `N` | `0x4BC9DABB` | `O` | `0xF1301666` | `P` | `0xD82E0BD2` |
| `Q` | `0xDE794E3E` | `R` | `0xE30CD707` | `S` | `0xD27782E3` |
| `U` | `0xD8F73058` | `V` | `0x7F8D09B8` | `W` | `0x8FD015D8` |
| `X` | `0x8CC9CD42` | `Z` | `0x26E9DC00` | `1` | `0xE6F612E4` |
| `2` | `0x1CE6D9EB` | `3` | `0x4F49CC4C` | `4` | `0x8F9F9E58` |
| `5` | `0xAB62E997` | `6` | `0xA1FDE2A6` | `7` | `0xB03A913B` |
| `8` | `0x42385422` | `F1` | `0xA8E3F467` | `F4` | `0x1F6D95E5` |
| `F6` | `0x3C0A40F2` | `UP` | `0x6319DB71` | `DOWN` | `0x05CA7C52` |
| `LEFT` | `0xA65EBAB4` | `RIGHT` | `0xDEB34313` | `PGUP` | `0x446258B6` |
| `PGDN` | `0x3C3DD371` | `ENTER` | `0xC7B5340A` | `BACKSPACE` | `0x156F7119` |
| `SPACEBAR` | `0xD9D0E1C0` | `SHIFT` | `0x8FFC75D6` | `CTRL` | `0xDB096B85` |
| `LALT` | `0x8AAA0AD4` | `TAB` | `0xB238FE0B` | `DEL` | `0x4AF4D473` |
| `LEFTBRACKET` | `0x430593AA` | `RIGHTBRACKET` | `0xA5BDCD3C` | `MOUSE1` | `0x07CE1E61` |
| `MOUSE2` | `0xF84FA74F` | `MOUSE3` | `0xCEE12B50` | `MWUP` | `0x3076E97C` |

There are no named entries for `K`, `T`, `Y`, `9`, `0` or the other function keys.
