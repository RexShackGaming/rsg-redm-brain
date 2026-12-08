---
title: "Events"
description: "Declare, publish and subscribe to versioned server events on the Feather Core event broker, with payload limits, ordered delivery and owner cleanup."
---

# Events <Badge type="info" text="Server" />

`feather-core` includes a server-side event broker. A resource declares a versioned event it owns, other resources subscribe to it, and only the declaring resource can publish it. Delivery is synchronous, in subscription order, and each listener gets its own copy of the payload.

::: info Not network events
The broker runs inside the server only. It does not send anything to clients. The old client game-event watcher (`RegisterEventListener`, `DevMode`) has been removed from Core.
:::

## DeclareEvent

```lua
exports['feather-core']:DeclareEvent(name, options)
```

Declares an event owned by the calling resource.

| Parameter | Type | Description |
| --- | --- | --- |
| `name` | string | Event name ending in a version suffix, for example `shop.purchased.v1`. |
| `options` | table | Optional settings, below. |

| Option | Type | Default | Description |
| --- | --- | --- | --- |
| `contract` | number | from the `.vN` suffix | Positive integer contract number. |
| `validatePayload` | function | none | `function(payload)` returning `true`, or `false, reason`. |
| `maxPayloadBytes` | number | `Config.EventBroker.maxPayloadBytes` (32768) | Largest JSON-encoded payload. Minimum 64. |
| `maxDepth` | number | `Config.EventBroker.maxDepth` (12) | Maximum nesting, 1 to 32. |
| `maxNodes` | number | `Config.EventBroker.maxNodes` (2048) | Maximum total values, 1 to 10000. |
| `maxSubscribers` | number | `Config.EventBroker.maxSubscribers` (128) | Maximum listeners. |

**Returns** `ok = true` with `{ event, owner, contract }`.

| Code | When |
| --- | --- |
| `invalid_input` | The name has no version suffix, the contract is not a positive integer, or `validatePayload` is not callable. |
| `conflict` | The event is already declared. |

```lua
CreateThread(function()
    if not exports['feather-core']:AwaitReady(30000).ok then return end

    local declared = exports['feather-core']:DeclareEvent('shop.purchased.v1', {
        maxPayloadBytes = 1024,
        maxDepth = 3,
        validatePayload = function(payload)
            if type(payload.characterId) ~= 'string' then
                return false, 'characterId is required.'
            end
            return true
        end
    })

    if not declared.ok then
        print(('event declaration failed: %s'):format(declared.code))
    end
end)
```

## PublishEvent

```lua
exports['feather-core']:PublishEvent(name, payload)
```

Delivers a payload to every subscriber. Only the resource that declared the event may publish it.

| Parameter | Type | Description |
| --- | --- | --- |
| `name` | string | A declared event name. |
| `payload` | table | Plain data: strings, finite numbers, booleans and tables with string or number keys. No functions or cycles. |

Before delivery, Core checks plain data, `maxDepth` and `maxNodes`, then the encoded size, then `validatePayload`.

**Returns** `ok = true` with `{ delivered, failed }`, the number of listeners that ran without and with an error. A listener error is logged and does not stop delivery to the others.

| Code | When |
| --- | --- |
| `not_found` | The event is not declared. |
| `forbidden` | The calling resource did not declare the event. |
| `invalid_input` | The payload is not bounded plain data, or `validatePayload` rejected it. |
| `payload_too_large` | The encoded payload exceeds `maxPayloadBytes`. |

```lua
local published = exports['feather-core']:PublishEvent('shop.purchased.v1', {
    characterId = characterId,
    item = 'apple',
    quantity = 2
})

if not published.ok then
    print(('publish failed: %s'):format(published.code))
end
```

## SubscribeEvent

```lua
exports['feather-core']:SubscribeEvent(name, listener)
```

Adds a listener to a declared event.

| Parameter | Type | Description |
| --- | --- | --- |
| `name` | string | A declared event name. |
| `listener` | function | `function(payload, meta)`. `meta` is `{ event, contract, publisher }`. |

**Returns** `ok = true` with `{ token, event }`. Keep the token to unsubscribe.

| Code | When |
| --- | --- |
| `not_found` | The event is not declared yet. |
| `invalid_input` | `listener` is not callable. |
| `limit_exceeded` | The event has reached `maxSubscribers`. |

Listeners run in the order they subscribed. Each receives its own copy of the payload, so changing it does not affect other listeners.

```lua
local subscription = exports['feather-core']:SubscribeEvent('core.session.ready.v1', function(session, meta)
    print(('%s: character %s is ready on source %s'):format(meta.event, session.characterId, session.source))
end)

if not subscription.ok then
    print(('subscribe failed: %s'):format(subscription.code))
end
```

::: tip
You can only subscribe after the owning resource has declared the event. If that resource may start after yours, retry on `not_found` or wait until it reports ready.
:::

## UnsubscribeEvent

```lua
exports['feather-core']:UnsubscribeEvent(token)
```

Removes a subscription. A resource can only remove its own subscriptions.

| Parameter | Type | Description |
| --- | --- | --- |
| `token` | string | Token from `SubscribeEvent`. |

**Returns** `ok = true` with `true`, or `invalid_input`, `forbidden` (another resource's subscription) or `not_found`.

```lua
local removed = exports['feather-core']:UnsubscribeEvent(subscription.value.token)
```

## GetEvents

```lua
exports['feather-core']:GetEvents()
```

Returns `ok = true` with every declared event, sorted by name. Each entry has `event`, `owner`, `contract`, `subscribers` (count), `maxPayloadBytes`, `maxDepth` and `maxNodes`.

```lua
local events = exports['feather-core']:GetEvents()
if events.ok then
    for _, event in ipairs(events.value) do
        print(event.event, event.owner, event.subscribers)
    end
end
```

## Cleanup on resource stop

When a resource stops, Core removes the events it declared (with their subscribers) and every subscription it held on other events.

## Core events

Core declares these events. Payloads always include the listed fields.

| Event | Required fields |
| --- | --- |
| `core.account.connected.v1` | `source`, `accountId`, `state` |
| `core.account.disconnected.v1` | `source`, `accountId`, `state` |
| `core.session.ready.v1` | `source`, `accountId`, `characterId`, `sessionId`, `state` |
| `core.session.leaving.v1` | `source`, `accountId`, `characterId`, `sessionId`, `state` |
| `core.session.left.v1` | `source`, `accountId`, `characterId`, `sessionId`, `state` |
| `core.provider.registered.v1` | `kind`, `name`, `owner`, `contract` |
| `core.provider.unregistered.v1` | `kind`, `name`, `owner`, `contract`, `reason` |
| `core.policy.evaluated.v1` | `action`, `source`, `caller`, `correlationId`, `allowed`, `outcome` |
| `core.guard.evaluated.v1` | `action`, `guard`, `owner`, `correlationId`, `allowed`, `outcome` |

See [Accounts](/api/User), [Character Sessions](/api/Character) and [Providers, Policy and Guards](/api/Providers) for what each one means. `feather-character` declares `character.ready.v1`, `character.spawned.v1`, `character.leaving.v1` and `character.left.v1`.

Run `CoreEventSmokeTest` in the server console to check declaration, ordered delivery, payload isolation and cleanup.
