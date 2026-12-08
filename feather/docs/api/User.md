---
title: "Accounts"
description: "Read Feather account context, UUID identity, primary license and locale settings, and add connection gates that accept or reject joining players."
---

# Accounts <Badge type="info" text="Server" />

`feather-core` gives every player a durable account, identified by a UUID `accountId` and anchored on their Rockstar license. These server exports read the connected account, its settings, and let your resource add checks that run while a player connects.

::: info Source is not identity
A player source is a temporary transport address. Store `accountId` (or a character ID) when you need durable identity, never the source.
:::

## How an account is resolved

When a player connects, Core runs its connection gates in priority order:

1. `feather-core:credentials` (priority `0`) rejects a player with no `license:` identifier or an empty name.
2. `feather-core:account-identity` (priority `10`) looks up the account by the player's `license` identifier, falling back to `license2`, and creates one if none exists. Only that single license anchor is stored. A second connection for an account that is already connecting is rejected, and so is an account whose status is not `active`.
3. Gates registered by other resources run next (default priority `100`).

When the player finishes joining, the context moves to `connected` and Core publishes `core.account.connected.v1`. When they drop, it publishes `core.account.disconnected.v1`.

## GetAccountContext

```lua
exports['feather-core']:GetAccountContext(source)
```

Returns the connected account for a player.

| Parameter | Type | Description |
| --- | --- | --- |
| `source` | number | Player server ID. |

**Returns** `ok = true` with a snapshot. Changing the table does not affect Core.

| Field | Type | Description |
| --- | --- | --- |
| `source` | number | Player server ID. |
| `accountId` | string | Account UUID. |
| `state` | string | `connected`. |
| `displayName` | string | Player name recorded at connect, up to 100 characters. |
| `accountStatus` | string | Account status, `active` for a connected player. |
| `created` | boolean | `true` if the account was created on this connection. |
| `resolvedAt` | number | Unix time the account was resolved. |
| `connectedAt` | number | Unix time the player finished joining. |

Fails with `not_found` if the source has no connected account context.

```lua
local account = exports['feather-core']:GetAccountContext(source)
if not account.ok then return end

print(('%s is account %s'):format(account.value.displayName, account.value.accountId))
```

## GetAccountIdentity

```lua
exports['feather-core']:GetAccountIdentity(accountId)
```

Reads an account by UUID from the database. Works for offline accounts.

| Parameter | Type | Description |
| --- | --- | --- |
| `accountId` | string | Account UUID. |

**Returns** `ok = true` with `{ accountId, status }`. Nothing else (no name, no identifiers) is exposed.

| Code | When |
| --- | --- |
| `invalid_input` | `accountId` is not a UUID. |
| `account_not_found` | No account has that ID. |
| `invalid_persistence` | The stored status is malformed. |

```lua
local identity = exports['feather-core']:GetAccountIdentity(accountId)
if identity.ok and identity.value.status == 'active' then
    -- account exists and is active
end
```

## GetPrimaryIdentifier

```lua
exports['feather-core']:GetPrimaryIdentifier(source)
```

Returns the normalized license anchor for a connected player. This is the only identifier Core exposes; the full identifier list stays private.

| Parameter | Type | Description |
| --- | --- | --- |
| `source` | number | Player server ID. |

**Returns** `ok = true` with:

| Field | Type | Description |
| --- | --- | --- |
| `type` | string | `license` or `license2`. |
| `value` | string | The identifier value, lowercased. |
| `identifier` | string | `type:value`, for example `license:abc123...`. |

Fails with `not_found` if the player has no connected context or no license anchor.

```lua
local primary = exports['feather-core']:GetPrimaryIdentifier(source)
if primary.ok then
    print(primary.value.identifier)
end
```

## GetAccountSettings

```lua
exports['feather-core']:GetAccountSettings(source)
```

Returns the connected player's account settings. Today the only setting is `locale`.

| Parameter | Type | Description |
| --- | --- | --- |
| `source` | number | Player server ID. |

**Returns** `ok = true` with `{ locale = 'en_us' }`. If the player has no saved locale, or the saved one is no longer registered, `Config.DefaultLang` is returned.

| Code | When |
| --- | --- |
| `unauthenticated` | No connected account context for the source. |
| `invalid_config` | `Config.DefaultLang` is not a registered locale. |

```lua
local settings = exports['feather-core']:GetAccountSettings(source)
local locale = settings.ok and settings.value.locale or 'en_us'
```

Locale is an account preference, not character state, so it is available before character selection and stays the same across characters. See [Locale](/api/Locale) for translating text.

