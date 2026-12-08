---
description: "Feather Economy API: UUID accounts, integer minor-unit balances, balanced journal transfers, idempotent receipts, currency supply and payment reversals."
---

# Economy <Badge type="info" text="Server" />

`feather-economy` is the framework's monetary ledger. It owns currencies, accounts, balances, an immutable balanced journal and a transactional outbox. Gameplay resources own prices, menus and fulfillment; they call Economy's server exports and never store or change balances themselves. This page covers version 0.6.0 (contract 1).

## Install

Requirements: MySQL 8.0 or MariaDB 10.6 or later, `feather-mysql`, `feather-core`, and a Core policy provider (for example `feather-admin`) if any resource must create or destroy currency.

```cfg
ensure feather-mysql
ensure feather-core
ensure feather-economy
```

On first start Economy creates its `economy_*` tables and applies migrations `001` to `007`; later starts apply only missing migrations. Migrations are checksummed: an edited applied migration stops startup with `migration_checksum_mismatch`, and a failing migration leaves nothing applied and marks Economy `failed`. Back up all `economy_*` tables together in one snapshot.

Keep `Config.DevMode = false` and `Config.Authorization.enabled = true` in production. Check startup from the console:

```text
EconomyHealthReport
EconomyFoundationSmokeTest
EconomyReleaseContractSmokeTest
```

Expect `state=ready` and every test to report `done N/N passed`.

## Model

**Accounts.** Every account has a UUID `accountId`, an owner (`ownerType` of `character`, `organization` or `system`, plus a UUID `ownerId`), one currency and an `accountType`:

| `accountType` | Owner | Purpose |
| --- | --- | --- |
| `wallet` | character | Cash carried by a character, one per currency |
| `bank` | character | Bank accounts, one per currency per `accountRef` |
| `treasury` | organization | Business funds, one per currency |
| `system_source` | system | Where issued currency comes from |
| `system_sink` | system | Where destroyed currency and purchases paid to "the world" go |

**Amounts.** Amounts and balances are integers in the currency's smallest unit. The default `dollars` and `gold` currencies have precision `2`, so `2500` means 25.00. Fractional amounts are rejected.

**Journal.** Every posting is one transaction with two entries, a debit and a matching credit, so the journal always balances. Committed transactions are never edited; a refund is a new reversal transaction.

**Idempotency.** Every mutation takes an `idempotencyKey`. The first request binds the key (per calling resource and operation) to its payload. Repeating the exact request returns the original result with `replayed = true`; changing the payload under the same key fails with `idempotency_conflict`. Retry a timeout with the same key, never a new one.

**Supply.** Only `Issue` creates currency and only `Destroy` removes it. Both need an access group and an explicit Core policy allow. Transfers never change total supply.

**Authorization.** Exports are server-only. Cfx supplies the calling resource name, which is checked against `Config.Access`. A resource cannot grant itself access.

## Result envelope

Economy uses Core's flat envelope:

```lua
{ ok = true, value = value, meta = optionalTable }
{ ok = false, code = 'stable_code', message = 'Safe summary', details = optionalTable }
```

Common codes: `invalid_input`, `authorization_denied`, `not_ready`, `account_not_found`, `account_closed`, `currency_mismatch`, `insufficient_funds`, `transaction_conflict`, `idempotency_conflict`, `internal_error`.

## Access groups

Resources are listed by name under `Config.Access` in `config.lua`. Add a consumer only to the groups it uses, then restart `feather-economy`.

| Group | Allows |
| --- | --- |
| `trustedReaders` | `GetAccount`, `FindAccountsByOwner`, `GetSystemAccount`, `GetTransaction`, `ListAccountEntries` (within history rules) |
| `trustedProvisioners` | `EnsureCharacterWallets` |
| `trustedTreasuryProvisioners` | `EnsureOrganizationTreasuries` |
| `trustedBankProvisioners` | `EnsureCharacterBankAccounts` |
| `trustedTransactors` | `Transfer` |
| `trustedBankTransactors` | Registering reasons with bank shapes; also needs `trustedTransactors` |
| `trustedTreasuryOperators` | `EnsureOperatedTreasury` and treasury shapes; also needs `trustedTransactors` |
| `trustedSettlers` | Settling obligations under `Config.Settlement` |
| `privilegedHistoryReaders` | History and transactions of any account |
| `trustedReversers` | `ReversePayment` |
| `trustedSuppliers` | `Issue` and `Destroy`, still subject to the Core policy |

A HUD needs `trustedReaders`. A shop typically needs readers, provisioners, transactors and reversers, but not suppliers.

## AwaitReady

