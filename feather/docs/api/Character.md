---
title: "Character Sessions"
description: "Feather character session exports, session snapshots, lifecycle events, and feather-character's exports, logout checkpoints and domain events."
---

# Character Sessions <Badge type="info" text="Server" /> <Badge type="info" text="Client" />

`feather-core` owns the runtime binding between a connected player, their account and their active character, called a session. `feather-character` owns everything else about characters: records, selection, creation, appearance, spawning, position saving, logout and deletion. This page covers both.

## Session snapshot

Each activation creates a new session with a server-generated UUID `sessionId`. Session exports and events return this snapshot:

| Field | Type | Description |
| --- | --- | --- |
| `sessionId` | string | UUID, unique for every activation. |
| `source` | number | Player server ID. |
| `accountId` | string | Account UUID. |
| `characterId` | string | Character ID supplied by `feather-character`. |
| `generation` | number | Counts activations for this source. |
| `state` | string | `ready`, `leaving` or `left`. |
| `activatedAt` | number | Unix time the session became ready. |
| `reason` | string | Leaving and left snapshots only. For example `logout` or `disconnect`. |
| `leavingAt` / `leftAt` | number | Leaving and left snapshots only. |

::: warning
`source` and `sessionId` are runtime addresses, not credentials. Holding a session does not authorize anything. Ownership, permission, inventory and distance checks are still your job.
:::

## GetSessionContext

<Badge type="info" text="Server" />

```lua
exports['feather-core']:GetSessionContext(source)
exports['feather-core']:RequireSession(source)
```

Both names call the same function. They return the player's current session, and only if it is in the `ready` state.

| Parameter | Type | Description |
| --- | --- | --- |
| `source` | number | Player server ID. |

**Returns** `ok = true` with the snapshot, or `ok = false` with `character_required` if the player has no ready session (not selected yet, or already logging out).

```lua
local session = exports['feather-core']:RequireSession(source)
if not session.ok then
    return session -- character_required
end

print(('source %s is playing character %s'):format(source, session.value.characterId))
```

## IsSessionCurrent

<Badge type="info" text="Server" />

```lua
exports['feather-core']:IsSessionCurrent(source, sessionId, characterId)
```

Checks that a session you captured earlier is still the player's current, ready session. Use it before committing delayed work.

| Parameter | Type | Description |
| --- | --- | --- |
| `source` | number | Player server ID. |
| `sessionId` | string | The session ID you captured. |
| `characterId` | string | Optional. If given, must also match. |

**Returns** a plain boolean, not an envelope.

```lua
local session = exports['feather-core']:RequireSession(source)
if not session.ok then return end

local sessionId, characterId = session.value.sessionId, session.value.characterId

SetTimeout(5000, function()
    -- The player may have logged out or switched characters in the meantime.
    if not exports['feather-core']:IsSessionCurrent(source, sessionId, characterId) then
        return
    end
    GiveCraftedItem(characterId)
end)
```

Once a session starts leaving, it is no longer current. RPC routes registered with `requireCharacter = true` also recheck the session before sending a response, so delayed handlers cannot report success after logout. See [RPC](/api/RPC).

## Session ownership exports

<Badge type="info" text="Server" />

These change session state. `feather-character` calls them after it has validated character ownership. Core does not restrict which resource calls them, so do not call them from your own resources unless you are replacing `feather-character`.

### ActivateSession

```lua
exports['feather-core']:ActivateSession(source, characterId)
```

Creates a `ready` session and publishes `core.session.ready.v1`.

| Code | When |
| --- | --- |
| `invalid_input` | Invalid source, or `characterId` is nil. |
| `conflict` | The source already has a session, or the character is active on another source. |
| `unauthenticated` | The source has no connected account context. |
| `session_unavailable` | A session ID could not be generated. |

### BeginSessionLeaving

```lua
exports['feather-core']:BeginSessionLeaving(source, reason)
```

