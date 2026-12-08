---
title: "Notifications"
description: "Send RedM notifications from the server with feather-core SendNotification, register notification providers, and show local ones with feather-notify."
---

# Notifications <Badge type="info" text="Server" /> <Badge type="info" text="Client" />

`feather-core` validates and routes notification requests on the server but draws nothing itself. A notification provider presents them; `feather-notify` is the default provider and also lets client code show notifications locally. Notifications are presentation only, so a failed notification should never undo the gameplay action that triggered it.

## SendNotification

<Badge type="info" text="Server" />

```lua
exports['feather-core']:SendNotification(request, providerName)
```

| Parameter | Type | Description |
| --- | --- | --- |
| `request` | table | Notification fields, below. |
| `providerName` | string | Optional. Send through a specific provider instead of the default. |

### Request fields

| Field | Type | Required | Notes |
| --- | --- | --- | --- |
| `source` | integer | Yes | A connected player's server ID. |
| `style` | string | No | Defaults to `right`. See styles below. |
| `message` | string | Yes | Non-empty, up to `maxMessageLength` bytes (512). |
| `duration` | integer | No | Milliseconds, 1 to `maxDurationMs` (15000). Defaults to `3000`. |
| `title` | string | By style | Required for `advanced`, `top_banner`, `mission_failed` and `warning`. Up to 256 bytes. |
| `location` | string | No | Label for the `location` style. Up to 256 bytes. |
| `dictionary` | string | No | Texture dictionary. Up to 128 bytes. |
| `icon` | string | No | Icon name. Up to 128 bytes. |
| `color` | string | No | Color name. Up to 128 bytes. |
| `quality` | integer | No | Native quality value, signed 32-bit range. |
| `audioSource` | string | No | Audio source. Up to 128 bytes. |
| `audioName` | string | No | Audio name. Up to 128 bytes. |

Any other field is rejected.

### Styles

`tooltip`, `advanced`, `location`, `right`, `left`, `top_banner`, `advanced_right`, `top`, `center`, `standard`, `bottom_right`, `mission_failed`, `dead_player`, `warning`.

| Style | Required | Fields `feather-notify` uses |
| --- | --- | --- |
| `tooltip` | `message` | `duration` |
| `right`, `left`, `top`, `standard`, `bottom_right` | `message` | `duration` |
| `center` | `message` | `color`, `duration` |
| `location` | `message` | `location`, `duration` |
| `advanced` | `title`, `message` | `dictionary`, `icon`, `color`, `duration` |
| `advanced_right` | `message` | `dictionary`, `icon`, `color`, `quality`, `duration` |
| `top_banner`, `mission_failed` | `title`, `message` | `duration` |
| `dead_player` | `message` | `audioSource`, `audioName`, `duration` |
| `warning` | `title`, `message` | `audioSource`, `audioName`, `duration` |

### What Core checks

1. The request is valid and the target is connected. Otherwise `invalid_input`.
2. The target is within the per-player dispatch rate: `Config.NotificationRegistry.maxCallsPerWindow` (20) per `rateWindowMs` (1000). Otherwise `rate_limited`, with `retryAfterMs`, `maxCalls` and `windowMs` in `details`.
3. A notification provider is registered. Otherwise `provider_unavailable`.
4. The provider advertises the style and the request fits the limits it advertises. Otherwise `provider_unavailable`.
5. The provider's `Send` returns an envelope. A provider error or a non-envelope result returns `provider_unavailable`; a failure is never reported as success.

**Returns** the provider's envelope. With `feather-notify` that is `ok = true` with `{ dispatched = true, style }`. `dispatched` means the provider accepted the request and sent it to the client; it does not confirm the player saw it.

```lua
local result = exports['feather-core']:SendNotification({
    source = source,
    style = 'top_banner',
    title = 'General Store',
    message = 'Purchase complete.',
    duration = 4000
})

if not result.ok then
    -- The purchase already succeeded; just log the notification failure.
    print(('notification failed: %s'):format(result.code))
end
```