```lua
exports['feather-economy']:AwaitReady(timeoutMs)
```

| Parameter | Type | Description |
| --- | --- | --- |
| `timeoutMs` | number? | `0` to `60000`. Defaults to `10000`. |

Returns `Ok(health)` once ready. Fails with `not_ready` (startup failed, health in `details.health`), `timeout`, or `invalid_input`.

```lua
CreateThread(function()
    local ready = exports['feather-economy']:AwaitReady(30000)
    if not ready.ok then
        print('Economy unavailable:', ready.code, ready.message)
        return
    end
end)
```

## GetHealth

```lua
exports['feather-economy']:GetHealth()
```

Returns `Ok({ state, phase, contract, version, startedAt, readyAt, failure, checks })`. `state` moves through `booting`, `waiting`, `migrating`, `starting` to `ready`, or ends in `failed`. No access group needed.

## GetCapabilities

```lua
exports['feather-economy']:GetCapabilities()
```

Returns `Ok({ resource, contract, version, state, features })`. `contract` is `1`. `features` is a table of integer flags such as `transfers`, `idempotency`, `accountHistory`, `transactionRead`, `bankAccounts`, `operatedTreasuries`, `scopedPaymentReversals`, `scopedIssue` and `supplyOperations`. No access group needed.

```lua
local caps = exports['feather-economy']:GetCapabilities()
if not caps.ok or caps.value.contract ~= 1 or caps.value.features.transactionRead ~= 1 then
    error('feather-economy contract 1 with transactionRead is required')
end
```

## GetCurrency

```lua
exports['feather-economy']:GetCurrency(code)
```

| Parameter | Type | Description |
| --- | --- | --- |
| `code` | string | Currency code, for example `'dollars'` |

Returns `Ok({ code, label, precision, enabled, revision, createdAt, updatedAt })`, or `currency_not_found`. No access group needed.

```lua
local dollars = exports['feather-economy']:GetCurrency('dollars')
if dollars.ok then
    local amount = 2500
    print(('%.2f %s'):format(amount / 10 ^ dollars.value.precision, dollars.value.label))
end
```

## ListCurrencies

```lua
exports['feather-economy']:ListCurrencies()
```

Returns `Ok(currency[])` sorted by code, in the same shape as `GetCurrency`. Currencies are defined in `Config.Currencies`; a persisted currency's precision cannot change.

## GetAccount

Group: `trustedReaders`.

```lua
exports['feather-economy']:GetAccount({ accountId = accountId })
```

Returns `Ok(account)` or `account_not_found`. Account fields:

| Field | Description |
| --- | --- |
| `accountId` | UUID |
| `ownerType`, `ownerId` | `character`, `organization` or `system`, and the owner's UUID |
| `accountType` | `wallet`, `bank`, `treasury`, `system_source` or `system_sink` |
| `accountRef` | Bank account reference, or `nil` |
| `currency` | Currency code |
| `status` | `open` or closed |
| `label` | Display label |
| `balance` | Posted balance in minor units |
| `revision`, `balanceRevision` | Account and balance revisions |
| `createdAt`, `closedAt`, `updatedAt` | Timestamps |
| `operatorResource` | Resource bound to an operated treasury, or `nil` |

```lua
local account = exports['feather-economy']:GetAccount({ accountId = walletId })
if account.ok then
    print(account.value.currency, account.value.balance)
end
```

## FindAccountsByOwner

Group: `trustedReaders`.

```lua
exports['feather-economy']:FindAccountsByOwner({ ownerType = 'character', ownerId = characterId })
```

| Field | Type | Description |
| --- | --- | --- |
| `ownerType` | string | `character`, `organization` or `system` |
| `ownerId` | string | Owner UUID |

Returns `Ok(account[])`, ordered by currency, account type and reference, capped at `Config.Limits.maximumPageSize`.

```lua
local accounts = exports['feather-economy']:FindAccountsByOwner({
    ownerType = 'character', ownerId = characterId,
})
if accounts.ok then
    for _, account in ipairs(accounts.value) do
        if account.accountType == 'wallet' and account.currency == 'dollars' then
            print('cash', account.balance)
        end
    end
end
```

## GetSystemAccount

Group: `trustedReaders`.

```lua
exports['feather-economy']:GetSystemAccount({ currency = 'dollars', accountType = 'system_sink' })
```

| Field | Type | Description |
| --- | --- | --- |
| `currency` | string | Currency code |
| `accountType` | string | `system_source` or `system_sink` |

Returns `Ok(account)` or `account_not_found`. Purchases paid to the world (an NPC store, a fee) transfer from the buyer's wallet into the `system_sink`.