Moves a `ready` session to `leaving` and publishes `core.session.leaving.v1`. `reason` defaults to `'logout'`. Fails with `character_required` if there is no ready session.

### CompleteSessionLeaving

```lua
exports['feather-core']:CompleteSessionLeaving(source, sessionId)
```

Ends a `leaving` session, frees the source and character, and publishes `core.session.left.v1`. Fails with `session_stale` if the session is not leaving or the ID does not match.

When a player drops, Core moves their session through `leaving` to `left` on its own, with reason `disconnect`.

## Session events

Core declares these on its [event broker](/api/Events). Each payload is the session snapshot.

| Event | When |
| --- | --- |
| `core.session.ready.v1` | A session was activated. |
| `core.session.leaving.v1` | A session started leaving. |
| `core.session.left.v1` | A session ended. |

```lua
local sub = exports['feather-core']:SubscribeEvent('core.session.left.v1', function(session)
    ClearCachedCharacter(session.characterId)
end)
```

Core also fires the same names as local server events for tightly scoped integrations. Prefer `SubscribeEvent`.

### Lifecycle order

```text
Login
  feather-character validates ownership
  -> ActivateSession             -> core.session.ready.v1
  -> spawn plan applied          -> character.ready.v1, then character.spawned.v1

Logout
  -> BeginSessionLeaving         -> core.session.leaving.v1
                                 -> character.leaving.v1
  -> CompleteSessionLeaving      -> core.session.left.v1
                                 -> character.left.v1

Disconnect
  Core transitions ready -> leaving -> left and releases the source and character
```

## feather-character

`feather-character` provides character creation, selection, appearance, first spawn, position saving, `/logout`, `/savequit` and deletion. It requires `feather-mysql`, `feather-core`, `feather-routing`, `feather-economy` and `feather-menu-v2`, started in that order. Run `CharacterV2Status` in the server console and wait for `state=ready` before letting players in.

Character IDs are UUIDs generated by the database when a character is created. Store the `characterId` as the durable identity. A player's `source` is only the address of their current connection.

### Configuration

`feather-character`'s `config.lua` controls:

| Setting | Default | Purpose |
| --- | --- | --- |
| `maxCharacters` | `5` | Characters allowed per account. |
| `identity` | | Byte limits for first name, last name (24 each) and description (512), and the allowed birth-date range (`1819-01-01` to `1881-12-31`). |
| `appearance.maxDocumentBytes` | `65536` | Largest saved appearance document. |
| `spawnPoints` | 8 towns | Starting towns a new character can pick, with their spawn positions. |
| `arrivals` | enabled | Optional horse arrival sequences for starting towns. |
| `preview` | | Selector and creator ped positions, cameras and timeouts. |
| `sceneEnvironment` | enabled | Fixed time and weather in the selector and creator when `feather-weather` is running. Missing Weather never blocks login. |

### Domain events

`feather-character` declares these on Core's event broker. Subscribe with `SubscribeEvent`.

| Event | When |
| --- | --- |
| `character.ready.v1` | Activation succeeded, before the spawn finishes. |
| `character.spawned.v1` | The character was revealed in the shared world. |
| `character.leaving.v1` | Logout, save-quit, aborted activation or resource stop began. |
| `character.left.v1` | The character has left. |

Every payload is `{ source, accountId, characterId, sessionId }`.

```lua
CreateThread(function()
    if not exports['feather-core']:AwaitReady(30000).ok then return end

    local sub = exports['feather-core']:SubscribeEvent('character.spawned.v1', function(payload)
        print(('character %s spawned for source %s'):format(payload.characterId, payload.source))
    end)
    if not sub.ok then
        print(('subscribe failed: %s'):format(sub.code)) -- not_found if feather-character is not running
    end
end)
```

::: tip
`SubscribeEvent` fails with `not_found` until `feather-character` has declared the event. If your resource can start first, retry or wait for `feather-character` to report ready.
:::

### GetCapabilities / GetHealth

<Badge type="info" text="Server" />

```lua
exports['feather-character']:GetCapabilities()
exports['feather-character']:GetHealth()
```