::: warning
Do not retry `rate_limited` or `provider_unavailable` in a tight loop. Without a provider installed, every request returns `provider_unavailable`.
:::

### Core limits

These live in `Config.NotificationRegistry` in Core's `config.lua`:

| Setting | Default |
| --- | --- |
| `maxMessageLength` | `512` |
| `maxTitleLength` | `256` |
| `maxLocationLength` | `256` |
| `maxIdentifierLength` | `128` (dictionary, icon, color, audio fields) |
| `maxDurationMs` | `15000` |
| `minQuality` / `maxQuality` | `-2147483648` / `2147483647` |
| `rateWindowMs` | `1000` (100 to 60000) |
| `maxCallsPerWindow` | `20` (1 to 1000) |

## RegisterNotificationProvider

<Badge type="info" text="Server" />

```lua
exports['feather-core']:RegisterNotificationProvider(name, implementation, options)
```

Registers a provider of kind `notification`. Use this to replace or sit alongside `feather-notify`.

| Parameter | Type | Description |
| --- | --- | --- |
| `name` | string | Provider name. Lowercase letters, digits, `_`, `.` and `-`, starting with a letter. |
| `implementation` | table | Must have `Send(request)`, which returns a result envelope. |
| `options` | table | `contract` (default `1`), `default` (default `true`), `capabilities`, `health`. |

`capabilities` must contain:

- `styles`: a table of style name to `true` for each style you present.
- `limits`: integers `maxMessageLength`, `maxTitleLength`, `maxLocationLength`, `maxIdentifierLength`, `maxDurationMs`, `minQuality` and `maxQuality`.

If `limits` is missing or invalid, every send through the provider fails with `provider_unavailable`. `Send` receives a copy of the validated request, including `source` and the defaulted `style` and `duration`.

**Returns** the same envelope as [`RegisterProvider`](/api/Providers). Only one default provider is allowed per kind, so if `feather-notify` is running, register with `default = false` and pass your name to `SendNotification`, or stop `feather-notify`.

```lua
local registered = exports['feather-core']:RegisterNotificationProvider('my-notify', {
    Send = function(request)
        TriggerClientEvent('my-notify:show', request.source, request.style, request.message, request.duration)
        return { ok = true, value = { dispatched = true, style = request.style } }
    end
}, {
    contract = 1,
    default = false,
    capabilities = {
        styles = { right = true, left = true },
        limits = {
            maxMessageLength = 256,
            maxTitleLength = 128,
            maxLocationLength = 128,
            maxIdentifierLength = 64,
            maxDurationMs = 10000,
            minQuality = 0,
            maxQuality = 10
        }
    }
})

if registered.ok then
    exports['feather-core']:SendNotification({ source = source, message = 'Hello' }, 'my-notify')
end
```

## feather-notify

`feather-notify` is the optional default provider. It registers as the default `notification` provider when Core is ready (retrying with backoff), advertises all 14 styles and its configured limits, and draws them with RedM natives on the client. This section documents version `0.2.0`.

### Installation

Start it after Core:

```cfg
ensure feather-core
ensure feather-notify
```

If an update changes its `fxmanifest.lua` or file list, run `refresh` or restart the server before restarting the resource. Restarting only the resource can keep the old file list loaded.

Registration waits for Core to report ready, then tries up to `providerRegistrationAttempts` times with a doubling delay. It stops early on `conflict`, `invalid_input`, `forbidden` or `unsupported_contract`, and prints `[feather-notify] provider registration failed code=...` to the server console if it gives up. `conflict` usually means another resource already holds the default `notification` provider. When `feather-core` restarts, Notify registers again on its own.

### Disabling or replacing it

Remove `ensure feather-notify` to disable it. Core and gameplay resources keep running, and server notification requests return `provider_unavailable`. Do not remove `feather-core`.

