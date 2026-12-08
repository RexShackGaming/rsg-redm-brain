---
title: API Docs
description: Feather Framework API reference. Core's Contract 1 exports for accounts, sessions, RPC and events, plus Toolkit, Menu v2, Inventory and Economy.
---

# Feather API <Badge type="warning" text="alpha" />

Feather is a set of RedM resources. `feather-core` is the required kernel: it owns account identity, character sessions, migrations, RPC, events, providers and policy. Every other resource owns its own domain and data, and talks to the rest through Core.

These pages cover Core, the client helpers in Toolkit, and the resources you are most likely to build on.

## How the APIs work

Core and the resources built on its contract follow the same rules. Where a resource differs, its page says so.

**Named exports.** You call functions directly on the resource. Core and Toolkit have no `initiate()` object to fetch first.

```lua
local health = exports['feather-core']:GetHealth()
```

**One result shape.** Public functions return a result envelope instead of throwing. Expected failures come back as `ok = false` with a stable `code` you can branch on. Always check `result.ok` before reading `result.value`. The codes are listed on [Error Codes](/api/Error-Codes).

```lua
{ ok = true,  value = value, meta = optionalMeta }
{ ok = false, code = 'stable_code', message = 'Safe summary', details = optionalDetails }
```

::: info Inventory is the exception
`feather-inventory` nests its failures as `{ ok = false, error = { code, message, details } }` and still offers an `initiate()` table. See [Inventory](/api/Inventory).
:::

**Wait for readiness.** Start order does not prove that migrations and services are ready. Wait on `AwaitReady` before you use a resource.

```lua
local ready = exports['feather-core']:AwaitReady(30000)
if not ready.ok then return end
```

**Mutations belong on the server.** Anything that changes gameplay state runs server-side unless a page marks an export as client-side.

**The server decides who is asking.** RPC routes have versioned names such as `inventory.move.v1`, and Core fills in the account, character and session for each request. A client cannot supply them.

**Fail closed.** If a required capability or provider is missing, the call fails. It does not guess.

**You own what you create.** Blips, prompts, peds, menus, routes and subscriptions belong to the resource that created them, and are released when that resource stops.

Start with [Getting Started](/api/Initialize).

## Coming from the old Core API

Earlier versions exposed everything through `FeatherCore = exports['feather-core'].initiate()`. That object, its positional routes and the mutable `User` and `Character` objects have been removed. Here is where each part lives now:

| Old API | Now |
| --- | --- |
| `FeatherCore.RPC` | Core [RPC](/api/RPC): `RegisterContractRPC`, `CallRPC`, `CallRPCAsync` |
| `FeatherCore.Character` user and character objects | Core [Accounts](/api/User) and [Character Sessions](/api/Character), plus `feather-character` |
| `FeatherCore.Instance` | `feather-routing` [routing buckets](/api/Instances) |
| `FeatherCore.Blip`, `Object`, `Ped`, `Prompt`, `Render`, and `Feather.Keys` | [Toolkit](/api/Toolkit) |
| `FeatherCore.Locale` | Core [Locale](/api/Locale): `RegisterLocale`, `TranslateLocale` |
| `Feather.Notify` | Core `SendNotification`, presented by `feather-notify` ([Notifications](/api/Notifications)) |
| Feather Menu v1 | [Menu v2](/api/Menu). The [v1 docs](/api/Menu-v1) remain for standalone users. |
| `feather-progressbar` | Toolkit [`StartProgress`](/api/Progressbar) |
| `FeatherCore.Horse` | Domain-owned. Ownership records live in `feather-assets`. |
| `EventsAPI` game-event listener, `Print`, `Math`, DataView, `Files`, version checks, `Discord` webhooks | Removed with no Core replacement. `feather-versioner` reports releases for operators, and `feather-audit` records cross-resource audit facts. |

## Resources

The recipe installs and starts all of these in the right order. Each is a repository in the [FeatherFramework organization](https://github.com/FeatherFramework).

| Resource | What it owns |
| --- | --- |
| [`feather-core`](/api/Initialize) | Accounts, character sessions, migrations, RPC, events, providers, policy, guards, notification dispatch, locale |
| [`feather-mysql`](/api/Database) | Database access: pooled queries and transactions |
| [`feather-toolkit`](/api/Toolkit) | Client helpers: models, blips, objects, peds, prompts, keys, text, clipboard, progress |
| [`feather-menu-v2`](/api/Menu) | NUI menus built from client Lua |
| [`feather-routing`](/api/Instances) | Routing buckets |
| [`feather-inventory`](/api/Inventory) | Items, metadata, equipment, hotbar, ammunition |
| [`feather-economy`](/api/Economy) | Currencies, wallets, bank accounts, treasuries and the payment journal |
| [`feather-character`](/api/Character) | Character creation, selection, appearance, spawn, logout and deletion |
| [`feather-notify`](/api/Notifications) | Default notification presentation |
| `feather-medical` | Death persistence, hospital respawn and revival |
| `feather-weapons` | Weapon equipment, ammunition, condition, repair and attachments |
| `feather-organizations` | Business identities, lifecycle and interests |
| `feather-authority` | Account capabilities, staff roles, assignments and policy |
| `feather-access` | Durable delegation of access to items, assets and property |
| `feather-jobs` | Job definitions, grades, assignments and duty state |
| `feather-assets` | Horses, wagons and boats, and who owns them |
| `feather-property` | Houses, rooms and premises, with owners and tenants |
| `feather-contracts` | Payable obligations settled through Economy |
| `feather-shops` | Catalogs, quotes, purchases and reconciliation |
| `feather-audit` | Cross-resource audit, investigation and alerts |
| [`feather-admin`](/api/Admin) | In-game admin menu, moderation, reports and cases |
| `feather-chat` | Chat |
| [`feather-hud`](/api/HUD) | Player HUD |
| `feather-weather` | Clock, regional weather, wind and seasons |
| [`feather-world`](/api/World) | World population and map compatibility |
| [`feather-pvp`](/api/PVP) | Client PVP state |
| [`feather-settings`](/api/Settings) | Player settings menu |
| `feather-loadscreen` | Loading screen |
| [`feather-versioner`](/api/Versioner) | Optional GitHub release notifications for operators |

In development but not yet in the recipe: `feather-doors`, `feather-justice` (legal records) and `feather-licenses` (licences and permits).

<OpenSourceCta />
