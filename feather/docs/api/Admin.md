---
title: "Admin"
description: "feather-admin for RedM: install order, first Owner bootstrap, Authority-based staff roles, config.lua settings, console commands and the ban gate export."
---

# Admin <Badge type="info" text="Server" /> <Badge type="info" text="Client" />

`feather-admin` is the in-game staff menu for Feather servers: moderation, player reports, staff cases, player notes, staff roles, inventory and weapon administration, announcements, audit viewing, player management and developer tools. This page covers version `0.15.8`.

Admin is an operator tool, not a gameplay API. Staff access comes from character-scoped `feather-authority` role assignments, and every request is checked again on the server. The menu is built with [Menu v2](/api/Menu).

## Installation

Admin needs these resources installed and started before it:

```cfg
ensure feather-mysql
ensure feather-core
ensure feather-organizations
ensure feather-authority
ensure feather-toolkit
ensure feather-menu-v2
ensure feather-character
ensure feather-inventory
ensure feather-chat
ensure feather-weapons
ensure feather-admin
```

The manifest declares `feather-mysql`, `feather-core`, `feather-authority`, `feather-toolkit`, `feather-inventory`, `feather-chat` and `feather-menu-v2` as hard dependencies. Admin waits for `feather-mysql` and creates its own tables. Server code uses the shared `@feather-mysql/lib/DB.lua` include (see [Database](/api/Database)).

Optional integrations are used only when their resource is running:

| Resource | Used for |
| --- | --- |
| `feather-audit` | Admin's central audit store and the Framework Audit viewer. |
| `feather-economy` | Audited cash and gold additions and removals. |
| `feather-weather` | The Weather and seasons page. |
| `feather-medical` | Revives. If Medical is installed but stopped or unhealthy, revives are blocked instead of falling back. |

Missing optional resources hide or disable their pages without blocking the rest of Admin.

## First Owner

On a clean database, connect the first owner's character and run this once from the server console:

```text
AdminBootstrapOwner <serverId> <requestId>
```

```text
AdminBootstrapOwner 1 initial-owner-001
```

`requestId` must be unique and stable (letters, digits, `.`, `_`, `:`, `-`, up to 128 characters). Reuse the same ID only to retry the same operation. The assignment belongs to the loaded character, not every character on the account.

`AdminBootstrapAdministrator <serverId> <requestId>` assigns Administrator the same way. It refuses a character that already holds Owner.

Then verify the setup:

| Command | Where | Expect |
| --- | --- | --- |
| `AdminIdentitySmokeTest <serverId>` | Server console | 7 checks pass. |
| `AdminToolkitContractSmokeTest` | Client F8 | 4 checks pass. |

After that, manage staff roles from the menu instead of the console.

## Roles and permissions

Admin provisions three Authority roles: Moderator, Administrator and Owner. Capabilities, not role labels, authorize actions.

| File | Purpose |
| --- | --- |
| `configs/permissions.lua` | Minimum role for each action, for example `['moderation.ban'] = 'administrator'`. Keep `menu.open` assigned to every role that should open the menu. |
| `configs/hierarchy.lua` | Staff hierarchy, exemptions and allowed self-actions. |

Buttons a staff member cannot use are hidden, but hiding is not authorization: the server checks every request. Role changes on your own account or on equal- or higher-ranked accounts are blocked, and no assignment can exceed the acting character's precedence. Hierarchy compares the acting character with the highest staff assignment held by any active character on the target account.

If someone cannot open the menu, check that their currently selected character has an Authority assignment whose role grants `staff.admin.menu.open`.

## Configuration

Most settings live in `configs/config.lua`.

| Key | Default | Purpose |
| --- | --- | --- |
| `controls.enabled` | `true` | Open the menu with a key. |
| `controls.openMenu` | `'PGDN'` | Key that opens the menu. |
| `commands.enabled` | `true` | Open the menu with a chat command. |
| `commands.openMenu` | `'adminMenu'` | Command name, used as `/adminMenu`. |
| `serverOverview.resources` | five Feather resources | Resources shown on Server Overview. |
| `announcements` | | Title and message length, cooldown and display duration. |
| `reports` | | `/report` command name, cooldown, open-report limit, categories and page size. |
| `cases` | | Case priorities, page size and text limits. |
| `walletFunding` | `maxBaseUnits = 1000000` | Allowed currencies (dollars and gold) and the per-action limit in integer base units. |
| `inventory.maxGrantQuantity` | `100` | Largest quantity in one item grant. |
| `weapons.maxAmmoGrantQuantity` | `500` | Largest ammunition grant in one action. |
| `weapons.issuedCondition` | `100` | Starting condition of admin-issued weapons. |
| `moderation.*` | `maxBanMinutes = 525600` | Search limits, reason length, longest temporary ban, ban message, Chat mute durations and scopes. |
| `pedChanger.categories` | | Human and animal models staff can switch to. Only listed models can be used. |
| `chatConversations` | `autoArchiveClosedDays = 0` (off) | Manual and scheduled archiving of closed staff conversations. |

The server-only `configs/audit.lua` sets `Config.audit.sourceInstance` (must match feather-audit's `SourceInstance`), `batchSize` and `pollMilliseconds`.

Admin's Discord webhook delivery is retired. Admin queues every action in a durable outbox and delivers it to feather-audit, retrying while Audit is down.

## Player and staff commands

| Command | Who | Purpose |
| --- | --- | --- |
| `/adminMenu` | Staff | Opens the menu (also **Page Down** by default). |
| `/report <category> <message>` | Players | Files a report that staff can claim, investigate and close. |

## Console commands

Run these from the server console.

| Command | Purpose |
| --- | --- |
| `AdminBootstrapOwner <serverId> <requestId>` | Assign Owner to a loaded character. |
| `AdminBootstrapAdministrator <serverId> <requestId>` | Assign Administrator to a loaded character. |
| `AdminWeaponInspect <serverId>` | Read-only view of a player's equipped weapon slots. |
| `AdminWeaponReconcile <serverId>` | Restore the authoritative primary and offhand weapon assignments. |
| `AdminChatDiagnostics <staffServerId>` | Aggregate mute, ignore, audit and provider health, without message bodies. |
| `AdminAuditOutboxStatus` | Pending, leased, delivered and quarantined audit outbox counts. |
| `AdminAuditPublish` | Request an audit publish pass. |

Admin also ships contract and persistence smoke tests (`AdminModerationContractSmokeTest`, `AdminReportsPersistenceSmokeTest`, `AdminCasesContractSmokeTest` and others). Run them on a staging server after upgrades.

## Server exports

### checkConnectionBan

```lua
exports['feather-admin']:checkConnectionBan(source, playerName)
```

Checks whether a connecting player's account or license has an active ban. Returns `nil` to allow the player, or the rejection text (configured ban message, reason and expiry).

Admin already registers this export as the Core connection gate `feather-admin:moderation` (priority `50`, fail closed), so you do not need to call it yourself. See [RegisterConnectionGate](/api/User#registerconnectiongate) for how gates run.

`CanMedicalRevive(actor, target)` is also exported, but it answers only calls from `feather-medical` and returns `false` for every other caller.

The `feather-admin:*` network events and RPC routes are internal transport for the menu. Do not call them from other resources.

## Production notes

- Keep role grants least-privileged. Owner should be rare.
- Make inventory, weapon and role changes through Admin so they go through Inventory and Authority, instead of editing those tables.
- After manifest changes, run `refresh` before restarting Admin.
