# rsg-hunting

Hunting, trapper and butcher script for the RSG Framework (RedM). Players skin animals for materials, sell those materials to trappers, sell whole carcasses to butchers, and earn **hunting XP** that unlocks level perks and ranks them on a server **leaderboard**.

## Features

### Skinning
- Hooks into the game's native skinning event (no minigame)
- Up to 5 reward items per animal, 90+ animals preconfigured (`Config.Animals`)
- Server-side validation: the client only sends the carcass network id; the server checks it exists, is dead, is close to the player, is skinnable and hasn't been skinned before
- Optional carcass removal after skinning (`Config.DeleteCarcass`)

### Trappers
- 5 trapper NPCs with blips and an NUI sell screen (search, owned-only filter, quantity picker, basket, confirm)
- Stock-based pricing per trapper (each trapper has its own stock): 1.25x below 50% of `maxStock`, 1.5x below 25%; saved to `vendor_stock.json` (old shared stock files are migrated automatically)
- Stock decay: trappers sell their stock on over time (`Config.StockDecayMinutes` / `Config.StockDecayPercent`), so prices recover
- Server validates distance, accepted items, ownership and cooldown, and rolls back if an item removal fails

### Butchers
- 12 butcher NPCs (spawned near the player, fade in/out) with blips, rsg-target or prompt interaction
- Sell the carcass you are carrying, or one strapped to your horse (`Config.SellFromHorse`), for cash + meat, scaled by pelt quality (poor / good / perfect)
- The server validates and deletes the carried carcass itself, so sales can't be faked or repeated
- Optional `rsg-log` logging of every sale

### Hunting XP, levels and perks
- XP for every skin and butcher sale (per-animal values, quality multiplier for butcher sales)
- 7 configurable levels (Greenhorn → Master Hunter) with perks:
  - **Trapper bonus**: % extra on trapper prices (shown in the sell screen)
  - **Butcher bonus**: % extra butcher cash
  - **Extra skin chance**: chance of a second main skinning reward
- Level-up notifications; XP is stored as player rep (`metadata.rep.hunting`), no extra table needed

