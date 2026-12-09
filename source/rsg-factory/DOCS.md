# rsg-factory — Documentation

## Contents
1. [Architecture](#architecture)
2. [Data formats](#data-formats)
3. [Callbacks and events](#callbacks-and-events)
4. [Exports](#exports)
5. [Persistence](#persistence)
6. [Security model](#security-model)
7. [Database schema](#database-schema)
8. [Server owner how-tos](#server-owner-how-tos)
9. [Troubleshooting](#troubleshooting)

## Architecture
| File | Purpose |
|---|---|
| `fxmanifest.lua` | Resource manifest; depends on `rsg-core`, `rsg-inventory`, `rsg-target`, `oxmysql` |
| `shared/config.lua` | All settings (see README) |
| `server/server.lua` | Database build, factory cache, `/createfactory`, all callbacks and validation |
| `server/sv_society.lua` | rsg-society integration: job + society per factory, owner/worker grades, earnings account |
| `client/client.lua` | NPC spawning, `rsg-target` options, NUI bridge, push-to-talk whitelist |
| `html/index.html`, `style.css`, `script.js` | NUI (house "leather & gold" style, custom HTML dropdowns) |
| `locales/*.json` | 13 languages, loaded by rsg-core (`@rsg-core/shared/locale.lua`) |
| `install.sql` | Manual schema (identical to the auto-build) |
| `example_factory.lua` | Reference example (chained cigarette factory); not loaded |

Client: NPCs are only respawned when a factory's position, heading or model changed, so an admin saving one factory doesn't make every NPC blink.

Flow: admin runs `/createfactory` → server inserts the row using the admin's server-side position → all clients get the new list → editor opens. Players use the NPC → server returns the factory, its lines and the player's queue → NUI sends `start` / `collect` → the server validates and applies.

## Data formats

NUI window: the panel is `min(880px, 94vw)` wide (`.wide` for the admin editor, `min(1040px, 96vw)`) and as tall as its content up to 88vh. The header is a drag handle (pointer events, position kept in `--dx/--dy` and clamped so the header stays on screen); double-click it to recentre. The position is kept between openings until the UI is reloaded.

Item pictures: the server sends each item with an `image` file name (rsg-core's `image`, else `<item>.png`); the NUI loads it from `Config.ImagePath`. Missing images fall back to the item's first letter.

Production line (a factory holds up to `Config.MaxRecipes`):
```lua
{
    label   = 'Planks',                                   -- 1-48 chars
    time    = 30,                                         -- seconds per batch
    job     = nil,                                        -- optional job name
    next    = nil,                                        -- optional index of the line to run after this one (chain)
    inputs  = { { item = 'resource_wood', amount = 4 } }, -- distinct items, up to MaxItemsPerRecipe
    outputs = { { item = 'plank', amount = 2 } },
    fuel    = 1,                                          -- fuel units burned per batch (0..MaxUtilityPerBatch)
    water   = 1,                                          -- water units burned per batch
}
```
Every `item` must exist in `RSGCore.Shared.Items`. Production time for a run is `time * batches`; inputs and outputs are multiplied by `batches`.

### Chained lines
Setting `next` on a line links it to another line of the same factory. The whole run is planned on the server when the player presses *Produce* (`buildPlan`):
- Stage 1 runs the chosen batches. Each later stage runs `floor(available / needed)` batches, limited by the items the previous stage made (minimum 1, otherwise the start is refused).
- Inputs a later stage needs that the previous stage does not produce are taken from the player at the start, together with stage 1's inputs.
- Surplus and by-products are added to the final products. The player collects only the final result.
- Rules checked on save: `next` exists and is not the line itself, the line outputs at least one item the next line uses, no loops, chain length ≤ `Config.MaxChainLength`. Job locks of every stage are checked at the start.

### Ownership, fuel and water
A factory row holds `owner` (citizenid, `NULL` = for sale), `owner_name`, `price`, `fuel` and `water` (current stock in units).
- **Buying:** `buyFactory` takes `price` in cash (`RemoveMoney('cash', ...)`), sets the owner and refuses when the factory is owned or the player already owns `Config.MaxFactoriesPerPlayer`.
- **Stocking:** `addSupply(factoryId, key, amount)` is owner-only. `key` must be one of `Config.Supplies`; the item is removed from the owner and `amount * units` is added to the `fuel` or `water` stock, capped at `MaxFuel` / `MaxWater`. If `returnItem` is configured it is handed back per item used.
- **Spending:** `startProduction` refuses unowned factories. `buildPlan` totals `fuel` and `water` for the whole run (each stage's cost times the batches that stage runs). The stock is checked and deducted in the same step, after the player's inputs are verified, and given back if removing the inputs fails.
- Anyone can run a line at an owned factory; the owner's stock pays for it. Production does not need the owner online.

### Owner features (v3.0.0)
Settings live in `rsg_factories.settings` (JSON) and earnings in `bank`; `normSettings` rebuilds a clean table on load, so bad or missing data falls back to defaults.
```lua
settings = { fee = 0, access = 'public' | 'trusted' | 'owner', staffed = false, paused = false, broken = false,
             tank = 0, speed = 0, trusted = { { cid = '...', name = '...' } } }
```
- **Can this player start production?** `usageBlock` returns the locale key of the first rule that blocks: `no_owner`, `no_access`, `paused`, `broken`, `not_staffed` (staffing needs the owner or a trusted worker online unless the player is staff themselves).
- **Fee:** `fee * batches` cash is taken from non-owners and added to `bank` in the same step that takes fuel and water; every rollback path refunds it.
- **Upgrades:** tank adds `Upgrades.tank.bonus` per level to both capacities; speed shortens every stage time by `Upgrades.speed.percent` % per level (minimum 1 second per stage) when the run is planned.
- **Breakdowns:** after a successful start there is a `Breakdown.chance` % chance that `settings.broken` becomes true and the owner is alerted. New starts are refused until `repair` (cash, or 1x `Breakdown.repairItem` when set).
- **Sell:** pays `paid * SellbackPercent / 100 + upgradeSpent * SellbackUpgradePercent / 100 + earnings` after the database row is updated (`paid` = price at purchase, falls back to `price`); clears owner, `paid`, `bank`, fuel, water, fee, wage, access, staffing, pause, trusted workers, upgrades and the activity log. Refused while the supply stash holds items.
- **Transfer:** the owner sends an offer to a player standing at the factory; the receiver types `/acceptfactory` within `Config.TransferExpiry` seconds while at the factory. The row is updated first (`WHERE owner = old owner`), then the previous owner receives the earnings.
- **Alerts:** a thread every `Config.Alerts.interval` seconds claims finished queue rows (`notified` 0 -> 1, so each is handled once). With `AutoDeliver` an online player gets the products directly when they all fit; otherwise they get a notification, or an `rsg-telegram` telegram if offline (`SendTelegram(citizenid, subject, message, { senderName })`). Low fuel/water and breakdown alerts go to the owner the same way, throttled by `lowStockCooldown`.
### Features added in v3.2.0
- **Fee discount:** `feeFor(f, Player, batches)` applies `Config.Fees.TrustedDiscount` (trusted workers) or the best matching `Config.Fees.JobDiscounts` entry; the owner pays nothing. The panel shows the discounted fee.
- **Wages:** `settings.wage` (0..`Config.Wages.MaxPerBatch`). After a successful start by a trusted worker, `wage * batches` is taken from the society account and paid in cash; if the account cannot cover it nothing is paid. Needs rsg-society with `EarningsToSociety`.
- **Supply stash:** `rsg_factory_<id>` is an rsg-inventory stash (`Config.Stash`). When a run is short of fuel or water, or stock is low, `restockFromStash` removes whole `Config.Supplies` items from the stash and adds their units to the tanks (a `returnItem` goes back into the stash). Only the owner can open it (`ownerAction openStash`).
- **Activity log:** every start writes a row to `rsg_factory_log` (player, line, batches, fee, wage). The owner tab shows the last `Config.Log.Entries` rows and the top users of the last `Config.Log.ReportDays` days. Rows older than `Config.Log.KeepDays` are pruned; selling or transferring clears a factory's log.
- **Repeat last run:** `factoryState.last` is the player's previous run here (`recipe`, `batches`), offered only while that line still has the same label.
- **Ready blip:** `rsg-factory:client:ready` (list of factory ids) is sent when a production finishes and after a collect; the same list comes with `getFactories` on login. Those factories get `Config.Blips.readyColor` and a "(ready)" name.
- **Busy lock:** a request sent while another one from the same player is still running now gets a short notice instead of silence.

- **Per-player sync:** `rsg-factory:client:sync` is sent per player and each factory carries `status` = `mine` | `sale` | `owned`, which drives the map blips. Ownership changes (buy, sell, transfer) re-sync everyone.

## Callbacks and events
All use the rsg-core callback system (`RSGCore.Functions.AwaitCallback` on the client).

| Name | Args | Returns | Notes |
|---|---|---|---|
| `rsg-factory:server:getFactories` | – | `{ factories, isAdmin, ready }` or `nil` while loading | Public list for NPC spawning; `ready` = factory ids where the player has finished products |
| `rsg-factory:server:getFactory` | `factoryId` | factory state or `nil` | Distance checked |
| `rsg-factory:server:getItems` | – | `{ {name,label}... }` or `nil` | Admin only |
| `rsg-factory:server:saveFactory` | `factoryId, data` | `bool` | Admin; `data = { name, ped_model, price, recipes }` |
| `rsg-factory:server:deleteFactory` | `factoryId` | `bool` | Admin. Hands queued products to online players first; warns once about anything still lost (offline players' products, stash items) and deletes on a second call within 60 s. Refused while the owner is offline and the earnings account holds money |
| `rsg-factory:server:startProduction` | `factoryId, recipeIndex, batches` | `bool` | Takes inputs, queues output |
| `rsg-factory:server:buyFactory` | `factoryId` | `bool` | Takes cash, sets the owner |
| `rsg-factory:server:addSupply` | `factoryId, key, amount` | `bool` | Owner only; adds fuel or water to the stock |
| `rsg-factory:server:findPlayers` | `factoryId, query, mode` | `{ {cid, name, online} }` | Owner only, throttled. Player picker: online players standing at the factory only (name or server id; `mode = 'transfer'` also lists current trusted workers). No database lookups. Max 30 results |
| `rsg-factory:server:ownerAction` | `factoryId, action, data` | `bool` | Owner only. Actions: `setFee {value}`, `setAccess {value}`, `setStaffed {value}`, `setPaused {value}`, `setWage {value}`, `openStash`, `addTrusted {cid}` (online, at the factory), `removeTrusted {cid}`, `withdraw`, `upgrade {kind = 'tank'|'speed'}`, `repair`, `sell`, `transfer {cid}` (online, at the factory) |
| `rsg-factory:server:collect` | `factoryId` | `bool` | Pays out every finished production |

Events: `rsg-factory:client:sync` (server → all, public factory list) and `rsg-factory:client:openAdmin` (server → admin, opens the editor).

## rsg-society integration (v3.1.0)
Optional (`Config.Society`, needs `rsg-society` started; every call is wrapped in `pcall`).
- **Create:** `/createfactory` creates the job `factory_<id>` (grades from `Config.Society.Grades`, default Worker / Owner-boss) and calls `exports['rsg-society']:EnsureJobSociety`. Factories without a society get one on start (`FactorySociety.Backfill`).
- **Owner:** buying makes the buyer boss. Transfer (`/acceptfactory`) removes the old owner and their trusted workers from the job and makes the new owner boss. Selling removes everyone who holds the job.
- **Trusted workers:** adding or removing one in the owner panel gives or takes the first grade.
- **Earnings:** with `EarningsToSociety` the fee a player pays to use a factory is credited to the society account (reason `factory fee`). The owner's Earnings tab shows that balance plus anything left in the factory column; withdraw, sell and transfer pay it out. Money in the old `bank` column moves to the society on the next start.
- **Rename / delete:** saving a factory with a new name renames the job. Deleting a factory removes its people, closes the society (`RemoveJobSociety`), deletes the job and pays the balance to the owner if online (otherwise it is printed to the console).
- Society members hired in the society menu are not trusted workers: `access = trusted` still follows the owner panel list.

## Exports
None.

## Persistence
Factories and their lines live in `rsg_factories`. Running productions live in `rsg_factory_queue` with an absolute `finish_at` (unix seconds), so they continue while players are offline and across restarts. A run is one queue row whose `finish_at` is the end of the last stage; `stages` only drives the "Stage 2/3" display. Databases from older versions get the missing `stages`, `owner`, `owner_name`, `price`, `fuel` and `water` columns added automatically (only ever adding, never destructive). If you change `Config.DefaultPrice`, existing rows keep their own price. The queue stores the final outputs at start time, so editing a line later does not change productions already running.

## Security model
- Factory position is taken from the admin's server-side ped, never from the client.
- Every NUI callback is re-validated on the server: permission (`Config.AdminPermission`), distance to the factory, factory/line existence, batch limits, job lock, queue limit.
- Buying and stocking are server-side: ownership and price come from the server cache, the owner check uses the citizenid, supply items/units come from `Config.Supplies` (the client only sends a key and an amount), and the amount is clamped to the storage room. Money is removed before the owner is set, and the owner is set before any wait so two buyers cannot both succeed.
- Buying, stocking, starting production and collecting run through `lockedCallback`: one request at a time per player (released on error and on disconnect), so double-clicks or parallel calls can't beat the queue limit or spend the same items twice.
- A failed queue insert rolls back the inputs and the fuel/water; a failed purchase save refunds the cash and clears the owner. A price of 0 never calls `RemoveMoney`.
- Every owner action re-checks ownership by citizenid, distance to the factory and its own limits (fee range, wage range, access values, trusted list size, upgrade level, money). Trusted workers and transfer receivers must be online and at the factory, so nobody can be given the factory job without being there, and there is no way to list other characters. The picker callback only answers the owner, only lists players at the factory and is throttled. Starts, upgrades, repairs, sales and transfers run through the per-player lock; the sale and transfer rows are updated with `WHERE owner = ...` before any money moves.
- Alerts only send server-built text (locale keys) to `rsg-telegram`; no client input is forwarded.
- Fuel and water cost per line is validated on save (`0..MaxUtilityPerBatch`); stock can never go below zero.
- Items and amounts are sanitised on save (existing item, no duplicates, `1..MaxAmount`, time `MinTime..MaxTime`, bounded text lengths); the client never supplies prices or output amounts at production time.
- Inputs are verified with `HasItem` and removed with rollback on failure. Outputs are paid after `CanAddItem` checks; the queue row is deleted first so it can never pay twice, and anything that fails to add is re-queued as a ready leftover.
- SQL uses `?` parameters only.

## Database schema
`rsg_factories` (`id`, `name`, `ped_model`, `x`, `y`, `z`, `h`, `recipes` JSON, `created_by`, `owner`, `owner_name`, `price` default 5000, `fuel`, `water`, `bank`, `settings` JSON) and `rsg_factory_queue` (`id`, `factory_id`, `citizenid`, `label`, `outputs` JSON, `finish_at`, `stages` JSON for chained runs, `notified` 0/1 for the ready alert; index `idx_finish` on `notified, finish_at`) and `rsg_factory_log` (`id`, `factory_id`, `citizenid`, `name`, `label`, `recipe`, `batches`, `fee`, `wage`, `created_at`). `rsg_factories.paid` holds the price the current owner paid. See `install.sql`. With `Config.AutoDatabase = true` they are created with `CREATE TABLE IF NOT EXISTS` on start; set it to `false` to import `install.sql` yourself.

## Server owner how-tos
- **Create a factory:** stand where the NPC should be, face the direction it should face, run `/createfactory Sawmill`.
- **Add a line:** target the NPC → *Manage Factory* → *Add Production Line*, pick items from the dropdowns, set amounts and time, *Save*.
- **Lock a line to a job:** type the job name in *Job Lock*; players need it as their active or a held multi-job job.
- **Chain lines:** in a line's editor choose *Then run (chain)* and pick the next line. Make sure the first line outputs something the next line uses.
- **Set a factory's price:** target the NPC → *Manage Factory* → *Sale Price*, *Save*.
- **Set a line's fuel and water cost:** in the line's editor set *Fuel per batch* and *Water per batch* (0 means the line needs none).
- **Change what counts as fuel or water:** edit `Config.Supplies` (item names, units per item).
- **Free up an owned factory:** there is no transfer yet; delete and recreate it.
- **Tune the economy:** `Config.Fees`, `SellbackPercent`, `Upgrades` costs and `Breakdown` (chance, repair cost) are all in `shared/config.lua`. Set `Breakdown.enabled = false` to turn breakdowns off, `AutoDeliver = false` to keep manual collection.
- **Repair with an item:** set `Config.Breakdown.repairItem = 'your_item'` (it must exist in `RSGCore.Shared.Items`); the owner then needs 1 of it instead of cash.
- **Turn off blips or alerts:** `Config.Blips.enabled`, `Config.Alerts.ready`, `Config.Alerts.telegram`, `Config.Alerts.lowStockPercent = 0`.
- **Move a factory:** delete it and create a new one (placement is by admin position).
- **Change language:** `setr rsg:locale de`.
- **Example factory:** `example_factory.lua` documents a chained Cigarette Factory (`tobacco_leaf` -> `tobacco_leaf_dried` -> `cigarette` -> `cigarettes`) with item definitions for `shared/items.lua` plus in-game and SQL install steps. It is reference only and is not loaded by the manifest.

## Troubleshooting
| Problem | Fix |
|---|---|
| NPC does not appear | Check the model name in the editor / `Config.DefaultPedModel`; stand within `SpawnDistance` |
| "Manage Factory" missing | Your account needs `Config.AdminPermission`; reconnect after changing permissions |
| Console: database setup failed | Check oxmysql, or set `Config.AutoDatabase = false` and import `install.sql` |
| Item pictures missing (letter shown instead) | rsg-inventory must be started and ship `html/images/<image>.png`; check `Config.ImagePath` and the item's `image` field |
| Item missing from the picker | It must exist in `RSGCore.Shared.Items` |
| Can't hear/talk with UI open | Keep `Config.AllowPushToTalkWhileOpen = true` |
| "Not enough product to feed the next line" | Increase batches, or raise the first line's output amount |
| Chain won't save | The linked line must use an item the previous line outputs; no loops |
| "no owner yet" when producing | The factory must be bought at its NPC first |
| "Not enough fuel/water" | The owner adds wood/coal/water under *Supplies*; check the line's per-batch cost |
| Supplies section missing | Only the owner sees it; check the factory's owner name |
| Console: "production lines rejected" | A line uses an item that no longer exists (or is otherwise invalid). The factory loads with no lines but the saved lines stay in the database; fix or re-add the item, or re-create the lines in the editor and save |
| Owner panel tab missing | Only the factory's owner sees it |
| "Nobody is working here" | The factory has *Needs staff online* on: the owner or a trusted worker must be online (or be the one starting) |
| "This factory has broken down" | The owner repairs it in the owner panel (*Condition*) |
| Can't add a trusted worker / transfer | The other player must be online, within about 12 m of the factory, and (for transfers) below `MaxFactoriesPerPlayer` |
| Can't sell the factory | The supply stash still holds items; open it from the owner tab and empty it |
| Delete asks twice | Something would be lost (offline players' products or stash items): the first delete only warns, repeat within 60 seconds |
| Delete refused, owner offline | The earnings account holds money that would be paid to the owner; wait until they are online |
| Wage row missing | Needs rsg-society running and `Config.Society.EarningsToSociety = true`, and `Config.Wages.Enabled` |
| No "ready" telegram for offline players | `rsg-telegram` must be started and `Config.Alerts.telegram` true; the sender can still be blocked by the recipient |
| No blip | `Config.Blips.enabled`; owned-by-others factories are hidden unless `showOwnedByOthers` |
| Collect says inventory full | Free space; unpaid items stay queued |

Support: https://rexshack.tebex.store

<!-- BEGIN AUTO-REFERENCE (generated from the code; re-run the generator instead of editing by hand) -->

## Technical reference

Generated from the source of **rsg-factory 3.2.0**. Names, arguments and defaults below are read straight from the code.

### Dependencies

`rsg-core`, `rsg-inventory`, `rsg-target`, `oxmysql`

### Database

Tables: `rsg_factories`, `rsg_factory_queue`, `rsg_factory_log`.

Tables are created automatically on start while `Config.AutoDatabase = true` (default). Nothing is ever dropped or overwritten.
For a manual install set `Config.AutoDatabase = false` and import `install.sql` once.

```lua
-- shared/config.lua
Config.AutoDatabase = true -- false = import the SQL file yourself
```

### Configuration

| Option | Default | Notes |
|---|---|---|
| `Config.AutoDatabase` | `true` | Set to false and import install.sql manually instead. |
| `Config.CommandName` | `'createfactory'` | Admin command + permission level needed to create / edit / delete factories |
| `Config.AdminPermission` | `'admin'` |  |
| `Config.DefaultPedModel` | `'a_m_m_rancher_01'` | used when an admin leaves the model empty or invalid |
| `Config.InteractDistance` | `2.5` | target distance (server allows a little extra) |
| `Config.SpawnDistance` | `60.0` | NPCs spawn/despawn around this distance |
| `Config.DefaultPrice` | `5000` | price of newly created factories (admins can change it per factory) |
| `Config.MaxPrice` | `1000000` |  |
| `Config.MaxFactoriesPerPlayer` | `3` | factories one player can own |
| `Config.DefaultFuelPerBatch` | `1` | default for new lines |
| `Config.DefaultWaterPerBatch` | `1` |  |
| `Config.MaxUtilityPerBatch` | `100` |  |
| `Config.MaxFuel` | `500` | storage capacity (units) |
| `Config.MaxWater` | `500` |  |
| `Config.ImagePath` | `'nui://rsg-inventory/html/images/'` | where item pictures are loaded from |
| `Config.MaxSupplyAtOnce` | `100` | items an owner can add in one go |
| `Config.Supplies` | `table` | Remove the returnItem field to give nothing back. It is skipped if the item does not exist. |
| `Config.Fees` | `{ MaxPerBatch = 500, TrustedDiscount = 100, JobDiscounts = {} }` | highest fee per batch; % off for trusted workers; % off per job name |
| `Config.SellbackPercent` | `60` | % of the price the owner paid that comes back on a sale |
| `Config.SellbackUpgradePercent` | `50` | % of the upgrade money that comes back on a sale |
| `Config.Wages` | `{ Enabled = true, MaxPerBatch = 50 }` | wage per batch for trusted workers, paid from the society account |
| `Config.Stash` | `{ Enabled = true, Slots = 20, MaxWeight = 100000 }` | owner's supply stash that refills fuel and water |
| `Config.Log` | `{ KeepDays = 30, ReportDays = 7, Entries = 10 }` | activity log on the owner tab |
| `Config.TransferExpiry` | `60` | seconds the receiver has to type /acceptfactory |
| `Config.TrustedMax` | `8` | trusted workers per factory |
| `Config.Upgrades` | `table` | Upgrades the owner buys with cash. Cost of the next level = cost * (current level + 1). |
| `Config.Breakdown` | `{ enabled = true, chance = 2.0, repairCost = 150, repairItem = nil }` | Repair costs `repairCost` cash, or 1x `repairItem` if you set one (use an item that exists in your items.lua). |
| `Config.AutoDeliver` | `true` | finished products go straight to the player's inventory when they are online with room |
| `Config.Alerts` | `table` |  |
| `Config.Blips` | `table` | Map blips (sprite blip_shop_blacksmith; colours are the rsg-banking modifiers) |
| `Config.Society` | `table` | rsg-society integration: `Enabled`, `JobPrefix` (`'factory_'`), `JobType`, `EarningsToSociety` (`true`), `Grades` |
| `Config.MaxRecipes` | `20` | production lines per factory |
| `Config.MaxItemsPerRecipe` | `6` | distinct input items and distinct output items per line |
| `Config.MaxAmount` | `1000` | max amount of one item in a line |
| `Config.MinTime` | `1` | seconds per batch |
| `Config.MaxTime` | `3600` |  |
| `Config.MaxChainLength` | `5` | production lines that can be linked in one chain |
| `Config.MaxBatches` | `50` | batches a player can start at once |
| `Config.MaxQueuePerPlayer` | `5` | running productions per player per factory |
| `Config.AllowPushToTalkWhileOpen` | `true` | While NUI is open, block game controls but allow push-to-talk. |
| `Config.PushToTalkControls` | `table` |  |

### Callbacks

| Callback | Side | Arguments | File |
|---|---|---|---|
| `rsg-factory:server:getFactories` | server | `source, cb` | `server/server.lua` |
| `rsg-factory:server:getFactory` | server | `source, cb, factoryId` | `server/server.lua` |
| `rsg-factory:server:getItems` | server | `source, cb` | `server/server.lua` |
| `rsg-factory:server:saveFactory` | server | `source, cb, factoryId, data` | `server/server.lua` |
| `rsg-factory:server:deleteFactory` | server | `source, cb, factoryId` | `server/server.lua` |
| `rsg-factory:server:findPlayers` | server | `source, cb, factoryId, query, mode` | `server/server.lua` |

```lua
-- client side
RSGCore.Functions.TriggerCallback('rsg-factory:server:getFactories', function(result)
    -- use result
end)
```

### Events

Server events can be fired by any client, so every handler re-validates the player, the arguments and any permission, distance or cooldown on the server. Never add a reward to a handler without those checks.

| Event | Side | Arguments | File |
|---|---|---|---|
| `rsg-factory:client:openAdmin` | client | `id` | `client/client.lua` |
| `rsg-factory:client:sync` | client | `list` | `client/client.lua` |
| `rsg-factory:client:ready` | client | `ids` | `client/client.lua` |
| `RSGCore:Client:OnPlayerLoaded` | client | `` | `client/client.lua` |

```lua
-- from a server script
TriggerClientEvent('rsg-factory:client:openAdmin', source, id)
```

### Commands

| Command | Notes | File |
|---|---|---|
| `/acceptfactory` | Accept a factory transfer offer | `server/server.lua` |

### Locales

Language files in `locales/`: `de`, `el`, `en`, `es`, `fr`, `ja`, `nl`, `pl`, `pt-br`, `ro`, `ru`, `zh-cn`, `zh-tw`. Set the language with `setr rsg:locale "en"`.

<!-- END AUTO-REFERENCE -->
