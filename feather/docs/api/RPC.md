---
title: "RPC"
description: "Register versioned Feather RPC routes with payload limits, rate limits and session checks, then call them from client or server with CallRPCAsync."
---

# RPC <Badge type="info" text="Shared" />

`feather-core` provides request/response calls between client and server. Routes have versioned names, declared payload and rate limits, and an optional character-session requirement. The server builds the caller's identity itself, so clients can never claim to be another account or character.

## Route names

- Contract route names must end in a version suffix: `inventory.move.v1`, `shop.buy.v2`.
- Names are global. Only one resource can own a route; a second registration fails with `conflict`.
- When the owning resource stops, its routes are removed.
- Make an incompatible change under a new name (`.v2`) instead of changing the existing route.

## RegisterContractRPC

<Badge type="info" text="Server" /> <Badge type="info" text="Client" />

```lua
exports['feather-core']:RegisterContractRPC(name, handler, options)
```

Registers a route whose handler returns a result envelope. On the server, `RegisterRpc` is an alias for the same function.

| Parameter | Type | Description |
| --- | --- | --- |
| `name` | string | Route name ending in `.vN`. |
| `handler` | function | `function(params, source, context)` that returns a result envelope. |
| `options` | table | Optional. Limits and validators, below. |

| Option | Type | Default | Description |
| --- | --- | --- | --- |
| `contract` | number | from the `.vN` suffix | Contract number recorded for diagnostics. |
| `direction` | string | `client_to_server` on the server, `server_to_client` on the client | Which side may call the route. `server_local` routes cannot be called over the network. |
| `requireCharacter` | boolean | `false` | Reject callers without a ready character session. |
| `maxPayloadBytes` | number | `Config.RPCRateLimit.maxPayloadBytes` (65536) | Largest JSON-encoded payload. Minimum 64. |
| `maxDepth` | number | `12` | Maximum table nesting, 1 to 32. |
| `maxNodes` | number | `2048` | Maximum total values in the payload, 1 to 10000. |
| `maxCalls` | number | none | Per-player calls allowed per window on this route. |
| `windowMs` | number | `Config.RPCRateLimit.windowMs` (1000) | Window for `maxCalls`. Minimum 100. |
| `validatePayload` | function | none | `function(params, context)` returning `true`, or `false, reason`. |
| `validateResponse` | function | none | `function(result, context)` returning `true`, or `false, reason`. |

**Returns** `ok = true` with `{ route, owner, contract, direction }`.

| Code | When |
| --- | --- |
| `invalid_input` | The name has no version suffix, the handler or a validator is not callable, or the direction is unknown. |
| `conflict` | The route is already registered. |
| `registration_failed` | The underlying registration was rejected. |

If the handler returns something that is not an envelope, the caller gets `internal_error`. If `validatePayload` fails, the handler is not called and the caller gets `invalid_input` with your reason, or your own error envelope if you return one as `reason`. If `validateResponse` fails, the response is replaced with `internal_error`.

```lua
-- Server
CreateThread(function()
    if not exports['feather-core']:AwaitReady(30000).ok then return end

    local registered = exports['feather-core']:RegisterContractRPC('bank.balance.get.v1', function(params, source, context)
        local balance = GetBalance(context.characterId)
        return { ok = true, value = { balance = balance } }
    end, {
        requireCharacter = true,
        maxPayloadBytes = 64,
        maxDepth = 2,
        maxNodes = 4,
        maxCalls = 5,
        windowMs = 2000,
        validatePayload = function(params)
            return type(params) == 'table' and next(params) == nil, 'No payload fields are accepted.'
        end
    })

    if not registered.ok then
        print(('route registration failed: %s'):format(registered.code))
    end
end)
```

## Request context

On the server, Core builds a `context` table for every incoming request. Clients cannot supply or override any of it.

| Field | Description |
| --- | --- |
| `source` | Calling player's server ID. |
| `correlationId` | Request ID for logs. |
| `route` | Route name. |
| `owner` | Resource that owns the route. |
| `contract` | Route contract number. |
| `accountId` | The caller's account UUID, when they have a connected account. |
| `characterId`, `sessionId`, `generation` | Only on `requireCharacter` routes, from the caller's current session. |

Always derive identity from `context`, never from fields in `params`.

On `requireCharacter` routes, Core checks again when the handler responds. If the session changed in the meantime (logout, character switch, disconnect), the caller gets `character_session_expired` instead of your response. On the client, `context` is not built.

## Limits and checks

Every call arriving at the server passes these checks, in order:

1. Framework-wide rate limit per player: `Config.RPCRateLimit.maxCalls` (30) per `windowMs` (1000 ms). This counts every call, valid or not.
2. The route exists.
3. The route's `direction` allows this side.
4. The route's own `maxCalls` / `windowMs`.
5. A ready character session, if `requireCharacter` is set.
6. Payload contains only plain data (no functions, no cycles, finite numbers, string or number keys) within `maxDepth` and `maxNodes`.
7. Encoded payload size is within `maxPayloadBytes`.
8. `validatePayload`, then the handler, then `validateResponse`.

