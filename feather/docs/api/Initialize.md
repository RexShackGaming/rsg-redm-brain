---
title: "Getting Started with Core"
description: "Set up feather-core: requirements, named exports, the ok/value result envelope, AwaitReady, health, capability checks and console smoke tests."
---

# Getting Started with Core <Badge type="info" text="Server" /> <Badge type="info" text="Client" />

`feather-core` is the kernel every Feather resource builds on. It owns account identity, character-session bindings, RPC transport, events, providers, policy, notification dispatch and locale. It does not ship gameplay. You call it through named exports, and every public operation returns a result envelope.

::: warning The old API is gone
`exports['feather-core'].initiate()` and the `FeatherCore` object it returned have been removed, on both client and server. So have the mutable Character and User objects and the positional legacy RPC routes. Call the named exports on these pages instead.
:::

## Requirements

| Requirement | Notes |
| --- | --- |
| RedM / FXServer | A current artifact. |
| `feather-mysql` | Declared as a dependency in Core's `fxmanifest.lua`. Core loads `@feather-mysql/lib/DB.lua`. |
| MySQL or MariaDB | Configured through `feather-mysql` (`mysql_connection_string`). |

The resource folder must be named `feather-core`. Core refuses to start under any other name.

```cfg
ensure feather-mysql
ensure feather-core
# Feather resources that depend on Core start after it
ensure feather-notify
ensure feather-character
```

Core creates and migrates its own tables at startup. There is no SQL file to import. Migrations are ordered and checksummed, so never edit an applied migration or delete rows from the migration ledger.

## Configuration

Settings live in Core's `config.lua`. Most servers only touch these:

| Setting | Default | Purpose |
| --- | --- | --- |
| `Config.DevMode` | `false` | Extra development diagnostics. Keep `false` in production. |
| `Config.DefaultLang` | `'en_us'` | Fallback locale. It must match a locale some installed resource registers. |
| `Config.Logging.level` | `'warn'` | Minimum log level: `debug`, `info`, `warn` or `error`. |

The other tables (`EventBroker`, `ProviderRegistry`, `GuardRegistry`, `NotificationRegistry`, `RPCRateLimit`) are safety and capacity limits, covered on the pages that use them. Leave them at their defaults unless a resource developer identifies a specific need: lower values can make valid requests fail, and higher values raise abuse and stability risk. Core validates the whole config at boot and enters the `failed` state if a value is missing or out of range.

## Named exports

Every Core function is a named export. Call it with the colon syntax:

```lua
local result = exports['feather-core']:GetHealth()
```

Most exports are server-only. These are also available on the client:

| Client export | Page |
| --- | --- |
| `AwaitReady` | This page |
| `RegisterRPC`, `RegisterContractRPC`, `CallRPC`, `CallRPCAsync`, `NotifyRPC`, `GetRPCRoutes` | [RPC](/api/RPC) |
| `RegisterLocale`, `TranslateLocale`, `SetClientLocale` | [Locale](/api/Locale) |

## Result envelope

Public operations return exactly one of two shapes:

```lua
-- Success
{ ok = true, value = value, meta = optionalMeta }

-- Expected failure
{ ok = false, code = 'stable_code', message = 'Safe summary', details = optionalDetails }
```

Always check `ok` before reading `value`. `code` is a stable machine-readable string you can branch on. `message` is a human-readable summary that is safe to log. `details` is an optional table with context such as the field or limit that failed.

```lua
local result = exports['feather-core']:GetAccountContext(source)
if not result.ok then
    print(('account lookup failed: %s (%s)'):format(result.code, result.message))
    return
end

print(result.value.accountId)
```

Expected rejections never throw. Exceptions are reserved for programming and startup faults; where a result can still be returned, Core catches the fault and returns `internal_error`.

::: info Exceptions to the envelope
A few exports return plain values rather than envelopes: `IsSessionCurrent` returns a boolean, `RegisterRPC` and `RegisterConnectionGate` return `true` or `false`, and `CallRPC` / `CallRPCAsync` return whatever the remote handler responds with. Each page calls this out.
:::

### Common error codes

| Code | Meaning |
| --- | --- |
| `invalid_input` | An argument or payload failed validation. |
| `not_found` | The account context, event, route, guard or provider does not exist. |
| `conflict` | The name is already registered, or the operation clashes with existing state. |
| `forbidden` | The resource does not own what it is trying to change, or the call direction is not allowed. |
| `limit_exceeded` | A registry cap was reached (subscribers, providers, guards). |
| `unauthenticated` | No connected account context exists for the source. |
| `character_required` | The operation needs a current character session. |
| `session_stale` | The character session changed or is no longer leaving. |
| `provider_unavailable` | No compatible provider is registered, or the provider failed. |
| `unsupported_contract` | The provider's contract is older than the one required. |
| `rate_limited` | A per-player rate limit was exceeded. |
| `payload_too_large` | An RPC or event payload exceeded its byte limit. |
| `timeout` / `not_ready` | `AwaitReady` timed out, or Core failed to start. |
| `internal_error` | A handler or provider faulted. |

## AwaitReady

<Badge type="info" text="Server" /> <Badge type="info" text="Client" />

```lua
exports['feather-core']:AwaitReady(timeoutMs)
```

Waits until Core reaches the `ready` state. Resource start order does not prove that Core's migrations and services have finished, so call this before you use Core at startup. It yields, so call it from a thread.

| Parameter | Type | Description |
| --- | --- | --- |
| `timeoutMs` | number | Optional. 0 to 60000. Defaults to `10000`. |

**Returns** `ok = true` with the health snapshot as `value`. On failure:

| Code | When |
| --- | --- |
| `invalid_input` | `timeoutMs` is outside 0 to 60000. |
| `not_ready` | Core entered the `failed` state. |
| `timeout` | Core did not become ready in time. |

On the server it reads Core's lifecycle state directly. On the client it polls the `core.health.v1` RPC route, so it reflects the server's real state.

```lua
CreateThread(function()
    local ready = exports['feather-core']:AwaitReady(30000)
    if not ready.ok then
        print(('feather-core is not ready: %s'):format(ready.code))
        return
    end

    -- Core is ready; register routes, providers, events here.
end)
```

`AwaitReady(0)` checks once without waiting.

## GetHealth

<Badge type="info" text="Server" />

```lua
exports['feather-core']:GetHealth()
```

Returns `ok = true` with a copy of Core's health record:

| Field | Type | Description |
| --- | --- | --- |
| `state` | string | Lifecycle state (see below). |
| `phase` | string | Finer step, for example `validating_configuration`, `database_migrations`, `starting_services`, `ready`, `configuration_failed` or `startup_failed`. |
| `contract` | number | `1`. |
| `version` | string | Core's resource version. |
| `startedAt` | number | Unix time Core began loading. |
| `readyAt` | number or nil | Unix time Core became ready. |
| `failure` | table or nil | The error envelope that caused a failure. |
| `checks` | table | Named checks, for example `config.exists` and `database.migrations`, each with `ok` and `checkedAt`. |

```lua
local health = exports['feather-core']:GetHealth()
if health.ok and health.value.state ~= 'ready' then
    print(('feather-core is %s (%s)'):format(health.value.state, health.value.phase))
end
```

## Lifecycle states

```text
stopped -> booting -> migrating -> starting -> ready
                                  \-> degraded
                                  \-> failed
ready -> stopping -> stopped
```

| State | Meaning |
| --- | --- |
| `booting` | Validating configuration. |
| `migrating` | Waiting up to 60 seconds for the database, then running migrations. |
| `starting` | Starting connection, account and service registration. |
| `ready` | All services are available. |
| `degraded` | Reserved for an explicitly optional dependency failure. Core's own startup does not enter it today. |
| `failed` | Startup failed. `GetHealth().value.failure` holds the reason. |
| `stopping` / `stopped` | The resource is shutting down. |

## GetCapabilities

<Badge type="info" text="Server" />

```lua
exports['feather-core']:GetCapabilities()
```

Returns `ok = true` with Core's capability document:

| Field | Type | Description |
| --- | --- | --- |
| `resource` | string | `'feather-core'`. |
| `contract` | number | `1`. |
| `version` | string | Resource version. |
| `state` | string | Current lifecycle state. |
| `features` | table | Feature name to integer contract version. |

Core reports these features, each at version `1`: `lifecycle`, `health`, `clientReadiness`, `results`, `logging`, `configValidation`, `accountContext`, `primaryIdentifier`, `connectionGates`, `sessions`, `rpc`, `namedRpcAccess`, `events`, `providers`, `policy`, `guards`, `notifications`, `localization`, `accountSettings`.

### Fail closed on capability mismatch

Capabilities describe what the running provider actually supports. If a feature you require is missing or older than you need, stop instead of guessing:

```lua
local function RequireCoreFeatures(required)
    local caps = exports['feather-core']:GetCapabilities()
    if not caps.ok or caps.value.contract ~= 1 or caps.value.state ~= 'ready' then
        return false
    end

    for feature, minimum in pairs(required) do
        local actual = caps.value.features[feature]
        if type(actual) ~= 'number' or actual < minimum then
            print(('feather-core is missing feature %s v%d'):format(feature, minimum))
            return false
        end
    end
    return true
end

CreateThread(function()
    if not exports['feather-core']:AwaitReady(30000).ok then return end
    if not RequireCoreFeatures({ sessions = 1, rpc = 1, events = 1 }) then return end
    -- Safe to continue.
end)
```

## Restarts

Core keeps accounts, sessions, routes, providers and subscriptions in memory. Restarting Core alone invalidates all of them, and dependent resources do not re-register automatically. Update Core with a controlled full server restart.

When any other resource stops, Core removes the routes, providers, guards, connection gates, event declarations and subscriptions that resource owned.

## Smoke-test commands

Run these from the server console (they ignore players). Each prints a `PASS` or `FAIL` line per check and a `done x/y passed` summary.

| Command | Checks |
| --- | --- |
| `CoreContractSmokeTest` | Result envelope, capabilities, health, `AwaitReady`. |
| `CoreMigrationSmokeTest` | Core tables exist and a migration re-run applies nothing. |
| `CoreRpcSmokeTest` | `core.health.v1` route, route ownership, duplicate rejection. |
| `CoreEventSmokeTest` | Event declaration, ordered delivery, payload isolation. |
| `CoreProviderSmokeTest` | Provider registration, default resolution, health. |
| `CorePolicySmokeTest` | Policy allow/deny decisions and fail-closed handling. |
| `CoreGuardSmokeTest` | Guard priority order and veto envelope. |
| `CoreAccountSmokeTest [serverId]` | Account context for a connected player. |
| `CoreAccountIdentityContractSmokeTest <serverId>` | `GetAccountIdentity` for a connected player. |
| `CoreAccountSettingsSmokeTest [serverId]` | Account settings persistence and routes. |
| `CoreSessionSmokeTest [serverId]` | The player's active character session. Run after they spawn. |
| `CoreNotificationSmokeTest <serverId>` | Notification validation, limits and rate limiting. |
| `CoreConnectionGates` | Lists registered connection gates. |

From a client's F8 console:

| Command | Checks |
| --- | --- |
| `CoreClientReadinessSmokeTest` | Client `AwaitReady` through `core.health.v1`. |