`GetCapabilities` returns `ok = true` with `{ resource, state, contract = 1, features }`. When ready, `features` is `{ profiles = 1, creation = 1, activation = 1, spawn = 1 }`; otherwise it is empty, so a feature check fails closed.

`GetHealth` returns `ok = true` with `{ state, phase, contract }`, plus `failure` after a startup error. `state` is `starting`, `ready` or `failed`.

```lua
local caps = exports['feather-character']:GetCapabilities()
if not caps.ok or caps.value.state ~= 'ready' or (caps.value.features.activation or 0) < 1 then
    return -- feather-character is not ready
end
```

### HasActiveCharacter

<Badge type="info" text="Client" />

```lua
exports['feather-character']:HasActiveCharacter()
```

Returns `true` once the local player has a character in the world, `false` otherwise. Plain boolean.

```lua
if not exports['feather-character']:HasActiveCharacter() then return end
```

### RegisterLogoutCheckpoint

<Badge type="info" text="Client" />

```lua
exports['feather-character']:RegisterLogoutCheckpoint(name, exportName)
```

Registers one of your own client exports to run before a voluntary `/logout` or `/savequit`. Use it to flush client state first.

| Parameter | Type | Description |
| --- | --- | --- |
| `name` | string | Checkpoint name. Another resource cannot replace your registration. |
| `exportName` | string | Name of a client export in your resource. |

**Returns** `ok = true` with `{ name, owner, exportName }`, or `invalid_registration` / `conflict`.

Your export receives `{ characterId, reason }`, where `reason` is `'logout'` or `'save_quit'`. It must return a table with `ok = true`. An error, a non-table result or `ok = false` vetoes the logout with `checkpoint_failed`. Checkpoints are removed when your resource stops. They do not run on disconnect.

```lua
-- Client
exports('FlushBeforeLogout', function(context)
    local saved = SaveLocalState(context.characterId)
    if not saved then
        return { ok = false, code = 'save_failed', message = 'Could not save local state.' }
    end
    return { ok = true, value = true }
end)

CreateThread(function()
    local result = exports['feather-character']:RegisterLogoutCheckpoint('my-resource', 'FlushBeforeLogout')
    if not result.ok then print(result.code) end
end)
```

### Client lifecycle events

`feather-character` also fires local client events:

| Event | Payload |
| --- | --- |
| `Feather:Character:Spawned` | `{ id, characterId, first_name, last_name, model }` |
| `feather-character:client:runtime-ready.v1` | Same payload, fired after the runtime is ready. |
| `Feather:Character:Logout` | `{ characterId, reason }` |

### character-profile provider

<Badge type="info" text="Server" />

`feather-character` registers the default `character-profile` provider (contract 1) with Core. Read character data through this provider or the session exports, not by querying `feather-character`'s own `fc2_*` tables. Resolve it through [`GetProvider`](/api/Providers):

```lua
local resolved = exports['feather-core']:GetProvider('character-profile', nil, 1)
if not resolved.ok then return end

local profile = resolved.value.implementation.GetCurrentProfile(source)
if profile.ok then
    print(profile.value.firstName, profile.value.lastName)
end
```

| Method | Returns |
| --- | --- |
| `GetIdentity(characterId)` | `{ characterId, accountId, status }` |
| `GetProfile(characterId)` | Profile of an active character. |
| `GetCurrentProfile(source)` | Profile of the player's current session, or `character_required`. |
| `ListProfiles(accountId)` | Array of the account's active profiles. |
| `OwnsCharacter(accountId, characterId)` | `{ owned = true }` or `{ owned = false }` |
| `SearchProfiles(query, page, limit)` | Restricted to `feather-admin`; other callers get `forbidden`. |

A profile has `characterId`, `firstName`, `lastName`, `dateOfBirth`, `model`, `description` and `status`. `GetProfile` returns `not_found` for missing or deleted characters; `GetIdentity` returns any stored character, including its `status`.