Rate limits apply only on the server. Timeouts are set by the caller, not the route (see below).

## CallRPCAsync

<Badge type="info" text="Server" /> <Badge type="info" text="Client" />

```lua
exports['feather-core']:CallRPCAsync(name, params, source, timeoutMs)
```

Calls a route on the other side and waits for the response. Must run in a thread.

| Parameter | Type | Description |
| --- | --- | --- |
| `name` | string | Route name. |
| `params` | table | Payload. Defaults to `{}`. |
| `source` | number | Server only: the target player. Pass `nil` from the client. |
| `timeoutMs` | number | Optional. Defaults to `Config.RPCRateLimit.timeoutMs` (10000). Minimum 1000. |

**Returns** what the handler responded with. For a contract route that is a result envelope. If the transport rejects the call before or instead of a handler response, it returns `nil, err`, where `err` is `{ code, message }`.

```lua
-- Client
CreateThread(function()
    local result, transportError = exports['feather-core']:CallRPCAsync('bank.balance.get.v1', {})

    if type(result) ~= 'table' then
        print(('rpc failed: %s'):format(transportError and transportError.code or 'no_response'))
        return
    end

    if not result.ok then
        print(('rejected: %s'):format(result.code))
        return
    end

    print(('balance: %s'):format(result.value.balance))
end)
```

### Transport error codes

| Code | When |
| --- | --- |
| `rate_limited` | The framework-wide or route rate limit was exceeded. |
| `not_found` | No route with that name is registered. |
| `invalid_request` | The route name was not a string. |
| `character_required` | The route requires a character session and the caller has none. |
| `character_session_expired` | The session changed before the handler responded. |
| `payload_too_large` | The encoded payload exceeded `maxPayloadBytes`. |
| `internal_error` | The handler threw an error. |
| `timeout` | No response within `timeoutMs`. |

Direction and plain-data failures on contract routes come back as envelopes in the first return value: `forbidden` and `invalid_input`.

## CallRPC

<Badge type="info" text="Server" /> <Badge type="info" text="Client" />

```lua
exports['feather-core']:CallRPC(name, params, callback, source, timeoutMs)
```

Same as `CallRPCAsync`, but delivers the response to `callback` instead of waiting. The callback receives the same values: the handler's response, or `nil, err` on a transport failure or timeout.

```lua
-- Server: ask a player's client for something
exports['feather-core']:CallRPC('myresource.client.state.get.v1', {}, function(result, err)
    if type(result) ~= 'table' or not result.ok then return end
    print(result.value.state)
end, targetSource)
```

## NotifyRPC

<Badge type="info" text="Server" /> <Badge type="info" text="Client" />

```lua
exports['feather-core']:NotifyRPC(name, params, source)
```

Calls a route without waiting for a response. The handler still runs with the same checks; nothing is sent back.

```lua
exports['feather-core']:NotifyRPC('myresource.ui.refresh.v1', { tab = 'inventory' }, targetSource)
```

## RegisterRPC

<Badge type="info" text="Server" /> <Badge type="info" text="Client" />

```lua
exports['feather-core']:RegisterRPC(name, handler, options)
```

Lower-level registration that `RegisterContractRPC` is built on. Prefer `RegisterContractRPC`.

- `handler` is `function(params, respond, source, context)`. Call `respond(...)` once to answer, or return values directly.
- No version suffix is required, no direction is enforced, and no plain-data check runs. Rate limits, `requireCharacter` and `maxPayloadBytes` from `options` still apply.
- Returns `true` or `false`, not an envelope.

## GetRPCRoutes

<Badge type="info" text="Server" /> <Badge type="info" text="Client" />

```lua
exports['feather-core']:GetRPCRoutes()
```

Returns `ok = true` with every route registered on that side, sorted by name. Each entry has `route`, `owner`, `contract`, `direction`, `requireCharacter`, `maxPayloadBytes`, `maxDepth` and `maxNodes`. On the server, `GetRpcRoutes` is an alias.

```lua
local routes = exports['feather-core']:GetRPCRoutes()
if routes.ok then
    for _, route in ipairs(routes.value) do
        print(route.route, route.owner, route.requireCharacter)
    end
end
```

## Core routes

| Route | Direction | Notes |
| --- | --- | --- |
| `core.health.v1` | client to server | Returns Core's health snapshot. Used by the client `AwaitReady`. 2 calls per second. |
| `core.account.settings.get.v1` | client to server | See [Accounts](/api/User). |
| `core.account.settings.update.v1` | client to server | See [Accounts](/api/User). |
