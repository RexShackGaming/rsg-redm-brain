---
title: "Stable Error Codes"
description: "Feather Framework error code registry: Core result codes, RPC transport errors, guard decisions and Inventory codes, with where each one is returned."
---

# Stable error codes

Use error codes for program logic and localization. Messages are developer-facing summaries and may become clearer over time; do not compare or parse message text.

This page is the registry of stable public error codes. Codes are grouped by the resource that owns and returns them. It was checked against `feather-core` `0.5.2` and `feather-inventory` `0.21.0`.

## Reading an error

### Core results

Core failures put the stable code directly on the result:

```lua
local result = exports['feather-core']:AwaitReady(10000)

if not result.ok then
  print(result.code, result.message)
end
```

```lua
{ ok = false, code = 'not_ready', message = 'Safe summary', details = {} }
```

`details` is optional and may be `nil`.

### RPC transport errors

When an RPC call is rejected before or instead of a handler response, `CallRPCAsync` returns `nil, err`, where `err` is `{ code, message }` with no `ok` field. See [RPC](/api/RPC).

```lua
local result, err = exports['feather-core']:CallRPCAsync('myresource.state.get.v1', {})

if err then
  print(('rpc failed: %s'):format(err.code))
elseif not result.ok then
  print(('rejected: %s'):format(result.code))
end
```

### Decisions

Some checks succeed as calls but decline the request. The result is `ok = true` and the decision code is inside `value`. Guard evaluation and Inventory capacity checks work this way. Always check both levels.

### Inventory

Inventory contract failures nest the error document:

```lua
local result = Inventory.Instances.GetInstance(instanceId)

if not result.ok then
  print(result.error.code, result.error.message)
end
```

```lua
{
  ok = false,
  error = {
    code = 'not_found',
    message = 'Safe summary',
    details = {}
  },
  correlationId = correlationId
}
```

::: warning
A failure envelope is still a Lua table and therefore truthy. Check `result.ok == true` rather than `if result then`.
:::

## Core

### General contract

| Code | Meaning | Returned by | Typical caller action |
|---|---|---|---|
| `invalid_input` | A required value is missing, malformed, or outside its allowed bounds. | Almost every export. | Correct the request; do not retry unchanged. |
| `invalid_context` | The operation was called from the wrong side. | `SetClientLocale` called on the server. | Move the call to the documented side. |
| `invalid_state` | A Core lifecycle transition was not allowed. | Core startup internals. | Check health and readiness. |
| `not_ready` | Core failed to start. | `AwaitReady` (server and client) when Core is in the `failed` state. | Fail the dependent resource safely and read `GetHealth`. |
| `timeout` | A bounded wait or RPC call did not complete in time. | `AwaitReady`, RPC calls. | Retry only when the operation is safe to repeat. |
| `not_found` | The account context, identifier, event, guard, provider or RPC route does not exist. | `GetAccountContext`, `GetPrimaryIdentifier`, event, guard and provider exports, RPC calls. | Refresh the reference or stop the operation. |
| `conflict` | The request conflicts with current state or an existing registration. | `DeclareEvent`, `RegisterGuard`, `RegisterProvider`, `RegisterRpc`, `ActivateSession`. | Re-read current state and reconcile. |
| `forbidden` | The caller does not own the registration, or the RPC direction does not allow the call. | Event, guard and provider exports; contract RPC routes. | Do not retry without an ownership change. |
| `unauthenticated` | A connected account context is required. | `GetAccountSettings`, `Authorize`, `ActivateSession`, account settings routes. | Wait for the player's account context. |
| `limit_exceeded` | A configured subscriber, guard or provider limit was reached. | `SubscribeEvent`, `RegisterGuard`, `RegisterProvider`. | Release unused registrations or review the configured bound. |
| `payload_too_large` | An event or RPC payload exceeded its size limit. | `PublishEvent`, RPC calls. | Send a smaller plain-data document. |
| `internal_error` | Core hit an unexpected or safely hidden failure. | RPC handler errors or invalid envelopes, provider health, `TranslateLocale`. | Log the context and check server output. |

### Accounts, locale and sessions

| Code | Meaning | Returned by |
|---|---|---|
| `invalid_config` | A required Core config value is invalid. | Startup checks in `GetHealth().value.checks`. |
| `locale_invalid` | The requested locale is not registered. | Account settings update route. |
| `identifier_conflict` | Player identifiers resolve to conflicting accounts. | Account resolution while connecting. |
| `identity_unavailable` | Core could not safely resolve or create the account. | Account resolution while connecting. |
| `account_unavailable` | The resolved account is not active. | Account resolution while connecting. |
| `account_not_found` | No account exists for that UUID. | `GetAccountIdentity`. |
| `invalid_persistence` | The stored account status is invalid. | `GetAccountIdentity`. |
| `character_required` | The operation needs a current character session. | `GetSessionContext`, `RequireSession`, `BeginSessionLeaving`, RPC routes with `requireCharacter`. |
| `session_unavailable` | Core could not generate a session ID. | `ActivateSession`. |
| `session_stale` | The session is not in the expected leaving state, or its ID does not match. | `CompleteSessionLeaving`, disconnect cleanup. |
| `character_session_expired` | The session changed before an RPC handler responded. | RPC transport error on `requireCharacter` routes. |

See [Accounts](/api/User) and [Character Sessions](/api/Character).

### Providers, policy, guards and RPC