### Daily bounties
- With `Config.Bounty.PerRegion` every butcher region (and the trappers near it) has its own bounty animals, picked per UTC day
- Each UTC day a few animals are bounties (`Config.Bounty`): extra butcher cash and an XP multiplier
- Same for every player, survives restarts; check them at any trapper (**Today's Bounties**) or on the leaderboard
- Default pool is every butcher animal paying at least `MinReward` (legendaries excluded), or set your own list

### Clean kills
- Skinning a perfect-quality animal multiplies its skinning XP (`Config.HuntingXP.CleanKillMultiplier`, capped at 3x). XP only, never items or cash, because pelt quality is read on the client

### Pelt quality and trophies
- Good and perfect carcasses give skinning items that remember their quality (`pelt` in the item info). Trappers pay `Config.PeltQuality.good` / `.perfect` times more for them, best quality sold first; the sell screen shows the real total
- A perfect skin of an animal in `Config.Trophies.Animals` can give a `hunting_trophy` item (`Config.Trophies.Chance`); every trapper buys trophies at `Config.Trophies.SellPrice`. Add the item from `installation/shared_items.lua` and an image `hunting_trophy.png`. (Placing trophy mounts in the world is not included: it needs a verified prop list.)
- Carcass quality is read by the client, so all of this needs `Config.TrustClientQuality = true`

### Hunting contracts
- "Hunting Contract" option on every trapper: one contract at a time ("skin 3 deer", optionally good or perfect quality), a time limit (`Duration`), progress counted by the server when you skin, paid at any trapper with cash and hunting XP, then a cooldown (`Cooldown`)
- Contracts come from `Config.Contracts.Pool` and respect each entry's `minLevel`; stored in `hunting_contracts`

### Trapper demand
- With rsg-weather started, weather and seasonal events change what trappers pay (`Config.Demand.Rules`: cold weather lifts skins and pelts, wet weather lifts meat, ...). The sell screen shows the live prices and a notification names the active rules

### Skill gates
- `Config.Gates`: dangerous and legendary animals need a hunting level (and optionally an rsg-skills level) to skin or sell. A player who skins one without the level is paid nothing

### Bulk sales
- Selling several carcasses at a butcher in a row (`Config.BulkBonus.WindowSeconds`) adds a growing cash bonus. rsg-wagons' hunting cart calls the `GetBulkBonus` export so a full load pays the same way

### Hunting journal
- "Journal" tab on the leaderboard: per species skinned, perfect and best butcher sale, plus how many species you have found. Stored in `hunting_journal`

### Leaderboard
- **All Time** and **This Week** tabs; weekly XP is tracked in the database (weeks start Monday 00:00 UTC)
- Top hunters of last week win cash (`Config.HuntingXP.Weekly.Rewards`), collected at any trapper with **Claim Weekly Reward** (one claim per reward, guarded in SQL)
- `/huntingboard` or the **Hunting Leaderboard** option on any trapper
- NUI panel showing your rank, level, progress to next level and perks, plus the top 10 hunters
- **Movable**: drag the header, position remembered; double-click the header to reset
- **Pin** it to keep it on screen while you play (auto-refreshes); run the command again to hide it
- Includes offline players (read from the database, cached for 60s; online players use live values)

### Discord webhooks
- Separate channels for **skinning**, **trapper** sales, **butcher** sales, **level ups**, **security** alerts and **admin** actions
- Rich embeds with character name, server ID, citizen ID and (optionally) license and Discord mention
- Skinning is batched into one summary per player (default every 120s) so busy hunters don't flood the channel
- High-value sales are copied to the security channel; suspicious/rejected requests are alerted with a per-player throttle and an optional role ping
- Queued and rate limited per webhook, with automatic retry when Discord returns 429
- URLs live in the server-only `server/sv_config.lua`, never sent to clients
- `/huntingwebhooktest` (admin) sends a test message to every channel

## Requirements
- `rsg-core` (3.0.3+, provides locales, notify, callbacks and progress bar), `rsg-inventory`, `rsg-target`, `oxmysql`
- No ox_lib needed
- `rsg-log` (optional, butcher sale logging)

## Installation
1. Put `rsg-hunting` in your resources folder.
2. Add the items from `installation/shared_items.lua` to your shared items and copy `installation/images/` into your inventory image folder (`Config.Image`).
3. Add to `server.cfg` after its dependencies:
   ```
   ensure rsg-hunting
   ```
4. Add `hunting_trophy` (from `installation/shared_items.lua`, with a `hunting_trophy.png` image) if you use trophies.
5. No SQL needed: the weekly, journal and contract tables are created automatically on start (`install.sql` is included if you prefer to run it by hand).

## Configuration (`config.lua`)

| Setting | Description |
|---|---|
| `Config.DeleteCarcass` | Remove the carcass after skinning |
| `Config.Image` | Item image folder used by the trapper UI |
| `Config.BlipSprite` / `Config.BlipScale` | Trapper blips |
| `Config.StockDecayMinutes` / `Config.StockDecayPercent` | How often and by how much trapper stock drops (0 = off) |
| `Config.Vendors` | Trapper NPCs and the items each buys (`sellPrice`, `maxStock`, `canSell`, `stockBasedPrice`) |
| `Config.HuntingXP` | XP, levels, perks and leaderboard (see below) |
| `Config.Animals` | Skinnable animals: `modelhash`, `skinable`, `rewarditem1`–`rewarditem5` |
| `Config.SellTime` | Butcher sell progress bar (ms) |
| `Config.SellFromHorse` / `Config.HorseCarcassRange` | Butcher buys carcasses from your horse; max carcass distance |
| `Config.Bounty` | Daily bounties: `Count`, `ButcherBonus` %, `XPMultiplier`, `MinReward`, optional `Animals` pool |
| `Config.Poor/Good/PerfectMultiplier` | Butcher cash multipliers by quality (items: 1/2/3) |
| `Config.KeyBind` / `Config.EnableTarget` | Butcher prompt key or rsg-target |
| `Config.ServerCooldown` | Per-player reward cooldown (ms) |
| `Config.EnableLogging` + `Config.Webhook*` | Butcher sale logging via rsg-log |
| `Config.DistanceSpawn` / `Config.FadeIn` | Butcher and trapper NPC spawn distance and fade |
| `Config.PeltQuality` | Trapper price multipliers for good / perfect items |
| `Config.Trophies` | Trophy item, chance, trapper price and eligible animals |
| `Config.Contracts` | Contract duration, cooldown and pool |
| `Config.Demand` | Weather / season rules that change trapper prices |
| `Config.Gates` | Hunting (and rsg-skills) level needed per animal |
| `Config.BulkBonus` | Bulk sale bonus for butcher runs and the hunting cart |
| `Config.Journal` | Turn the journal tab on or off |
| `Config.Bounty.PerRegion` | Each butcher region gets its own daily bounty animals |
| `Config.TrustClientQuality` | `true` pays carcass quality multipliers (read by the client); `false` treats every carcass as poor quality |
| `Config.Blip` | Butcher blips |
| `Config.ButcherLocations` | Butcher prompt coords, NPC model and coords |
| `Config.Animal` | Animals the butcher buys: `model`, `rewardmoney`, `rewarditem1`–`rewarditem3` |

### Hunting XP
```lua
Config.HuntingXP = {
    Enabled = true,
    RepName = 'hunting',          -- rep key in player metadata
    DefaultXP = 1,                -- xp for animals not listed in Animals
    Notify = true,
    ButcherXP = true,
    ButcherQualityMultiplier = { poor = 1, good = 2, perfect = 3 },
    Levels = {
        { level = 1, xp = 0, label = 'Greenhorn', perks = { trapperBonus = 0, butcherBonus = 0, extraSkinChance = 0 } },
        -- ...
    },
    Leaderboard = { Command = 'huntingboard', AtTrapper = true, ShowTop = 10, MaxEntries = 500, CacheSeconds = 60 },
    Animals = { [`a_c_bear_01`] = 15, -- ...
    },
}
```
Each level lists its full perk set (perks are not added together).

### Discord webhooks (`server/sv_config.lua`)
Server-only file, so webhook URLs never reach clients.
```lua
SVConfig.Webhooks = {
    Enabled = true,
    BotName = 'RSG Hunting', BotAvatar = '', FooterText = 'rsg-hunting', ServerName = 'My RedM Server',
    ShowIdentifiers = true,      -- license + discord mention in embeds
    MentionOnAlert = '',         -- e.g. '<@&ROLE_ID>' on security alerts
    Channels = {
        skinning = { url = '', colour = 5763719,  enabled = true },
        trapper  = { url = '', colour = 15844367, enabled = true },
        butcher  = { url = '', colour = 15105570, enabled = true },
        levelup  = { url = '', colour = 3447003,  enabled = true },
        security = { url = '', colour = 15548997, enabled = true },
        admin    = { url = '', colour = 9807270,  enabled = true },
    },
    DefaultUrl = '',             -- used by any channel with an empty url
    SkinningBatchSeconds = 120,  -- 0 = one message per skin
    HighValueSale = 75,          -- sales >= this also alert the security channel
    SecurityThrottleSeconds = 60,
}
```
Set one `DefaultUrl` to log everything to a single channel, or give each channel its own URL. `Config.EnableLogging` (rsg-log) still works alongside the webhooks.

## Exports (server)
```lua
exports['rsg-hunting']:AwardHuntingXP(src, amount)   -- give hunting xp (handles level-up notify)
exports['rsg-hunting']:GetHuntingXP(src)             -- current xp
exports['rsg-hunting']:GetHuntingLevel(src)          -- level, label
exports['rsg-hunting']:SendWebhook(channel, { title = '', description = '', src = playerId, fields = {} })
exports['rsg-hunting']:GetDailyBounties()            -- labels of today's bounty animals
```

## Commands
| Command | Who | Description |
|---|---|---|
| `/huntingboard` | players | Open / close the hunting leaderboard (name set in config) |
| `resetvendorstock` | server console | Reset all trapper stock |
| `/huntingwebhooktest` | admin | Send a test embed to every webhook channel |

## Locales
All text (notifications, menus, prompts, the trapper and leaderboard NUI, and Discord webhook embeds) comes from JSON locales (loaded by rsg-core) in `locales/`.

Included languages: `en`, `de`, `el`, `es`, `fr`, `ja`, `nl`, `pl`, `pt-br`, `ro`, `ru`, `zh-cn`, `zh-tw`.

The language follows rsg-core's convar (falls back to `ox:locale`), e.g. in `server.cfg`:
```
setr rsg:locale de
```
Level titles (`Config.HuntingXP.Levels[].label`), vendor/butcher names and butcher animal names are set in `config.lua`, so translate those there.

## Notes
- Butcher pelt quality is read on the client (the server can't read it); the server still validates the carcass, distance, location and one sale per carcass. Animals with no quality (-1) are sold as poor.
- If the leaderboard stays empty after players earn XP, check that your rsg-core stores rep in `players.metadata` under `rep`.

## Database

Tables (`hunting_weekly`, `hunting_weekly_rewards`, `hunting_weekly_state`, `hunting_journal`, `hunting_contracts`) are created automatically on first start while `Config.AutoDatabase = true` (default); the database user needs `CREATE` permission. To install manually, set `Config.AutoDatabase = false` in the config and import `install.sql` once.

---
## rsg-skills integration

Optional. With `rsg-skills` started (`Config.Skills`):
- every hunting XP award is also given to the shared `hunting` skill (`MirrorXP`);
- the skill's `sell_bonus` perk is added to butcher cash payouts (`SellBonus`);
- the skill's `extra_yield` perk adds to the chance of a second main skinning reward (`ExtraYield`).

The existing hunting XP, levels, weekly leaderboard and level perks keep working. Set `Config.Skills.Enabled = false` to turn it all off.

## rsg-reputation integration

Optional. With `rsg-reputation` started (`Config.Reputation`):
- selling a carcass to a butcher earns **standing** in that butcher's town or state (`region` on each `Config.ButcherLocations` entry), at most once every `StandingCooldown` seconds per region;
- the region's standing changes the butcher's **payout**: hated players are paid less, liked and celebrated players more (`PayoutModifier`, kept between `PayoutMin` and `PayoutMax`).

Honor is not changed (hunting is legal). Set `Config.Reputation.Enabled = false` to turn it all off. Changing a region id is a one-word edit in the butcher list.


Support the Project : https://rexshack.tebex.store/
