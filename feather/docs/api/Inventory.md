---
description: "Feather Inventory API: readiness, character inventories, durable item grants, usable items, metadata, equipment, guards, events and hotbar exports."
---

# Inventory <Badge type="info" text="Server" /> <Badge type="info" text="Client" />

`feather-inventory` gives each character a weight- and slot-based inventory and provides custom storage, ground drops, usable items, unique item instances with versioned metadata, persisted equipment slots and row-locked transactions. This page covers version 0.21.0.

Every mutation is server-authoritative. The client API only opens and closes the ledger and reads hotbar presentation settings.

## Install and requirements

Requirements:

- A RedM server on a current Cfx.re artifact
- MariaDB or MySQL with `feather-mysql` (the only hard manifest dependency)
- `feather-core` (sessions, authorization, locale, notifications)
- `feather-notify` for client notifications
- `feather-settings` (optional) so players can choose hotbar visibility and opacity

Use a packaged release. The `feather-recipe` installer downloads `feather-inventory.zip` from the latest GitHub release, which already contains the built UI, so server owners do not need Node.js or pnpm. A source checkout must build `web/` into `ui/` first.

```cfg
ensure feather-mysql
ensure feather-core
ensure feather-notify
ensure feather-settings
ensure feather-inventory
```

Schema bootstrap:

- Fresh installs use the schema from `feather-recipe`. The recipe also imports Inventory's packaged `database/character_ammunition.sql`.
- On every start Inventory creates the tables and columns it owns (grant, consumption, collection and move-recovery receipt tables, and the shared ammunition ledger) and verifies them before it reports ready. Invalid schema fails startup rather than triggering repair. The database account needs normal create/alter permissions.
- Character ownership uses UUIDs stored as `CHAR(36)`. Numeric legacy character ids are rejected.

Review `config.lua` before opening the server. Keep `Config.DevMode = false` in production. `InvMoveHealth` in the server console reports move-recovery health.

## Result envelope

Inventory returns its own envelope. The failure shape nests the error, which differs from Core's flat envelope:

```lua
{ ok = true,  value = <result>, correlationId = <id?> }
{ ok = false, error = { code = 'stable_code', message = '...', details = {} }, correlationId = <id?> }
```

::: warning
Test `result.ok == true`, never `if result then`. A failure envelope is a truthy table. Read errors from `result.error.code`, not `result.code`.
:::

General codes are `invalid_input`, `not_found`, `denied`, `conflict`, `unsupported`, `limit_exceeded`, `dependency_missing` and `internal`. Individual exports add domain codes such as `authorization_denied`, `idempotency_conflict`, `grant_cancelled`, `grant_already_delivered`, `item_unavailable`, `unique_requires_issuer`, `not_ready` and `startup_failed`.

A few older helpers return plain values instead of envelopes. They are called out below.

## AwaitReady

Waits until Inventory finishes schema setup and API registration. Exports are registered before the database work completes, so resource start order alone does not mean Inventory is ready. Durable grant, consumption and collection exports fail closed until ready.

```lua
exports['feather-inventory']:AwaitReady(timeoutMs)
```

| Parameter | Type | Description |
| --- | --- | --- |
| `timeoutMs` | integer? | Milliseconds to wait, `0` to `60000`. Defaults to `30000`. |

Returns `Ok({ state = 'ready' })`, or an error with code `not_ready` (still starting) or `startup_failed`, with `details = { state, reason }`.

```lua
CreateThread(function()
    local ready = exports['feather-inventory']:AwaitReady(30000)
    if not ready.ok then
        print('Inventory unavailable:', ready.error.code, ready.error.details.reason)
        return
    end
    -- Safe to call Inventory exports from here.
end)
```

## GetHealth

```lua
exports['feather-inventory']:GetHealth()
```

Returns `Ok({ state, failure })`, where `state` is `starting`, `ready` or `failed`.

## The initiate API table

`initiate` returns a table of functions grouped by domain. The README lists it as the supported contract for the grouped API. Await readiness before acquiring it.

```lua
-- server
local Inventory = exports['feather-inventory']:initiate()

-- client
local Inventory = exports['feather-inventory']:initiate()
```

The server table contains:

| Key | Covers |
| --- | --- |
| `Inventory` | Containers, capacity, open/close, access control |
| `Items` | Definitions, grants, removal, use, drop, condition |
| `Instances` | Item identity, `stack`/`unique` mode, versioned metadata |
| `Equipment` | Persisted `character x slot -> instance` storage |
| `Guards` | Veto a move or destroy before it happens |
| `Categories` | Ledger category tabs |
| `Diagnostics` | Transaction counters and read-only integrity scans |
| `Transaction`, `MutateItem`, `CreateInstance`, `DestroyInstances`, `UseItemAction` | Atomic, row-locked mutations |
| `GetCapabilities`, `GetItemForCharacter`, `GetEquippedForCharacter`, `SetEquippedForCharacter`, `GetCharacterInventory` | Top-level aliases |