## Account settings routes

Clients read and change their own settings through two versioned RPC routes. The account is always taken from the server's connection context; a client cannot submit an account ID or change another account. Neither route needs a character session.

| Route | Payload | Rate limit | Returns |
| --- | --- | --- | --- |
| `core.account.settings.get.v1` | `{}` (no fields allowed) | 6 calls per 2 s | `{ locale }` |
| `core.account.settings.update.v1` | `{ locale = 'en_us' }` (only `locale`) | 4 calls per 2 s | `{ locale }` |

`update` fails with `locale_invalid` if the locale is not registered. A successful update is saved to `core_account_settings`, but it does not change the client's active language by itself. Call `SetClientLocale` afterwards:

```lua
-- Client
CreateThread(function()
    local updated = exports['feather-core']:CallRPCAsync('core.account.settings.update.v1', { locale = 'en_us' })
    if type(updated) == 'table' and updated.ok then
        exports['feather-core']:SetClientLocale(updated.value.locale)
    end
end)
```

## Account events

Core declares these events on its [event broker](/api/Events). Payloads are the same snapshot as `GetAccountContext`; the disconnected payload also has `disconnectedAt` and `reason`.

| Event | When |
| --- | --- |
| `core.account.connected.v1` | A player finished joining and has a connected context. |
| `core.account.disconnected.v1` | A connected player dropped. |

```lua
local sub = exports['feather-core']:SubscribeEvent('core.account.connected.v1', function(payload)
    print(('account %s connected on source %s'):format(payload.accountId, payload.source))
end)
```

Core also fires the same names as local server events (`AddEventHandler`). The local `core.account.disconnected.v1` passes the drop reason as a second argument.

## RegisterConnectionGate

```lua
exports['feather-core']:RegisterConnectionGate(name, callback, options)
```

Adds a check that runs while a player connects, after Core's own gates. Use it for bans, whitelists or maintenance mode.

| Parameter | Type | Description |
| --- | --- | --- |
| `name` | string | Unique gate name. Re-registering a name your resource owns replaces it. |
| `callback` | function or table | A function, or an export descriptor `{ resource = 'my-resource', export = 'CheckPlayer' }` naming your own resource. |
| `options` | table | Optional settings, below. |

| Option | Type | Default | Description |
| --- | --- | --- | --- |
| `priority` | number | `100` | Lower runs first. Core's gates use `0` and `10`. |
| `timeoutMs` | number | `10000` | How long the gate may run. Minimum `1000`. |
| `failClosed` | boolean | `true` | Reject the player if the gate errors, times out or returns an invalid value. |
| `label` | string | `name` | Shown to the player as `Checking <label>...`. |
| `failureMessage` | string | generic message | Rejection text used when the gate fails closed. |

The callback receives `(source, playerName)`, where `source` is the temporary connecting source. Return `nil` or `false` to accept and move to the next gate. Return a non-empty string to reject the player with that text.

**Returns** `true` on success, `false` if the arguments are invalid, the name belongs to another resource, or the export descriptor names a different resource. This export does not return an envelope.

```lua
local registered = exports['feather-core']:RegisterConnectionGate('my-whitelist', function(source, playerName)
    local primary = nil
    for _, id in ipairs(GetPlayerIdentifiers(source)) do
        if id:sub(1, 8) == 'license:' then primary = id break end
    end

    if not IsWhitelisted(primary) then
        return 'You are not on the whitelist.'
    end
    return nil
end, {
    priority = 50,
    timeoutMs = 5000,
    label = 'whitelist'
})

if not registered then
    print('whitelist gate was not registered')
end
```

::: tip
Gates run before the account context exists, so `GetAccountContext` and `GetPrimaryIdentifier` are not available inside a gate. Read identifiers with `GetPlayerIdentifiers`.
:::

There is no unregister export. A resource's gates are removed when it stops. When a gate rejects a player, Core fires the local server event `core.connection.rejected.v1` with `(source, gateName, rejectionText)`.

## GetConnectionGates

```lua
exports['feather-core']:GetConnectionGates()
```

Returns `ok = true` with the registered gates in run order. Each entry has `name`, `owner`, `priority`, `timeoutMs`, `failClosed`, `type` (`function` or `export`) and `label`.

```lua
local gates = exports['feather-core']:GetConnectionGates()
if gates.ok then
    for _, gate in ipairs(gates.value) do
        print(gate.priority, gate.name, gate.owner)
    end
end
```

The `CoreConnectionGates` server console command prints the same list.