## EnsureCharacterWallets

Group: `trustedProvisioners`. Creates any missing zero-balance wallets, one per currency, and returns all of them. Safe to call repeatedly. `feather-character` provisions wallets when a character is first activated.

```lua
exports['feather-economy']:EnsureCharacterWallets({ characterId = characterId })
```

Returns `Ok(account[])` sorted by currency.

```lua
local wallets = exports['feather-economy']:EnsureCharacterWallets({ characterId = characterId })
local dollarsWallet
if wallets.ok then
    for _, account in ipairs(wallets.value) do
        if account.currency == 'dollars' then dollarsWallet = account.accountId end
    end
end
```

## EnsureCharacterBankAccounts

Group: `trustedBankProvisioners`. One bank account per currency for each `accountRef`, so a character can hold several (for example one per branch).

```lua
exports['feather-economy']:EnsureCharacterBankAccounts({ characterId = characterId, accountRef = 'valentine' })
```

| Field | Type | Description |
| --- | --- | --- |
| `characterId` | string | Character UUID |
| `accountRef` | string | 1 to 64 characters of letters, digits and `._:-` |

Returns `Ok(account[])`. Only these two fields are accepted.

## EnsureOrganizationTreasuries

Group: `trustedTreasuryProvisioners`. Verifies an active organization through `feather-organizations` at call time and creates one zero-balance treasury per currency.

```lua
exports['feather-economy']:EnsureOrganizationTreasuries({ organizationId = organizationId })
```

Returns `Ok(account[])`. Fails with `dependency_unavailable` if the organization cannot be verified, or `organization_inactive`. Provisioning grants no spending rights: without an operator binding, a treasury only receives `shop.purchase` transfers and pays out through payment reversals.

## EnsureOperatedTreasury

Group: `trustedTreasuryOperators`. Binds an active organization's treasuries to the calling resource, permanently, and returns them. Only the bound resource may then move those treasuries, using reason codes it registered.

```lua
exports['feather-economy']:EnsureOperatedTreasury({ organizationId = organizationId })
```

Returns `Ok(account[])`, or `operator_conflict` if another resource already operates that organization.

## Transfer

Group: `trustedTransactors`. Moves funds between two accounts of the same currency in one database transaction.

```lua
exports['feather-economy']:Transfer(request, context)
```

| Field | Type | Description |
| --- | --- | --- |
| `fromAccountId` | string | Source account UUID |
| `toAccountId` | string | Destination account UUID, different from the source |
| `currency` | string | Currency code of both accounts |
| `amount` | integer | Minor units, `1` to `Config.Limits.maximumTransferAmount` |
| `reasonCode` | string | Why money moved, for example `shop.purchase` (up to 64 characters) |
| `referenceType` | string? | Your domain object type, up to 48 characters |
| `referenceId` | string? | Your domain object id, up to 128 characters |
| `idempotencyKey` | string | Up to 128 characters of letters, digits and `._:-` |

| Context field | Description |
| --- | --- |
| `actorCharacterId` | Character performing the action |
| `actorSource` | Player server id, if any |
| `actorAccountId` | Acting account, if any |
| `correlationId` | Your trace id, up to 128 characters |

The context is recorded in the journal. The caller is always the invoking resource; it cannot be overridden.

Returns `Ok({ transactionId, currency, amount, fromAccountId, toAccountId, fromBalance, toBalance, operation, reasonCode, referenceType, referenceId, sourceResource, correlationId, replayed })`.

Without registered operator reasons, a transfer must be one of:

- wallet to wallet
- wallet to the `system_sink`
- wallet to an organization treasury with `reasonCode = 'shop.purchase'`, `referenceType = 'shop_order'` and a UUID `referenceId`

