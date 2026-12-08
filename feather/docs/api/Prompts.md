---
description: "Owned RedM UI prompts with feather-toolkit: CreatePrompt, ShowPromptGroup, IsPromptCompleted, SetPromptEnabled and RemovePrompt, click or hold."
---

# Prompts <Badge type="info" text="Client" />

`feather-toolkit` registers in-game prompts (the button hints in the lower right of the screen) for your resource and deletes them when your resource stops. See [Toolkit](/api/Toolkit) for result envelopes and ownership rules.

A typical prompt loop:

1. Pick a prompt group id and create one or more prompts with that `groupId`.
2. Every frame the player is in range, call `ShowPromptGroup`.
3. Every frame, call `IsPromptCompleted` for each prompt and react when it returns `true`.
4. Call `RemovePrompt` when you no longer need it, or let resource-stop cleanup handle it.

## CreatePrompt

```lua
exports['feather-toolkit']:CreatePrompt(spec)
```

Registers a prompt bound to a control.

| Field | Type | Default | Description |
| --- | --- | --- | --- |
| `control` | number | | Control hash, as an integer. Required. Use [ResolveControl](/api/Keys#resolvecontrol) to turn a name such as `'G'` into a hash. |
| `label` | string | `'Interact'` | Text shown next to the button. |
| `groupId` | integer | | Prompt group to add the prompt to. Without it the prompt is not attached to any group. A hash such as `joaat('my-shop')` gives a fixed id you can reuse. |
| `tabIndex` | integer | `0` | Tab within the group. |
| `enabled` | boolean | `true` | Whether the prompt can be used. |
| `visible` | boolean | `true` | Whether the prompt is shown. |
| `mode` | string | `'click'` | `'hold'` uses standardized hold mode. Any other value uses standard (press) mode. |
| `holdMode` | string | `'MEDIUM_TIMED_EVENT'` | Hold timing passed to `UiPromptSetStandardizedHoldMode`. Only used when `mode = 'hold'`. |
| `pulsing` | boolean | `true` | Urgent pulsing animation. Set `false` to turn it off. |

**Returns** `value = { id = string, handle = number }`. `id` (for example `prompt:3`) is the owned id for the other prompt exports. `handle` is the raw prompt handle.

**Errors** `invalid_input` if `control` is missing or not an integer, or `groupId` or `tabIndex` is not an integer. `unauthenticated` if no calling resource could be identified.

::: warning
`control` must be a number. A control name string is rejected. Resolve it first:

```lua
local control = exports['feather-toolkit']:ResolveControl('G')
```
:::

```lua
local groupId = GetRandomIntInRange(0, 0xffffff)

local control = exports['feather-toolkit']:ResolveControl('G')
if not control.ok then return end

local created = exports['feather-toolkit']:CreatePrompt({
    control = control.value,
    label = 'Open Shop',
    groupId = groupId,
    mode = 'hold'
})

if not created.ok then
    print(('CreatePrompt failed: %s (%s)'):format(created.code, created.message))
    return
end

local shopPrompt = created.value.id
```

## ShowPromptGroup

```lua
exports['feather-toolkit']:ShowPromptGroup(groupId, label)
```

Shows a prompt group for the current frame. Call it every frame while the group should be visible.

| Parameter | Type | Default | Description |
| --- | --- | --- | --- |
| `groupId` | number | | Prompt group id used in `CreatePrompt`. Required. |
| `label` | string | `'Interactions'` | Group title shown with the prompts. |

**Returns** `value = { shown = true, groupId = number }`.

**Errors** `invalid_input` if `groupId` is missing or not numeric.

`ShowPromptGroup` does not check ownership. Any resource can show any group id.

## IsPromptCompleted

```lua
exports['feather-toolkit']:IsPromptCompleted(id)
```

Checks whether the player finished the prompt: pressed it in standard mode, or held it to completion in hold mode.

| Parameter | Type | Description |
| --- | --- | --- |
| `id` | string | Owned id from `CreatePrompt`. |

**Returns** `value = { completed = boolean }`.

After a prompt reports `completed = true`, the next calls return `false` for 500 ms. This stops one press from firing your action on several frames in a row.

**Errors** `not_found` if no prompt has that id, `forbidden` if it belongs to another resource, `unauthenticated` if no calling resource could be identified.

```lua
local shopCoords = vector3(-324.28, 803.39, 116.88)

CreateThread(function()
    while true do
        local sleep = 500
        local distance = #(GetEntityCoords(PlayerPedId()) - shopCoords)

        if distance < 2.0 then
            sleep = 0
            exports['feather-toolkit']:ShowPromptGroup(groupId, 'General Store')

            local state = exports['feather-toolkit']:IsPromptCompleted(shopPrompt)
            if state.ok and state.value.completed then
                TriggerEvent('my-shop:open')
            end
        end

        Wait(sleep)
    end
end)
```

## SetPromptEnabled

```lua
exports['feather-toolkit']:SetPromptEnabled(id, enabled)
```

Enables and shows, or disables and hides, a prompt. Both the enabled and visible states are set to the same value.

| Parameter | Type | Description |
| --- | --- | --- |
| `id` | string | Owned id from `CreatePrompt`. |
| `enabled` | boolean | Only `true` enables the prompt. Any other value, including `nil` or `1`, disables it. |

**Returns** `value = { enabled = boolean }`.

**Errors** `not_found`, `forbidden` or `unauthenticated`, as for `IsPromptCompleted`.

```lua
local isOpen = GetClockHours() >= 8 and GetClockHours() < 20

local updated = exports['feather-toolkit']:SetPromptEnabled(shopPrompt, isOpen)
if not updated.ok then
    print('SetPromptEnabled failed:', updated.code)
end
```

## RemovePrompt

```lua
exports['feather-toolkit']:RemovePrompt(id)
```

Deletes a prompt the calling resource created.

| Parameter | Type | Description |
| --- | --- | --- |
| `id` | string | Owned id from `CreatePrompt`. |

**Returns** `value = { removed = true, id = string }`.

**Errors** `not_found`, `forbidden` or `unauthenticated`, as for `IsPromptCompleted`.

```lua
local removed = exports['feather-toolkit']:RemovePrompt(shopPrompt)
if removed.ok then
    shopPrompt = nil
end
```

All prompts your resource owns are deleted when the resource stops.
