---
title: "Providers, Policy and Guards"
description: "Register and resolve Feather providers, authorize actions through the policy provider, and add guards that can veto actions. All fail closed."
---

# Providers, Policy and Guards <Badge type="info" text="Server" />

`feather-core` lets resources publish implementations for others to use (providers), decide whether an action is allowed (policy), and veto actions with extra checks (guards). Core supplies the registry and the actor context. The rules themselves come from other resources, and every path fails closed when a provider is missing or misbehaves.

## Providers

A provider is a table of functions registered under a `kind` (for example `notification`, `policy` or `character-profile`) and a `name`. A kind can have one default provider, which consumers get when they do not ask for a name.

### RegisterProvider

```lua
exports['feather-core']:RegisterProvider(kind, name, implementation, options)
```

| Parameter | Type | Description |
| --- | --- | --- |
| `kind` | string | Provider kind. Lowercase letters, digits, `_`, `.` and `-`, starting with a letter. |
| `name` | string | Provider name, same format. Unique within the kind. |
| `implementation` | table | The functions consumers will call. |
| `options` | table | Settings, below. |

| Option | Type | Required | Description |
| --- | --- | --- | --- |
| `contract` | integer | Yes | Positive contract number the implementation follows. |
| `capabilities` | table | No | Data describing what the provider supports. Functions are stripped. |
| `default` | boolean | No | Make this the kind's default. Fails if the kind already has one. |
| `health` | function | No | Returns a result envelope describing the provider's state. |

**Returns** `ok = true` with the provider record:

| Field | Description |
| --- | --- |
| `kind`, `name` | As registered. |
| `owner` | Resource that registered it. |
| `contract` | Contract number. |
| `capabilities` | Copy of the capabilities table. |
| `isDefault` | Whether it is the kind's default. |
| `registeredAt` | Unix time. |

| Code | When |
| --- | --- |
| `invalid_input` | Bad kind, name, implementation, contract, capabilities or health. |
| `conflict` | The name is taken in this kind, or `default = true` and the kind already has a default. |
| `limit_exceeded` | The kind already has `Config.ProviderRegistry.maxPerKind` (16) providers. |

Registration publishes `core.provider.registered.v1`.

```lua
CreateThread(function()
    if not exports['feather-core']:AwaitReady(30000).ok then return end

    local registered = exports['feather-core']:RegisterProvider('weather-forecast', 'my-weather', {
        GetForecast = function(region)
            return { ok = true, value = { region = region, sky = 'clear' } }
        end
    }, {
        contract = 1,
        default = true,
        capabilities = { regions = 1 },
        health = function()
            return { ok = true, value = { state = 'ready' } }
        end
    })

    if not registered.ok then
        print(('provider registration failed: %s'):format(registered.code))
    end
end)
```

### UnregisterProvider

```lua
exports['feather-core']:UnregisterProvider(kind, name)
```

Removes a provider your resource registered. Returns `ok = true` with `true`, or `not_found`, or `forbidden` if another resource owns it. Publishes `core.provider.unregistered.v1` with `reason = 'unregistered'`.

When a resource stops, Core removes all of its providers and publishes the same event with `reason = 'owner_stopped'`.

### GetProvider

```lua
exports['feather-core']:GetProvider(kind, name, minimumContract)
```

| Parameter | Type | Description |
| --- | --- | --- |
| `kind` | string | Provider kind. |
| `name` | string | Optional. Omit (`nil`) for the kind's default. |
| `minimumContract` | integer | Optional. Defaults to `1`. |

**Returns** `ok = true` with `{ provider = record, implementation = table }`.

| Code | When |
| --- | --- |
| `invalid_input` | Bad kind or name, or `minimumContract` is not a positive integer. |
| `provider_unavailable` | No such provider, or no default for the kind. |
| `unsupported_contract` | The provider's contract is below `minimumContract`. |

```lua
local resolved = exports['feather-core']:GetProvider('weather-forecast', nil, 1)
if not resolved.ok then
    return resolved -- fail closed
end

local forecast = resolved.value.implementation.GetForecast('new_hanover')
```

Resolve the provider when you need it rather than caching the implementation; the provider can stop at any time.

### GetProviderHealth

```lua
exports['feather-core']:GetProviderHealth(kind, name)
```

Resolves the provider (default if `name` is nil) and calls its `health` function.

- No `health` function: `ok = true` with `{ state = 'available' }`.
- `health` errors: `provider_unavailable`.
- `health` returns something that is not an envelope: `internal_error`.
- Otherwise: the provider's own envelope.

```lua
local health = exports['feather-core']:GetProviderHealth('weather-forecast')
if health.ok then print(health.value.state) end
```

### GetProviders

```lua
exports['feather-core']:GetProviders()
```

Returns `ok = true` with every provider record, sorted by kind then name.

```lua
local all = exports['feather-core']:GetProviders()
if all.ok then
    for _, provider in ipairs(all.value) do
        print(provider.kind, provider.name, provider.owner, provider.isDefault)
    end
end
```

## Policy

Authorization is action-based. Core builds the actor context and asks the default `policy` provider for a decision. Core has no built-in roles or permission levels.

::: info
In a standard Feather install, `feather-admin` registers the default policy provider. Without a policy provider, every `Authorize` call fails with `provider_unavailable`.
:::

### Authorize

```lua
exports['feather-core']:Authorize(action, request)
```

| Parameter | Type | Description |
| --- | --- | --- |
| `action` | string | Action name. Lowercase letters, digits, `_`, `.`, `:` and `-`, starting with a letter. |
| `request` | table | Optional. `source`, `correlationId`, `subject`. |

