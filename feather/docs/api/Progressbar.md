---
description: "Queued RedM progress bars with feather-toolkit StartProgress, GetProgress and CancelProgress: linear and circle themes, callbacks, limits."
---

# Progress Bar <Badge type="info" text="Client" />

`feather-toolkit` shows a timed progress bar at the bottom center of the screen. Requests from all resources go through one first-in, first-out queue, so only one bar is visible at a time. Each request belongs to the resource that started it. See [Toolkit](/api/Toolkit) for result envelopes and ownership rules.

## StartProgress

```lua
exports['feather-toolkit']:StartProgress(spec, callback)
```

Validates the request, adds it to the queue and shows it as soon as no other bar is active.

| Field | Type | Default | Description |
| --- | --- | --- | --- |
| `message` | string | | Text shown on the bar. Required. Trimmed, must not be empty, must not contain control characters, at most 160 characters. |
| `durationMs` | integer | | How long the bar runs, in milliseconds. Required. Whole number from `100` to `600000`. |
| `theme` | string | `'linear'` | `'linear'`, `'circle'` or `'innercircle'`. See [Themes](#themes). |
| `color` | string | `'#7c2d2d'` | Six-digit hex color in `#rrggbb` form. Stored in lowercase. |
| `widthPercent` | integer | `20` | Width of the progress element as a percentage of screen width, from `5` to `100`. |

No other fields are accepted. A spec with any extra key, such as `time` or `width` from the legacy API, is rejected with `invalid_input`.

| Parameter | Type | Description |
| --- | --- | --- |
| `callback` | function, optional | Called once when the request finishes, with a result envelope `{ ok = true, value = { id, outcome } }`. `outcome` is `'completed'` or `'cancelled'`. |

**Returns** `value` with a snapshot of the request:

| Field | Type | Description |
| --- | --- | --- |
| `id` | string | Owned id, for example `progress:3`. |
| `state` | string | `'active'` if it is showing now, `'queued'` if it is waiting. |
| `message` | string | The trimmed message. |
| `durationMs` | number | The duration. |
| `theme` | string | The theme. |

**Errors**

| Code | When |
| --- | --- |
| `invalid_input` | `spec` is not a table, has an unknown field, or a field fails validation, or `callback` is not callable. |
| `limit_exceeded` | 16 requests (active plus queued, across all resources) already exist. |
| `unauthenticated` | No calling resource could be identified. |

```lua
local ped = PlayerPedId()

local started = exports['feather-toolkit']:StartProgress({
    message = 'Preparing supplies',
    durationMs = 5000,
    theme = 'linear',
    color = '#7c2d2d',
    widthPercent = 20
}, function(result)
    if not result.ok then return end

    if result.value.outcome == 'completed' then
        TriggerServerEvent('my-camp:suppliesReady')
    else
        ClearPedTasks(ped)
    end
end)

if not started.ok then
    print(('StartProgress failed: %s (%s)'):format(started.code, started.message))
    return
end

local suppliesProgress = started.value.id
print('Progress state:', started.value.state) -- 'active' or 'queued'
```

::: info
The bar is display only. The toolkit does not take NUI focus, freeze the player or play an animation, and the player cannot cancel it with a key. Lock controls or play animations yourself if your action needs that, and call `CancelProgress` when the action is interrupted.
:::

## GetProgress

```lua
exports['feather-toolkit']:GetProgress(id)
```

Returns the current snapshot of a request the calling resource started.

| Parameter | Type | Description |
| --- | --- | --- |
| `id` | string | Owned id from `StartProgress`. |

**Returns** the same snapshot as `StartProgress`: `{ id, state, message, durationMs, theme }`.

**Errors** `not_found` if no request has that id, `forbidden` if it belongs to another resource, `unauthenticated` if no calling resource could be identified.

Finished requests are removed right away, so `GetProgress` returns `not_found` once a request has completed or been cancelled.

```lua
local current = exports['feather-toolkit']:GetProgress(suppliesProgress)
if current.ok then
    print(current.value.id, current.value.state)
elseif current.code == 'not_found' then
    print('Progress already finished')
end
```

## CancelProgress

```lua
exports['feather-toolkit']:CancelProgress(id)
```

Cancels a request the calling resource started, whether it is active or still queued. If it was showing, the bar closes and the next queued request starts. The request's callback runs with `outcome = 'cancelled'`.

| Parameter | Type | Description |
| --- | --- | --- |
| `id` | string | Owned id from `StartProgress`. |

**Returns** `value = { id = string, cancelled = true, wasActive = boolean }`. `wasActive` is `true` if the bar was on screen when cancelled.

**Errors** `not_found`, `forbidden` or `unauthenticated`, as for `GetProgress`.

```lua
AddEventHandler('my-camp:playerMoved', function()
    if not suppliesProgress then return end

    local cancelled = exports['feather-toolkit']:CancelProgress(suppliesProgress)
    if cancelled.ok then
        print('Cancelled, was active:', cancelled.value.wasActive)
    end
    suppliesProgress = nil
end)
```

## Themes

| Theme | Appearance |
| --- | --- |
| `linear` | A flat bar that fills from left to right over `durationMs`, with the message inside it. |
| `circle` | A spinning ring in `color` with the message underneath. |
| `innercircle` | The same ring with a seconds countdown in its center. |

## Queue and lifecycle

- Requests run one at a time in the order they were started, across all resources.
- The queue holds at most 16 requests in total (`Config.Progress.MaxQueue`). Extra requests fail with `limit_exceeded`.
- A request completes when its duration ends in the NUI page. Its callback then runs with `outcome = 'completed'`.
- Errors thrown in a callback are caught and printed. They do not block the queue.
- When the owning resource stops, its active and queued requests are cancelled and removed **without** running their callbacks.
- When `feather-toolkit` stops, the bar is hidden and the whole queue is cleared.

The limits come from `config.lua` in the toolkit:

| Setting | Default |
| --- | --- |
| `Progress.MaxQueue` | `16` |
| `Progress.MinDurationMs` | `100` |
| `Progress.MaxDurationMs` | `600000` |
| `Progress.MaxMessageLength` | `160` |

Run `ToolkitProgressSmokeTest` in F8 to check that two queued bars finish in order.

## Standalone feather-progressbar

::: warning Legacy
`feather-progressbar` is a separate, older resource that still exists. It uses an `initiate()` object instead of named exports and result envelopes, and has no per-resource ownership. New code should use the toolkit exports above.
:::

Install it with `ensure feather-progressbar`, then create the API object on the client:

```lua
local progressbar = exports['feather-progressbar']:initiate()
```

### progressbar.start

```lua
progressbar.start(message, milliseconds, callback, theme, color, width, focus)
```

| Parameter | Type | Default | Description |
| --- | --- | --- | --- |
| `message` | string | | Text to display. |
| `milliseconds` | number | | Duration in milliseconds. |
| `callback` | function | | Called when the bar finishes. |
| `theme` | string | `'linear'` | `'linear'`, `'circle'` or `'innercircle'`. |
| `color` | string | `'rgb(124, 45, 45)'` | Any CSS color, for example `'#ff0000'`. |
| `width` | string | `'20vw'` | CSS width of the linear bar. |
| `focus` | boolean | `true` | Takes NUI focus while the bar runs. Pass `false` to leave input with the game. |

```lua
progressbar.start('Loading...', 20000, function()
    print('Done')
end, 'linear', '#ff0000', '20vw')
```

While the bar has focus, the player can press Escape to cancel it.

### progressbar.onCancel

```lua
progressbar.onCancel(function()
    ClearPedTasks(PlayerPedId())
end)
```

Registers the function called when the player cancels with Escape. Only one cancel handler is stored for the whole resource, so the most recent call replaces any earlier one, including one set by another resource.

### cancelCurrentProgressBar

```lua
exports['feather-progressbar']:cancelCurrentProgressBar()
```

Closes the current bar, releases NUI focus and clears the queue. It does not call the `onCancel` handler.

The resource also `provide`s `progressBars`, so scripts written for `exports.progressBars:startUI(time, text)` keep working. Start one bar at a time: the UI ignores a new `start` while a bar is already running.