| Code | Meaning | Returned by |
|---|---|---|
| `provider_unavailable` | No healthy provider can serve the request, or the provider failed or returned an invalid result. | `GetProvider`, `GetProviderHealth`, `Authorize`, `SendNotification`. |
| `unsupported_contract` | The provider's contract is older than the required minimum. | `GetProvider`. |
| `guard_failed` | A guard errored or returned something other than a boolean. Treat as a denial. | `EvaluateGuards`. |
| `guard_rejected` | A guard vetoed the action. This is a decision, not a failure: `ok = true` and `value.allowed = false`. | `EvaluateGuards` (`value.code`). |
| `registration_failed` | An RPC route could not be installed. | RPC route registration. |
| `rate_limited` | A caller exceeded an RPC or notification rate limit. | RPC transport error, `SendNotification`. |
| `invalid_request` | The incoming RPC request is structurally invalid. | RPC transport error. |

See [Providers, Policy and Guards](/api/Providers), [RPC](/api/RPC) and [Notifications](/api/Notifications).

### RPC transport errors

These arrive as the second return value (`nil, err`) of `CallRPCAsync`, or the second callback argument of `CallRPC`.

| Code | When |
|---|---|
| `rate_limited` | The framework-wide or route rate limit was exceeded. |
| `not_found` | No route with that name is registered. |
| `invalid_request` | The route name was not a string. |
| `character_required` | The route requires a character session and the caller has none. |
| `character_session_expired` | The session changed before the handler responded. |
| `payload_too_large` | The encoded payload exceeded `maxPayloadBytes`. |
| `internal_error` | The handler threw an error. |
| `timeout` | No response within the timeout. |

### Startup and migrations

If Core fails to start, `GetHealth().value.failure.code` is `startup_failed` and `AwaitReady` returns `not_ready`. The server console shows the underlying code in brackets, for example `[migration_failed]` or `[database_unavailable]`.

| Code | Meaning |
|---|---|
| `startup_failed` | Core failed during startup. Read `failure.details` and the console. |
| `invalid_migration` | A Core migration definition is malformed. |
| `invalid_migration_result` | A migration returned an unsupported result. |
| `duplicate_migration` | A migration ID is registered twice. |
| `migration_checksum_mismatch` | An applied migration's content has changed. |
| `migration_failed` | A migration could not complete. |

## Inventory

### General contract

| Code | Meaning | Typical caller action |
|---|---|---|
| `invalid_input` | A required ID, quantity, document, or mutation specification is invalid. | Correct the request; do not retry unchanged. |
| `not_found` | The requested definition, instance, Inventory, or equipment record does not exist. | Refresh state or stop the operation. |
| `denied` | Ownership, access, distance, archive, or a guard prevents the operation. | Explain the refusal; retry only after the condition changes. |
| `conflict` | State or revision changed during an optimistic mutation. | Re-read the ledger/instance and retry with current revisions. |
| `unsupported` | The request is valid but not supported by that item or entity. | Use a supported item mode or owner operation. |
| `limit_exceeded` | Capacity, weight, quantity, slots, metadata, or another bound was exceeded. | Reduce the request or free capacity. |
| `dependency_missing` | A required external capability is unavailable. | Restore or start the dependency before retrying. |
| `internal` | Inventory encountered an unexpected failure or rolled back. | Record the correlation ID and investigate server logs. |

### Inventory domain

| Code | Meaning |
|---|---|
| `invalid_inventory` | The Inventory does not exist or is not available. |
| `invalid_item` | The item name or reference is invalid, or its definition does not exist. |
| `invalid_quantity` | The supplied quantity or condition value is invalid. |
| `no_character` | The player does not have an active Character. |
| `no_access` | The Character does not currently have access to the Inventory. |
| `unique_requires_issuer` | A unique item must be created by its owning resource instead of a generic grant. |
| `condition_not_supported` | Condition cannot be applied to the requested stackable item. |

### Capacity decisions

Inventory capacity checks (`InventoryCanHold`, `InventoryCanHoldById`, `EvaluateSlotMove`) can succeed as calls while declining the proposed change. In this case `result.ok` is true and `result.value.accepted` is false.

| Decision code | Meaning |
|---|---|
| `invalid_item` | The proposed item does not exist. |
| `item_restricted` | The Inventory does not accept that item. |
| `item_limit` | The item-specific quantity limit would be exceeded. |
| `inventory_full` | No Inventory slot is available. |
| `weight_limit` | The Inventory weight limit would be exceeded. |
| `invalid_inventory` | `EvaluateSlotMove` only: one of the two inventories does not exist. |

When the target Inventory does not exist, `InventoryCanHold` and `InventoryCanHoldById` fail instead: `result.ok` is false and `result.error.code` is `invalid_inventory`.

```lua
-- second argument: player source or Inventory UUID
local capacity = Inventory.Inventory.InventoryCanHold({
  { item = itemName, quantity = quantity }
}, source)

if not capacity.ok then
  print(('capacity check failed: %s'):format(capacity.error.code))
elseif not capacity.value.accepted then
  print(('Inventory declined the item: %s'):format(capacity.value.code))
end
```

See [Inventory](/api/Inventory).

## Weapons

::: info Not yet registered
`feather-weapons` does not publish a stable error-code registry yet. Stable Weapons codes will be added here once its contract is frozen. Until then, do not build integrations that branch on undocumented Weapons error strings.
:::

## Stability policy

- Existing stable codes keep their meaning throughout a compatible contract version.
- New codes may be added without changing existing meanings.
- A resource reference documents whether its code is at `result.code`, `result.error.code`, `err.code` for RPC transport errors, or inside a successful decision value.
- Messages and details provide context but are not compatibility identifiers.
- Codes removed or renamed in a future incompatible contract will be listed in that resource's migration notes.