| Request field | Type | Description |
| --- | --- | --- |
| `source` | integer | The acting player. `0` or omitted means a system action. |
| `correlationId` | string | Optional ID for logs. Generated if omitted. |
| `subject` | table | Optional data about what the action targets. Copied to the provider. |

Core passes the provider a context with `action`, `source`, `caller` (the resource calling `Authorize`), `correlationId` and `subject`. For a player it adds `accountId`, and if they have a ready session, `characterId`, `sessionId` and `generation`. For `source = 0` it sets `system = true`.

**Returns** the provider's decision. A decision is `ok = true` with a `value` containing at least `allowed` (boolean); Core adds `provider` and `contract`. **A denial is still `ok = true`** with `allowed = false`, usually with a `code` and `reason` from the provider. Always check both.

| Code | When |
| --- | --- |
| `invalid_input` | Bad action name or source. |
| `unauthenticated` | `source` is a player with no connected account. |
| `provider_unavailable` | No default policy provider, it has no `Evaluate`, `Evaluate` errored, or it returned an invalid decision. |

Every call publishes `core.policy.evaluated.v1` with `outcome` set to `allowed`, `denied` or `error`.

```lua
local decision = exports['feather-core']:Authorize('myshop.restock', {
    source = source,
    subject = { shopId = shopId }
})

if not decision.ok or not decision.value.allowed then
    return { ok = false, code = 'forbidden', message = 'You cannot restock this shop.' }
end
```

### RegisterPolicyProvider

```lua
exports['feather-core']:RegisterPolicyProvider(name, implementation, options)
```

Registers a provider of kind `policy`. Takes the same options as `RegisterProvider`; `contract` is required and `default` is `true` unless you pass `false`. `Authorize` only consults the default policy provider.

`implementation.Evaluate(action, context)` must return a result envelope whose `value` has a boolean `allowed`. Anything else, including an error, is treated as `provider_unavailable`.

```lua
local registered = exports['feather-core']:RegisterPolicyProvider('my-policy', {
    Evaluate = function(action, context)
        if context.system then
            return { ok = true, value = { allowed = true } }
        end
        if action == 'myshop.restock' and IsShopOwner(context.characterId) then
            return { ok = true, value = { allowed = true } }
        end
        return { ok = true, value = { allowed = false, code = 'forbidden', reason = 'not_owner' } }
    end
}, { contract = 1 })
```

## Guards

Guards are extra checks that any resource can attach to an action, such as "not while handcuffed" or "not inside a safe zone". The resource that owns the action calls `EvaluateGuards` before committing, and any guard can veto.

Guard callbacks are synchronous. They return `true` to allow, or `false, reason` to veto. Do not wait or yield inside one.

### RegisterGuard

```lua
exports['feather-core']:RegisterGuard(action, name, callback, options)
```

| Parameter | Type | Description |
| --- | --- | --- |
| `action` | string | Action to guard. Same format as policy actions. |
| `name` | string | Guard name, unique within the action. |
| `callback` | function | `function(context)` returning `true`, or `false, reason`. |
| `options` | table | Optional. `priority` (default `100`); lower runs first. |

**Returns** `ok = true` with `{ action, name, owner, priority }`.

| Code | When |
| --- | --- |
| `invalid_input` | Bad action, name or callback. |
| `conflict` | A guard with that name already exists for the action. |
| `limit_exceeded` | The action already has `Config.GuardRegistry.maxPerAction` (64) guards. |

```lua
local registered = exports['feather-core']:RegisterGuard('inventory.item.use', 'cuffed-check', function(context)
    if IsCuffed(context.source) then
        return false, 'handcuffed'
    end
    return true
end, { priority = 50 })
```

### EvaluateGuards

```lua
exports['feather-core']:EvaluateGuards(action, context)
```

Runs the action's guards in priority order (ties in registration order). Each guard gets its own copy of `context`. Evaluation stops at the first veto.

| Parameter | Type | Description |
| --- | --- | --- |
| `action` | string | The guarded action. |
| `context` | table | Data for the guards. Include a `correlationId` to tie log entries together. |

**Returns:**

| Result | Meaning |
| --- | --- |
| `ok = true`, `value = { allowed = true, evaluated }` | Every guard allowed (or there were none). |
| `ok = true`, `value = { allowed = false, code = 'guard_rejected', reason, guard, owner, evaluated }` | A guard vetoed. `reason` defaults to `'guard_rejected'`. |
| `ok = false`, `code = 'guard_failed'` | A guard errored or returned something other than a boolean. Treat as a denial. |
| `ok = false`, `code = 'invalid_input'` | Bad action, or `context` is not a table. |

Each evaluation publishes `core.guard.evaluated.v1`.

```lua
local guards = exports['feather-core']:EvaluateGuards('inventory.item.use', {
    source = source,
    item = itemName,
    correlationId = correlationId
})

if not guards.ok then
    return guards -- guard_failed: fail closed
end
if not guards.value.allowed then
    return { ok = false, code = 'guard_rejected', message = 'You cannot do that right now.' }
end
```

### UnregisterGuard

```lua
exports['feather-core']:UnregisterGuard(action, name)
```

Removes a guard your resource registered. Returns `ok = true` with `true`, or `not_found`, or `forbidden` if another resource owns it. A resource's guards are also removed when it stops.

### GetGuards

```lua
exports['feather-core']:GetGuards()
```

Returns `ok = true` with every guard, sorted by action, then priority, then registration order. Each entry has `action`, `name`, `owner`, `priority`, `sequence` and `registeredAt`.

```lua
local guards = exports['feather-core']:GetGuards()
if guards.ok then
    for _, guard in ipairs(guards.value) do
        print(guard.action, guard.priority, guard.name, guard.owner)
    end
end
```

Run `CoreProviderSmokeTest`, `CorePolicySmokeTest` and `CoreGuardSmokeTest` in the server console to check these registries.