Other movements need [operated reasons](#registeroperatedreasons) or the settlement rules (`trustedSettlers` with `Config.Settlement`, by default `contracts.settlement` / `contract_obligation`).

| Error code | Meaning |
| --- | --- |
| `insufficient_funds` | `details = { available, required }` |
| `account_closed`, `account_not_found`, `currency_mismatch` | Account problems |
| `authorization_denied` | Caller not trusted, or account types not allowed for this movement |
| `transaction_conflict` | The destination would exceed `Config.Limits.maximumBalance` |
| `idempotency_conflict` | Key reused with a different payload |

```lua
local paid = exports['feather-economy']:Transfer({
    fromAccountId = buyerWalletId,
    toAccountId = sinkAccountId,
    currency = 'dollars',
    amount = 2500,
    reasonCode = 'general_store.purchase',
    referenceType = 'store_order',
    referenceId = orderId,
    idempotencyKey = 'store-order:' .. orderId,
}, { actorCharacterId = buyerCharacterId, actorSource = source, correlationId = orderId })

if not paid.ok then
    if paid.code == 'insufficient_funds' then
        print('needs', paid.details.required, 'has', paid.details.available)
    end
    return
end
print('posted', paid.value.transactionId, 'replayed:', paid.value.replayed)
```

::: warning
If a call times out or the outcome is unknown, retry with the same `idempotencyKey` and payload. A new key can charge the player twice.
:::

## Issue

Groups: `trustedSuppliers`, plus a Core policy allow for `economy.currency.issue` with the caller as `subject.resource`. Moves value from the currency's `system_source` into an account.

```lua
exports['feather-economy']:Issue(request, context)
```

| Field | Type | Description |
| --- | --- | --- |
| `accountId` | string | Destination wallet UUID (bank accounts and treasuries only through operator supply shapes) |
| `currency` | string | Currency code |
| `amount` | integer | Minor units |
| `reasonCode` | string | Reason for the new currency |
| `referenceType`, `referenceId` | string? | Optional domain reference |
| `idempotencyKey` | string | Stable key |

Returns the same value shape as `Transfer`, with `operation = 'issue'`. Without trusted-supplier status, a resource may still issue into a character wallet with the exact reason codes listed for it in `Config.IssueReasons` (scoped issue), and operators may issue with reasons listed in `Config.OperatorSupply`. The Core policy check applies in every case. A missing provider, a denial, an invalid decision or an error all return `authorization_denied` with `details.policyCode`.

```lua
local paid = exports['feather-economy']:Issue({
    accountId = sellerWalletId,
    currency = 'dollars',
    amount = 1500,
    reasonCode = 'stables.horse_sale',
    referenceType = 'stables_order',
    referenceId = saleId,
    idempotencyKey = 'horse-sale:' .. saleId,
}, { actorCharacterId = sellerCharacterId, correlationId = saleId })
```

## Destroy

Groups: `trustedSuppliers`, plus a Core policy allow for `economy.currency.destroy`. Takes the same request as `Issue` and moves value from the account into the `system_sink`. Only wallets can be destroyed from.

## CheckIssue

Read-only preflight for a payout. Applies the same reason scope and Core supply authorization as `Issue`, then checks that `accountId` is an open wallet in that currency owned by `context.actorCharacterId`, and that the system source is open. Posts nothing.

```lua
exports['feather-economy']:CheckIssue(request, context)
```

Takes `accountId`, `currency`, `amount` and `reasonCode`. Returns `Ok({ allowed = true, sourceAccountId })`, or `authorization_denied` / `account_unavailable`. A later `Issue` still authorizes independently, so recheck at confirmation.

## ReversePayment

Group: `trustedReversers`. Reverses one of the caller's own committed payments in full, back to the buyer's wallet.

```lua
exports['feather-economy']:ReversePayment({ transactionId = originalTransactionId }, context)
```

| Field | Type | Description |
| --- | --- | --- |
| `transactionId` | string | UUID of the original payment |

No amount, account or key can be supplied. The original journal entries provide them, and the deterministic key `reversal:<transactionId>` allows exactly one reversal, also after a restart. Payments eligible for reversal are `shop.purchase` / `shop_order` for existing shop callers, or the scopes configured for the caller in `Config.ReversiblePayments`. Others fail with `reversal_not_allowed`. Closed accounts, insufficient funds in the account that received the original payment, and wallet balance limits fail without posting.

```lua
local refund = exports['feather-economy']:ReversePayment({
    transactionId = savedPaymentTransactionId,
}, { actorCharacterId = buyerCharacterId, correlationId = operationId })
```

::: warning
Durably record that delivery is cancelled before calling. Economy does not know whether goods were delivered. If the outcome is unknown, keep the operation and retry it; the deterministic key prevents a second refund.
:::

## ListAccountEntries

Group: `trustedReaders`. Account history, newest first.

```lua
exports['feather-economy']:ListAccountEntries({ accountId = accountId, limit = 25 })
```

| Field | Type | Description |
| --- | --- | --- |
| `accountId` | string | Account UUID |
| `limit` | integer? | `1` to `Config.Limits.maximumPageSize` (default 100); defaults to the maximum |
| `offset` | integer? | `0` to `100000` |
| `before` | integer? | Continue after this entry `sequence`; cannot be combined with `offset` |

Each entry has `entryId`, `sequence`, `transactionId`, `operation`, `currency`, signed `amount`, `resultingBalance`, `reasonCode`, `referenceType`, `referenceId`, `sourceResource`, `counterpartyAccountId` and `postedAt`. When a page is full, `meta.nextBefore` holds the cursor for the next page. Unlike `offset`, the `before` cursor stays stable while new entries are posted.

History is private. `privilegedHistoryReaders` read any account. Other readers see only accounts they serve: bank transactors read character bank accounts, and a treasury operator reads the treasury bound to it. Unknown and foreign accounts return the same `authorization_denied`.

```lua
local page = exports['feather-economy']:ListAccountEntries({ accountId = bankAccountId, limit = 20 })
if page.ok then
    for _, entry in ipairs(page.value) do
        print(entry.postedAt, entry.reasonCode, entry.amount, entry.resultingBalance)
    end
    local nextCursor = page.meta and page.meta.nextBefore
end
```

## GetTransaction

Group: `trustedReaders`. One journal transaction, for reconciliation.

```lua
exports['feather-economy']:GetTransaction({ transactionId = transactionId })
```

Returns `Ok({ transactionId, operation, status, currency, amount, reasonCode, referenceType, referenceId, sourceResource, correlationId, createdAt, postedAt, entries })`, where `amount` is the total moved and `entries` is a list of `{ accountId, amount }`. A caller reads only transactions it posted, unless it is a privileged history reader. Unknown and foreign transactions both return `transaction_not_found`.

## RegisterOperatedReasons

Groups: `trustedBankTransactors` or `trustedTreasuryOperators`. Banks and businesses need movements beyond the default transfer rules. An operator registers its own reason codes on every start and maps each to one or more movement shapes.

```lua
exports['feather-economy']:RegisterOperatedReasons({ reasons = {
    ['bank.deposit'] = 'actor_wallet_to_bank',
    ['bank.withdraw'] = 'bank_to_actor_wallet',
    ['bank.fee'] = 'bank_to_sink',
    ['bank.loan.payout'] = { 'operated_to_wallet', 'operated_to_bank' },
} })
```

Returns `Ok({ registered = count })`.

| Shape | Movement | Group |
| --- | --- | --- |
| `actor_wallet_to_bank`, `bank_to_actor_wallet` | Acting character's wallet to or from a bank account | bank transactors |
| `bank_to_bank`, `bank_to_sink` | Between bank accounts; bank to the system sink | bank transactors |
| `actor_wallet_to_operated`, `operated_to_actor_wallet` | Acting character's wallet to or from the caller's treasury | treasury operators |
| `operated_to_wallet`, `operated_to_sink` | Caller's treasury to any wallet, or to the sink | treasury operators |
| `bank_to_operated`, `operated_to_bank` | Bank account to or from the caller's treasury | bank transactors and treasury operators |
| `issue_to_bank`, `issue_to_operated` | Create currency into a bank account or the caller's treasury | Needs `Config.OperatorSupply` and the Core issue policy |

Rules:

- Codes have the form `prefix.name` and are lowercase. Codes starting with `shop.` or `economy.`, and the settlement reason, are reserved.
- A code belongs to one resource at a time (`reason_conflict` otherwise) and is released when that resource stops.
- Re-registering replaces the caller's codes. A rejected registration keeps the earlier ones.
- The "acting character" is `context.actorCharacterId`. Without an actor, only a movement between one character's own accounts qualifies.
- Every treasury shape requires the treasury to be bound to the caller through `EnsureOperatedTreasury`.

## Events

Economy publishes two Core events through its outbox. Subscribe with `feather-core` after Economy is ready:

| Event | Payload |
| --- | --- |
| `economy.ready.v1` | `{ contract, version, currencies }` |
| `economy.transaction.posted.v1` | The committed posting, in the same shape as the `Transfer` result value |

Posted events are written in the same database transaction as the balances and delivered afterwards, retrying until Core accepts them.

```lua
exports['feather-core']:SubscribeEvent('economy.transaction.posted.v1', function(payload)
    print(payload.transactionId, payload.reasonCode, payload.amount, payload.toAccountId)
end)
```

::: info
`exports['feather-economy']:initiate()` also exists. It returns only `GetCapabilities`, `GetHealth`, `AwaitReady` and `Currencies.Get` / `Currencies.List`. The named exports above are the documented surface.
:::

::: details Internal integration exports
`StageShopCheckoutPayment(query, orderId)` stages the whole-order shop payment inside `feather-inventory`'s checkout transaction. It refuses any caller except `feather-inventory`, takes only a bound query callback and a canonical shop order UUID, and never accepts prices or accounts from the caller. It is not a third-party surface.
:::