The client table contains only `Action` (see [Client ledger control](#client-ledger-control)).

Functions on these tables named `Internal*`, `Emit*`, `RegisterInternalUseGuard` and the locked-snapshot guard helpers are private to the resource.

### Capabilities

```lua
Inventory.GetCapabilities()
```

Returns `Ok({ version, contractVersion, features, characterIdentity })`. `contractVersion` is currently `4`. Compare it numerically at startup and check the feature flags you depend on, for example `durableUniqueCharacterGrants` and `durableUniqueGrantCancellation` before issuing unique items.

```lua
local Inventory = exports['feather-inventory']:initiate()
local caps = Inventory.GetCapabilities()
if not caps.ok or (tonumber(caps.value.contractVersion) or 0) < 4 then
    error('feather-inventory contract 4 or newer is required')
end
```

## GetCharacterInventory

Resolves a UUID character's own container without querying Inventory's tables. Also available as `Inventory.Inventory.GetCharacterInventory` and `Inventory.GetCharacterInventory`.

```lua
exports['feather-inventory']:GetCharacterInventory(characterId)
```

| Parameter | Type | Description |
| --- | --- | --- |
| `characterId` | string | Character UUID |

Returns `Ok({ id, maxWeight, ignoreItemLimit, name, characterId })`, or `not_found` if the character has no inventory.

```lua
local inv = exports['feather-inventory']:GetCharacterInventory(characterId)
if inv.ok then
    print(inv.value.id, inv.value.maxWeight)
end
```

To list the contents, pass `inv.value.id` to `Inventory.Inventory.GetInventoryItems(id)`.

## GrantCharacterItem

Grants a stackable catalog item to an online or offline UUID character in one transaction.

```lua
exports['feather-inventory']:GrantCharacterItem(characterId, itemName, quantity, reason)
```

| Parameter | Type | Description |
| --- | --- | --- |
| `characterId` | string | Character UUID |
| `itemName` | string | Existing item definition name |
| `quantity` | integer | `1` to `10000` |
| `reason` | string? | Audit reason, up to 100 characters. Defaults to `trusted_character_grant`. |

Returns `Ok({ characterId, inventoryId, definitionId, itemName, quantity })`. Unique definitions fail with `unique_requires_issuer`; capacity failures roll back the whole grant.

```lua
local granted = exports['feather-inventory']:GrantCharacterItem(
    characterId, 'ammo_revolver_regular', 24, 'admin_ammo_grant')
if not granted.ok then
    print(granted.error.code, granted.error.message)
end
```

::: warning
This export keeps no receipt. Retrying after an unknown outcome can grant twice. For purchases and rewards a player could be charged or credited for, use [GrantCharacterItemOnce](#grantcharacteritemonce).
:::

## RemoveCharacterInventoryInstance

Removes one exact instance that the character currently holds. The row is locked, ownership is rechecked and every registered destroy guard runs before commit. Stale or moved instance ids are rejected.

```lua
exports['feather-inventory']:RemoveCharacterInventoryInstance(characterId, instanceId, reason)
```

| Parameter | Type | Description |
| --- | --- | --- |
| `characterId` | string | Character UUID |
| `instanceId` | integer | `inventory_items` row id |
| `reason` | string? | Audit reason, up to 100 characters. Defaults to `admin_remove`. |

Returns `Ok({ instanceId, inventoryId, definitionId, itemName, displayName })`, or `not_found` if the character does not hold the instance.

```lua
local removed = exports['feather-inventory']:RemoveCharacterInventoryInstance(
    characterId, instanceId, 'admin_remove')
```

## GrantCharacterItemOnce

Receipt-backed stack grant. The item and a durable receipt commit in one transaction, keyed by the calling resource and `grantId`, so a retry after a timeout or restart returns the original result instead of granting again. Only resources listed in `Config.TrustedIdempotentGrantCallers` may call it (default: `feather-shops`).

```lua
exports['feather-inventory']:GrantCharacterItemOnce(request)
```

| Field | Type | Description |
| --- | --- | --- |
| `grantId` | string | Stable operation id, up to 128 characters of letters, digits and `._:-` |
| `characterId` | string | Character UUID |
| `definitionId` | integer | Item definition id |
| `itemName` | string | Item name; must match `definitionId` |
| `quantity` | integer | `1` to `100` |

No other fields are accepted. Returns `Ok({ grantId, characterId, inventoryId, definitionId, itemName, quantity, instanceIds, replayed })`.

| Error code | Meaning |
| --- | --- |
| `authorization_denied` | Caller is not in the trusted list |
| `idempotency_conflict` | `grantId` was already used with a different payload |
| `grant_cancelled` | The grant was durably cancelled and will never deliver |
| `item_unavailable` | Definition missing, archived or name mismatch |
| `unique_requires_issuer` | Definition is `unique` |

```lua
local request = {
    grantId = orderId,
    characterId = buyerCharacterId,
    definitionId = definition.id,
    itemName = definition.name,
    quantity = 5,
}
local result = exports['feather-inventory']:GrantCharacterItemOnce(request)
if result.ok then
    print('delivered', result.value.quantity, 'replayed:', result.value.replayed)
end
```

### CancelCharacterItemGrant

Takes the exact same request. If it wins the receipt lock first, it stores a terminal cancelled receipt and returns `Ok({ ..., cancelled = true, delivered = false, replayed })`; a later grant with that `grantId` fails with `grant_cancelled`. If delivery already committed, it fails with `grant_already_delivered`, even if the items have since been used or moved.

::: tip
Call cancel only after your resource has durably decided to compensate instead of deliver. Never infer "not delivered" from items being absent.
:::

## GrantCharacterUniqueItemOnce

Receipt-backed issuance of exactly one non-weapon `unique` instance with its full metadata document. Only resources in `Config.TrustedUniqueGrantCallers` may call it (default: `bcc-stables`). Requires the `durableUniqueCharacterGrants` capability.

```lua
exports['feather-inventory']:GrantCharacterUniqueItemOnce(request)
```

| Field | Type | Description |
| --- | --- | --- |
| `grantId` | string | Stable operation id (same rules as above) |
| `characterId` | string | Character UUID |
| `definitionId` | integer | Active `unique` definition id |
| `itemName` | string | Item name; must match `definitionId` |
| `metadata` | table | JSON-compatible document: at most 4096 encoded bytes, depth 6 and 128 value nodes; no cycles or mixed array/object keys |
| `collectionKey` | string? | Deliver into a configured private collection instead of carried inventory |

Weapon definitions are refused. Returns `Ok({ grantId, characterId, definitionId, itemName, inventoryId, instanceId, revision, delivered = true, cancelled = false, replayed })`. `revision` is the issuance revision. A replay returns the historical identity even after the item was transferred or destroyed; it never replaces the item.

```lua
local request = {
    grantId = savedOperationId,
    characterId = buyerCharacterId,
    definitionId = saddleDefinitionId,
    itemName = 'horse_saddle',
    metadata = { version = 1, durability = 100 },
}
local delivered = exports['feather-inventory']:GrantCharacterUniqueItemOnce(request)
```

`CancelCharacterUniqueItemGrant(request)` takes the same request and follows the same rules as `CancelCharacterItemGrant`.

## Usable items

Usable items are registered through the `initiate` table. A resource may replace its own registration; another resource gets `conflict`. `UseItem` re-derives ownership from the item row, so a client cannot use an item it does not hold. The hotbar uses the same server path.

### RegisterUsableAction

Preferred for inventory-owned effects. The consume or metadata change, ownership and revision checks, guards and audit events share one transaction.

```lua
Inventory.Items.RegisterUsableAction(itemName, action, afterCommit, ownerResource)
```

| Parameter | Type | Description |
| --- | --- | --- |
| `itemName` | string | Item definition name |
| `action` | table | Either `{ consume = true }` or `{ metadata = { ... } }` (whole-document replacement, max 4096 bytes), not both |
| `afterCommit` | function? | `function(committed, item, src, refresh, useContext)`, called after commit |
| `ownerResource` | string? | Defaults to the calling resource |

```lua
local Inventory = exports['feather-inventory']:initiate()

Inventory.Items.RegisterUsableAction('consumable_apple', { consume = true },
    function(committed, item, src, refresh)
        TriggerEvent('my-hunger:apple-eaten', src)
        refresh() -- repaint the ledger if it is open
    end)
```

If `afterCommit` errors, the result reports `mutationCommitted = true`; the item change cannot be rolled back.

### RegisterUsableItem

Callback form for effects that need custom logic.

```lua
Inventory.Items.RegisterUsableItem(itemName, callback, ownerResource)
```

The callback receives `(item, src, refresh, useContext)`, where `item` is the joined item row. Return nothing or `{ ok = true }` for success, or a failure envelope to reject. An error becomes `internal`. Only one use runs per instance at a time, and the instance cannot be moved or destroyed while its callback runs. Use Inventory's transactional APIs inside the callback to consume the item.

```lua
Inventory.Items.RegisterUsableItem('bandage', function(item, src, refresh)
    local removed = Inventory.Items.RemoveItemById(item.id)
    if not removed.ok then return removed end
    TriggerEvent('my-medical:bandage-used', src)
    refresh()
    return { ok = true }
end)
```

`Inventory.Items.UseItem(instanceId, source, context?)` triggers the same path directly.

## Durable consumption receipts

For resources that consume an exact item on a player's behalf and need lost-reply safety (for example feeding a horse). Each operation binds one ordinary stack item instance to a durable receipt. Callers must be listed per resource, purpose and item name in `Config.TrustedConsumptionCallers` (shipped entries are for `bcc-stables`).

| Export | Purpose |
| --- | --- |
| `GetConsumptionContract()` | Plain table: `{ contractVersion, ready, durableConsumption, durableWear, conditionKey, conditionMaximum }` |
| `ConsumeCharacterItemOnce(request)` | Remove the exact instance and record `state = 'consumed'` |
| `InspectCharacterConsumption(request)` | Read the stored receipt without changing anything |
| `CancelCharacterConsumption(request)` | Record `state = 'cancelled'` so the operation can never consume |
| `WearCharacterItemOnce(request)` | Reduce the item's condition by `wear` (or remove it at zero) and record `state = 'used'` |
| `InspectCharacterItemWear(request)`, `CancelCharacterItemWear(request)` | Inspect or cancel a wear operation |

| Field | Type | Description |
| --- | --- | --- |
| `operationId` | string | UUID; your durable operation id |
| `characterId` | string | Character UUID |
| `instanceId` | integer | Exact item instance |
| `definitionId` | integer | Its definition id |
| `expectedRevision` | integer | Instance revision you read |
| `itemName` | string | Its definition name |
| `purpose` | string | Configured purpose, for example `stables.care.v1` |
| `effectReference` | string | Your reference for the effect, up to 128 characters |
| `wear` | integer | Wear exports only: `0` to `maximumDurability` |
| `maximumDurability` | integer | Wear exports only: `1` to `1000000`, not above `Config.Condition.Max` |

Success returns `Ok` with the request fields plus `state`, `inventoryId`, `replayed`, and for wear `remainingDurability` and `broken`. Always read `state`, including on replay. `outcome_unknown` means inspect or retry the identical request; never switch to a new operation id or refund based on the item being absent.

## Items

All on the `initiate` table. In these functions an inventory argument that is a number means a player source, and a string means an inventory UUID.

| Function | Returns |
| --- | --- |
| `Items.GetDefinitions()` | `Ok(Definition[])`, including `instance_mode` |
| `Items.ItemExists(itemName)` | `Ok(boolean)` |
| `Items.GetItem(instanceId)` | `Ok(row)` or `not_found` |
| `Items.GetItemCount(itemName, sourceOrUuid)` | `Ok(number)` |
| `Items.InventoryHasItems({ { name, quantity } }, sourceOrUuid)` | `Ok(boolean)` |
| `Items.GrantItem(itemName, quantity, sourceOrUuid)` | `Ok({ displayName, quantity, instanceIds, ... })` |
| `Items.AddItem(itemName, quantity, metadata?, sourceOrUuid)` | Older grant path that accepts initial metadata |
| `Items.RemoveItemByName(itemName, quantity, sourceOrUuid?)` | `Ok({ removed, instanceIds })`; all or nothing |
| `Items.RemoveItemById(instanceId)` | Removes one instance |
| `Items.DropItemsOnGround(inventoryId, items, x, y, z, context?)` | Moves instances to a ground pile |
| `Items.GetCondition(instanceId)` | `Ok(number or nil)` |
| `Items.SetCondition(instanceId, value)` / `Items.AdjustCondition(instanceId, delta)` | `Ok({ condition, revision })`; refused on stackable definitions |

Predicates return `Ok(boolean)`: read `.value` and treat `ok = false` as "no". `GrantItem` refuses `unique` definitions with `unique_requires_issuer`. Removal helpers consult destroy guards and fail with `denied` on a veto.

```lua
local Inventory = exports['feather-inventory']:initiate()

local result = Inventory.Items.GrantItem('consumable_apple', 10, source)
if not result.ok then
    print(result.error.code) -- e.g. 'inventory_full', 'weight_limit', 'item_restricted'
    return
end
for _, instanceId in ipairs(result.value.instanceIds) do
    Inventory.Instances.MergeMetadata(instanceId, { source = 'daily_reward' })
end
```

Condition is a per-instance value from `0` to `Config.Condition.Max`, stored under `Config.Condition.Key` in the metadata document. Inventory owns the convention; your resource decides when items wear.

## Custom inventories

Register a foreign key once at startup, then register one inventory per entity and store the returned UUID on your row.

```lua
Inventory.Inventory.RegisterForeignKey(tableName, foreignKeyType, primaryKeyName)
Inventory.Inventory.RegisterInventory(tableName, id, displayName, ignoreItemLimits, maxWeight, restrictedItems, ownerCharacterId, isPublic, maxSlots)
```

| Parameter | Type | Description |
| --- | --- | --- |
| `tableName` | string | Your table; must be a valid SQL identifier |
| `foreignKeyType` | string | SQL type of your primary key, for example `BIGINT UNSIGNED` |
| `primaryKeyName` | string | Your primary key column |
| `id` | any | Row id in your table |
| `displayName` | string? | Title shown on the ledger |
| `ignoreItemLimits` | boolean? | Ignore per-item quantity caps |
| `maxWeight` | number? | `nil` uses `Config.maxWeight`; `0` means no weight limit |
| `restrictedItems` | string[]? | Item names this inventory refuses |
| `ownerCharacterId` | string? | Character UUID that may manage access |
| `isPublic` | boolean? | Readable by anyone nearby |
| `maxSlots` | integer? | `nil` uses `Config.maxItemSlots` |

`RegisterInventory` returns `Ok({ uuid, id })`. Most `Items` functions take the UUID; `Instances`, transactions and access functions take the numeric id. Optional settings are written only when passed, so calling it on every spawn is safe.

```lua
local Inventory = exports['feather-inventory']:initiate()

AddEventHandler('onResourceStart', function(resource)
    if resource ~= GetCurrentResourceName() then return end
    Inventory.Inventory.RegisterForeignKey('wagons', 'BIGINT UNSIGNED', 'id')
end)

local registered = Inventory.Inventory.RegisterInventory(
    'wagons', wagon.id, 'Wagon Bed', false, 400.0, nil, wagon.ownerCharacterId, false, 60)
if registered.ok then
    MySQL.update.await('UPDATE wagons SET inventory_uuid = ? WHERE id = ?',
        { registered.value.uuid, wagon.id })
end
```

Other container functions:

| Function | Purpose |
| --- | --- |
| `Inventory.GetInventory(uuidOrId)` | `Ok({ id, maxWeight, ignoreItemLimit, name })` |
| `Inventory.GetCustomInventory(tableName, ownerId)` | `Ok({ id, uuid, maxWeight, ignoreItemLimit })` |
| `Inventory.GetInventoryItems(inventoryId)` | `Ok(rows)` as rendered by the ledger |
| `Inventory.InventoryCanHold(items, sourceOrUuid)` / `InventoryCanHoldById(items, inventoryId)` | `Ok({ accepted, code?, message })`; items use `{ item, quantity }` |
| `Inventory.EvaluateSlotMove(fromId, fromSlot, toId, toSlot)` | Whether a drag would fit in both directions |
| `Inventory.OpenInventory(source, otherUuid?, target?)` / `CloseInventory(source)` | Open or close the ledger for a player |
| `Inventory.GetContainerLifecycle(inventoryId)` | Inspect before deleting the owning entity |
| `Inventory.DeleteContainerIfEmpty(inventoryId, expectedLocation, reason)` | Delete an empty custom container; `conflict` if anything remains |
| `Inventory.RecoverContainerContents(inventoryId, targetInventoryId, expectedLocation, reason)` | Move every item to another inventory and delete the source atomically |

::: info
For capacity checks, a refusal is a success: `ok = true` with `accepted = false`. `ok = false` means the check itself failed.
:::

Delete your owning row only after `DeleteContainerIfEmpty` or `RecoverContainerContents` succeeds. Character and ground containers are protected from these calls.

## Access control

```lua
Inventory.Inventory.CanAccessInventory(source, inventoryId, action, context)
```

`action` is one of `Inventory.Inventory.AccessModes`: `READ`, `INSERT`, `REMOVE`, `MANAGE`. `MANAGE` is owner/admin only. Access is rechecked on every call, not cached.

```lua
local modes = Inventory.Inventory.AccessModes
local decision = Inventory.Inventory.CanAccessInventory(source, inventoryId, modes.REMOVE,
    { reason = 'my_resource_take' })
if decision.ok ~= true then
    print(decision.error.code, decision.error.message)
end
```

| Function | Returns |
| --- | --- |
| `GrantInventoryAccess(source, inventoryId, characterId)` / `RevokeInventoryAccess(...)` | Result; `source` must own the inventory or be an admin |
| `SetInventoryPublic(source, inventoryId, isPublic)` | Result |
| `ListInventoryAccess(source, inventoryId)` | `Ok(rows)`; iterate `.value` |
| `HasInventoryAccessGrant(characterId, inventoryId)` | `Ok(boolean)` |
| `GrantTemporaryAccess(source, inventoryId, ttlSeconds?)` / `RevokeTemporaryAccess(source, inventoryId)` | Result |
| `HasTemporaryAccess(source, inventoryId)` | `Ok(boolean)` |
| `GetInventoryOwnerResult(inventoryId)` | `Ok(characterId)` or `not_found` |
| `GetInventoryOwner(inventoryId)` | Plain value: owner character id or `nil` |
| `GetInventoryOwnerAndVisibility(inventoryId)` | Plain values: `ownerCharacterId, isPublic` |

All functions are under `Inventory.Inventory`. Containers that use `feather-access` delegation reject the legacy share functions and use exact capability grants instead.

## Instances and metadata

`instanceId` is the `inventory_items` row id. It is preserved when an item moves, so identity, metadata and revision travel with it. Definitions are either `stack` (units join compartments with equal metadata) or `unique` (never join).

| Function | Purpose |
| --- | --- |
| `Instances.GetInstance(instanceId)` | `Ok({ id, inventoryId, slot, revision, metadata, definition = { id, name, weight, instanceMode, ... } })` |
| `Instances.GetItemForCharacter(characterId, instanceId)` | Same, but `not_found` unless that character holds it |
| `Instances.FindInstances(inventoryId, definitionName?)` | Instances inside one inventory |
| `Instances.ReadMetadata(instanceId)` | `Ok({ document, revision })`; missing documents read as `{}` |
| `Instances.WriteMetadata(instanceId, document, expectedRevision?, correlationId?)` | Replace the document; compare-and-set when `expectedRevision` is given |
| `Instances.MergeMetadata(instanceId, patch, correlationId?)` | Patch keys; `nil` removes a key |
| `Instances.IsUniqueDefinition(definitionId)` | Plain boolean |
| `Instances.SetInstanceMode(definitionId, mode)` | Refused while owned instances exist |
| `Instances.SetDefinitionArchived(definitionId, archived, reason?)` | Retire a definition without deleting owned items |
| `Instances.GetDefinitionMigrationPreflight(sourceId, targetId)` / `MigrateDefinitionInstances(sourceId, targetId, reason)` | Move owned instances to a compatible replacement definition |

`revision` changes on any row change, including a move. A compare-and-set against a stale revision fails with `conflict`. Documents are capped at 4096 bytes (`limit_exceeded`). Keep independently mutable state on `unique` definitions.

```lua
local current = Inventory.Instances.ReadMetadata(instanceId)
if current.ok then
    local written = Inventory.Instances.WriteMetadata(instanceId,
        { serial = current.value.document.serial, engraved = true }, current.value.revision)
    if not written.ok and written.error.code == 'conflict' then
        -- Someone else changed or moved the item; read again.
    end
end
```

## Transactions

`Inventory.Transaction(context, body)` runs a body that commits completely or not at all. Rows read with `tx:GetItemForUpdate` stay locked until commit. Returning a failure envelope from the body rolls back with your reason; raising an error rolls back as `internal`.

Handle methods: `GetItemForUpdate`, `GetQuantity`, `AddQuantity`, `CreateInstance`, `RemoveQuantity`, `RemoveInstances`, `SetMetadata`, `MoveInstance`, `AssertAccess`.

A Lua handle cannot cross a resource boundary, so other resources normally use the data-only forms, which run the locked mutation inside Inventory:

| Function | Purpose |
| --- | --- |
| `Inventory.MutateItem(context, spec)` | Remove and add quantities and update one item's document atomically |
| `Inventory.CreateInstance(context, spec)` | Create one `unique` instance with its complete document in a character's inventory |
| `Inventory.DestroyInstances(context, spec)` | Destroy exact instances from a named inventory and expected owner domain |
| `Inventory.UseItemAction(context, spec)` | Declarative consume or metadata use |

`context` holds `reason`, `correlationId`, `resource` and optionally `actorSource` and `actorCharacterId`. It improves the audit trail and never grants authority; with an `actorSource`, each operation checks that player's live access.

```lua
local created = Inventory.CreateInstance({ reason = 'tool_purchase' }, {
    characterId = characterId,
    definitionId = lanternDefinitionId,
    metadata = { condition = 100 },
})
if created.ok then
    print(created.value.instanceId, created.value.revision)
end
```

::: warning
The context `idempotencyKey` cache is in memory (500 entries, 60 seconds) and does not survive a restart. For anything economic, keep your own persisted operation record or use the receipt-backed exports above.
:::

## Guards

Guards let another resource veto a move or destroy before it happens.

```lua
Inventory.Guards.RegisterMoveGuard(name, callback)
Inventory.Guards.RegisterDestroyGuard(name, callback)
Inventory.Guards.UnregisterMoveGuard(name)
Inventory.Guards.UnregisterDestroyGuard(name)
Inventory.Guards.CanMoveInstance(instanceId, context) -- returns allowed, reason
Inventory.Guards.CanDestroyInstance(instanceId, context) -- returns allowed, reason
```

The callback receives the normalized instance and the mutation context and returns `true` or `false, reason`. Guards must be synchronous (no `Wait`, no awaited queries). A guard that errors counts as a veto. Re-registering the same name replaces it.

```lua
Inventory.Guards.RegisterMoveGuard('my-resource:locked', function(instance, context)
    if LockedInstances[instance.id] then
        return false, 'That item is in use.'
    end
    return true
end)
```

## Events

Inventory emits these server-local events after commit. They are not network events. Each payload is one table.

| Event | Payload keys (plus common keys) |
| --- | --- |
| `Feather:Inventory:ItemCreated` | `instanceId, definitionId, inventoryId, destination` |
| `Feather:Inventory:ItemMoved` | `instanceId, definitionId, revision, fromInventoryId, toInventoryId, origin, destination` |
| `Feather:Inventory:ItemMetadataChanged` | `instanceId, definitionId, inventoryId, revision, origin, destination` |
| `Feather:Inventory:ItemDestroyed` | `instanceId, definitionId, inventoryId, origin` |
| `Feather:Inventory:DefinitionMigrated` | `sourceDefinitionId, targetDefinitionId` |
| `Feather:Inventory:TransactionCommitted` | `summary = { created, moved, destroyed }` |

Common keys: `operation, outcome, quantity, actorSource, actorCharacterId, resource, correlationId, reason, occurredAt`. `outcome` is always `committed`.

```lua
AddEventHandler('Feather:Inventory:ItemMoved', function(payload)
    print(payload.instanceId, payload.fromInventoryId, payload.toInventoryId)
end)
```

## Equipment

Generic persisted `character x slot -> instance` storage. You choose the slot names (`'sidearm'`, `'hat'`, ...). Equipped state survives reconnects and restarts, and destroying an item unequips it.

| Function | Returns |
| --- | --- |
| `GetEquippedForCharacter(characterId, slot?)` | `Ok(instanceId or nil)` for one slot, or `Ok({ [slot] = instanceId })` |
| `SetEquippedForCharacter(characterId, slot, instanceId?)` | `Ok({ slot, instanceId })`; `denied` if the character does not hold the instance; `nil` unequips |
| `SetEquipmentBatchForCharacter(characterId, changes)` | 1 to 16 changes `{ slot, expected, instanceId }` (`0` means empty), applied all or nothing |
| `Equipment.ClearEquippedInstance(instanceId)` | Unequip an instance from whatever slot holds it |
| `Equipment.IsInstanceEquipped(instanceId)` | `Ok(boolean)` |

The first three are available both at the top level of the `initiate` table and under `Equipment`. While native character ammunition is enabled (the default), the `weapon*` slots used by `feather-weapons` (`weapon`, `weapon_offhand`, `weapon_shoulder`, `weapon_back` and the melee slots) are refused with `denied`; pick your own slot names.

```lua
local set = Inventory.SetEquippedForCharacter(characterId, 'satchel', instanceId)
if not set.ok then print(set.error.code) end
```

## Private character collections

Trusted resources declared in `Config.TrustedCharacterCollections` (shipped for `bcc-stables` tack) can keep unique items in private per-character containers separate from carried capacity. The direct exports take a request table and authorize by the calling resource:

| Export | Purpose |
| --- | --- |
| `GetCharacterCollection({ characterId, collectionKey, adopt? })` | `Ok({ id, maxItems })`; `adopt` moves matching marked carried items into the collection |
| `GetCharacterCollectionItem({ characterId, collectionKey, instanceId })` | Normalized instance from that collection |
| `SetCharacterCollectionEquipment({ characterId, collectionKey, changes })` | Batch equipment for collection items |
| `RetireCharacterCollectionItemsOnce(request)` | Receipt-backed removal of exact items (surrender, not trading) |
| `TransferCharacterCollectionItemsOnce(request)` | Receipt-backed custody transfer to another character, preserving ids and metadata |
| `RegisterCollectionStorage`, `GetCollectionStorage`, `OpenCollectionStorage` | Storage containers attached to a collection item (for example a saddlebag) |

These exports have no client events, prices or payment logic; the calling resource authorizes the gameplay.

## Client ledger control

```lua
local Inventory = exports['feather-inventory']:initiate()

Inventory.Action.Open()                     -- the player's own ledger
Inventory.Action.Open(wagonUuid, 'storage') -- paired with another inventory
Inventory.Action.Close()
```

There is no client API for changing inventory contents.

## Hotbar

The hotbar gives each character persistent quick slots, by default `Shift+1` to `Shift+6`. Stackable items bind by definition; unique items bind to their exact instance. Players drag usable items onto slots while the ledger is open and right-click a slot to clear it. The server rechecks ownership on every use.

```lua
Config.Hotbar = {
    Enabled = true,
    Visibility = 'UserDefined', -- Temporary | Always | UserDefined
    DefaultVisibility = 'Temporary',
    DefaultOpacity = 90,        -- 50..100
    TemporaryDuration = 4000,
    Modifier = 'SHIFT',
    Slots = 6,
}
```

Client exports for presentation settings (plain return values, not envelopes):

| Export | Returns |
| --- | --- |
| `GetHotbarPolicy()` | `{ enabled, visibility, userCanChoose, preference, effectiveVisibility }` |
| `GetHotbarVisibility()` | `'Temporary'` or `'Always'` |
| `SetHotbarVisibility(value)` | `true` if saved; only when `Visibility = 'UserDefined'` |
| `GetHotbarOpacity()` | Integer `50` to `100` |
| `SetHotbarOpacity(value)` | `true` if saved; rounded to steps of 5 and clamped to `50`..`100` |

Changes fire the client event `Feather:Inventory:HotbarVisibilityChanged`.

```lua
local policy = exports['feather-inventory']:GetHotbarPolicy()
if policy.userCanChoose then
    exports['feather-inventory']:SetHotbarVisibility('Always')
end
```

## Shop checkout

Inventory owns the all-or-nothing shop checkout transaction used by `feather-shops`: it locks the immutable shop order, delivers `quantity * pack_size` items (or a basket of up to 20 lines, at most 100 delivered items), and stages the whole-order payment through `feather-economy`'s `StageShopCheckoutPayment` in the same database transaction. Weapon lines are prepared through `feather-weapons`.

`GetShopCheckoutContract()` is readable by any resource and returns a plain table `{ contractVersion, ready, atomicPaymentDelivery, recoveryFence, packageDelivery, maximumDeliveredItems, basketDelivery, maximumBasketLines }`. The other checkout exports refuse any caller except `feather-shops`. Build shops on top of `feather-shops` rather than calling them directly.

::: details Internal integration exports
These exports exist for coordination between Feather resources. Each checks the calling resource (or requires `DevMode` and console use) and refuses everyone else. They are not a supported third-party surface.

- **Weapons coordination** (caller must be `feather-weapons`): `GetNativeIssuanceContract`, `IssueNativeFirearmOnce`, `GetCharacterAmmunitionSnapshot`, `GetCharacterFirearmRuntimeSnapshot`, `ObserveCharacterAmmunition`, `MutateCharacterAmmunition`, `SynchronizeWeaponCatalog`, `CommitNative`, `ReadNative`, `CommitNativeEquipmentTransition`, `ReadNativeEquipmentTransition`, `CommitNativeAttachmentTransition`, `ReadNativeAttachmentMaterial`, `CommitNativeRepairTransition`, `ReadNativeRepairMaterial`, `CommitNativeEvidenceTransition`, `CommitNativeThrowableFunding`, `CommitNativeThrowableUnits`, `CommitNativeUtilityEquipment`, `ReadNativeUtilityEquipment`, `ReconcileNativeThrowablePickup`, `ReadNativeThrowableNativeBinding`, `ReadNativeThrowablePromptBinding`, `ReadNativeThrowablePromptPage`, `ReadNativeThrowableSpentUnit`, `ReadNativeAcceptanceAudit`, `PrepareRestartRecovery`, `ReadRestartRecovery`.
- **Shops checkout** (caller must be `feather-shops`): `GetShopCheckoutDefinition`, `ResolveShopCheckout`, `CheckoutShopOrder`.
- **Crafting stack exchange** (caller must be `bcc-craft`): `GetCharacterStackExchangeContract`, `ExchangeCharacterStacksOnce`, `InspectCharacterStackExchange`, `CloseCharacterStackExchange`.
- **Fixtures and smoke tests** (development only): `BeginNativeAmmoFixture`, `ObserveNativeAmmoFixture`, `ReleaseNativeAmmoFixture`, `TransferNativeAmmoFixture`, `InventoryDelegationFixture`, `StablesCareProofFixture`, `RunInstanceChangeGuardCFXSmokeTest`.
:::