To replace it, stop `feather-notify` and register your own default provider with [`RegisterNotificationProvider`](#registernotificationprovider), advertising the styles and limits you support. Resources that call `SendNotification` need no changes as long as your provider supports the styles and fields they send.

### ShowNotification

<Badge type="info" text="Client" />

```lua
exports['feather-notify']:ShowNotification(request)
```

Shows a notification to the local player without going through the server. Takes the same fields as `SendNotification` except `source`. `duration` defaults to `defaultDurationMs` (3000).

**Returns** `ok = true` with `{ displayed = true, style }` after validation and the native call.

| Code | When |
| --- | --- |
| `invalid_input` | Bad style, field, type or bound, or a missing required title. |
| `rate_limited` | More than `clientMaxCallsPerWindow` (20) per `clientRateWindowMs` (1000), or more than `maxTimedPresentations` (8) timed notifications (`mission_failed`, `dead_player`, `warning`) at once. |
| `presentation_failed` | The native call failed. |

Notify is optional, so check that it is running (or wrap the call in `pcall`) before calling it directly:

```lua
-- Client
if GetResourceState('feather-notify') == 'started' then
    local result = exports['feather-notify']:ShowNotification({
        style = 'tooltip',
        message = 'Press E to open the door.',
        duration = 2000
    })
    if not result.ok then print(result.code) end
end
```

### GetCapabilities

<Badge type="info" text="Server" />

```lua
exports['feather-notify']:GetCapabilities()
```

Returns `ok = true` with `{ resource, contract = 1, version, state = 'ready', features }`. `features` contains `presentation = 1`, `provider = 1`, `styles` (style name to `true`) and `limits` (the active limits table).

```lua
local caps = exports['feather-notify']:GetCapabilities()
if caps.ok and caps.value.features.styles.warning then
    -- warning style is available
end
```

### Configuration

`feather-notify`'s `config.lua` holds its own limits, which it advertises to Core. Most servers should keep the defaults.

| Setting | Default | Purpose |
| --- | --- | --- |
| `maxMessageLength` | `512` | Longest message, in bytes. |
| `maxTitleLength` | `256` | Longest title, in bytes. |
| `maxLocationLength` | `256` | Longest location label, in bytes. |
| `maxIdentifierLength` | `128` | Longest dictionary, icon, color or audio identifier, in bytes. |
| `maxDurationMs` | `15000` | Longest allowed duration. |
| `defaultDurationMs` | `3000` | Duration used when a request omits one. |
| `minQuality` / `maxQuality` | `-2147483648` / `2147483647` | Bounds for `quality`. |
| `providerRegistrationAttempts` | `5` | Registration attempts (capped at 20). |
| `providerRegistrationBaseDelayMs` | `500` | First retry delay, doubled after each failed attempt. |
| `providerRegistrationMaxDelayMs` | `5000` | Longest retry delay. |
| `clientRateWindowMs` | `1000` | Window for the local presentation rate limit. |
| `clientMaxCallsPerWindow` | `20` | Local presentations accepted per window. |
| `maxTimedPresentations` | `8` | Timed notifications (`mission_failed`, `dead_player`, `warning`) shown at once. |

A request must fit both Core's limits and the provider's. Core rejects a request the provider cannot handle before dispatch, so a stricter provider never silently drops a request Core accepted.

## Smoke tests

Server console:

```text
CoreNotificationSmokeTest <serverId>
CoreNotificationAvailabilityTest <serverId> <available|unavailable>
CoreNotificationRateRecoveryTest <serverId>
NotifyContractSmokeTest <serverId>
```

Client F8 console (with `feather-notify`):

```text
NotifyClientSmokeTest
NotifyClientLimitSmokeTest
NotifyStyleSmokeTest
```

`NotifyStyleSmokeTest` shows every style; check them visually.

The `feather-notify` repository also has an offline contract test that runs in its CI. With Lua 5.4 installed, run it from the resource folder:

```text
lua5.4 tests/contract_validation.lua
```
