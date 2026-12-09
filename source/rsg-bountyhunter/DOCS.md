# rsg-bountyhunter – Docs (v3.5.0)

## Contents
1. Files
2. How it works
3. Configuration
4. Events and commands
5. Database
6. Security
7. Server owner how-tos
8. Troubleshooting

## 1. Files
| File | Purpose |
|---|---|
| `fxmanifest.lua` | Manifest; depends on `rsg-core`, `rsg-target`, `oxmysql` |
| `shared/config.lua` | Board, timers, distances, offices, tiers |
| `client/client.lua` | Clerks, NUI board, hideout and outlaw spawning, blips |
| `server/server.lua` | Board, contracts, turn-in, stats, leaderboard |
| `server/sv_config.lua`, `server/webhooks.lua` | Webhook settings and Discord embeds |
| `server/versionchecker.lua` | GitHub version check |
| `html/` | NUI wanted board (leather and gold style) |
| `install.sql` | Manual database install |
| `locales/*.json` | en, de, el, es, fr, ja, nl, pl, pt-br, ro, ru, zh-cn, zh-tw |

## 2. How it works
1. Talk to the clerk NPC (rsg-target) at a sheriff's office: **View Bounties** or **Turn In Bounty**.
2. The NUI wanted board shows tiered posters (Petty / Wanted / Notorious) with random names, crimes and rewards. The board re-rolls on a timer, and a poster someone has taken disappears for everyone else.
3. Accept a poster: a search-area blip appears. The outlaw and their gang spawn when you get close. Petty outlaws flee; higher tiers fight back with their gang.
4. A bounty-target blip shows when you are close, and is marked incapacitated once the target is dead or hogtied.
5. Bring the target to any office. Alive pays the full reward; dead pays `deadMultiplier` of it.
6. Contracts have a time limit with a warning, an abandon option (NUI or `/abandonbounty`) and a cooldown before the next one.
7. Personal stats and a Top Hunters leaderboard (cached).
8. With rsg-reputation started, players whose honor falls to the threshold are posted automatically and hunted as real players (see "Reputation bounties").

## 3. Configuration
`shared/config.lua`:
| Option | Default | Meaning |
|---|---|---|
| `Debug` | `false` | Print distance checks |
| `RequiredJob` | `nil` | Job lock for contracts (server checked): one name or a list of names |
| `MoneyType` | `'cash'` | Reward account |
| `BoardSize` | `6` | Posters on the board |
| `RefreshMinutes` | `30` | Board re-roll interval |
| `ContractMinutes` | `30` | Time to bring the target in |
| `WarnMinutes` | `5` | Warning before expiry |
| `AcceptCooldown` | `120` | Seconds before another contract after abandon/fail/expiry |
| `MinHuntSeconds` | `60` | Anti-exploit minimum between finding and turning in |
| `MaxTravelSpeed` | `25.0` | m/s; minimum hunt time = max(`MinHuntSeconds`, hideout to office distance / this). `0` = off |
| `AllowPushToTalkWhileOpen` / `PushToTalkControls` | `true` / `{ 0x4BC9DABB }` | Keep push-to-talk working while the board is open; every other control is blocked |
| `AbandonCommand` | `'abandonbounty'` | `false` to disable |
| `InteractDistance` / `ServerCheckDistance` / `DeliverRadius` | `3.0` / `10.0` / `12.0` | Distances |
| `ClerkSpawnDistance` | `60.0` | Clerk spawn range |
| `SpawnDistance` | `150.0` | Outlaws spawn when you are this close |
| `SearchRadius` | `120.0` | Search area blip size |
| `TargetBlipDistance` | `60.0` | Target blip range |
| `LeaderboardSize` / `LeaderboardCache` | `5` / `60` | Leaderboard |
| `ClerkModel` | `s_m_m_valdeputy_01` | Clerk ped |
| `Offices` | list | Valentine, Rhodes, Blackwater, Saint Denis: `id`, `label` (locale key), `coords`, `blip` |
| `Tiers` | table | Per tier: `label`, `rewardAlive {min,max}`, `deadMultiplier`, `gang {min,max}`, `behaviour` (`flee`/`fight`), `accuracy`, `models`, `weapons` |

Webhook URLs and the test command are in `server/sv_config.lua`.

## 4. Events and commands
| Name | Side | Notes |
|---|---|---|
| `rsg-bountyhunter:server:getBoard` | callback | `(officeId)` |
| `rsg-bountyhunter:server:accept` | callback | `(officeId, posterId)` |
| `rsg-bountyhunter:server:abandon` | callback | Abandon the current contract |
| `rsg-bountyhunter:server:registerTarget` | server event | `(netId)` the spawned outlaw |
| `rsg-bountyhunter:server:turnIn` | callback | `(officeId)` |
| `rsg-bountyhunter:client:startContract` | client event | `(data)` |
| `rsg-bountyhunter:client:endContract` | client event | `(reason)` (`'cancelled'` = reputation poster closed, no cooldown) |
| `rsg-bountyhunter:client:startPlayerContract` | client event | `(data)` `{ name }`, contract on a real player |
| `rsg-bountyhunter:client:trackArea` | client event | `(area)` `{ x, y, z, radius }`, moves the search-area blip |
| `rsg-bountyhunter:client:isRestrained` | client callback | Server asks the target's client if they are hogtied |
| `rsg-reputation:server:honorChanged` | server event (listened to) | `(src, new, old, reason)` fired by rsg-reputation, re-checks the player |

| Command | Who | What |
|---|---|---|
| `/abandonbounty` | everyone | Abandon your current contract |
| `/bountywebhooktest` | admin | Send a test Discord embed (name from `sv_config.lua`, `false` disables) |

## 5. Database
```sql
CREATE TABLE IF NOT EXISTS `rsg_bountyhunter` (
    `citizenid` VARCHAR(50) NOT NULL,
    `name` VARCHAR(100) NOT NULL DEFAULT '',
    `completed` INT NOT NULL DEFAULT 0,
    `alive` INT NOT NULL DEFAULT 0,
    `dead` INT NOT NULL DEFAULT 0,
    `earned` INT NOT NULL DEFAULT 0,
    PRIMARY KEY (`citizenid`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;
```
Created automatically on first start; `install.sql` is the manual option.

## 6. Security
The server owns the board and contracts. It checks distance to the clerk, the job lock, that the target is the registered entity within `DeliverRadius`, the minimum hunt time (scaled by the hideout to office distance), contract expiry and cooldowns, and computes the payout itself.

- `registerTarget` accepts a ped once per contract, only with the right model, near the hideout, from a hunter who is near it, and only if no other contract holds that entity and the entity is owned by the hunter.
- A registered target that stays missing for 3 consecutive 15 second checks fails the contract (`target_lost`).
- Turn-ins are serialised per player. The reward is paid only after the contract is removed, and the result of `AddMoney` is checked.
- Known limit: whether an NPC target is "alive" is read from the entity the hunter's client owns, and "hogtied" for a player target is reported by the target's own client. The alive bonus can therefore be spoofed by a modded client, and two colluding players can fake a hogtie. The repost cooldown, the honor requirement and the Discord `exploits` log are the mitigations.

## 7. How-tos
- Job-lock the script: `RequiredJob = 'bountyhunter'`.
- Add an office: add an `Offices` entry with a unique `id` and a locale label.
- Make tiers harder: raise `accuracy` or the `gang` range.

## Features added in 3.5.0

### Posters
`Config.Conditions` rolls a condition per NPC poster: `any` (default), `alive` (only `rewardAlive` is set) or `dead` (only `rewardDead`). The server enforces it in the turn-in: a dead target on an alive poster fails the contract (`alive_only_failed`), a live target on a dead poster is refused without ending the contract. Sponsored posters are always `any`.

### Reward adjustments (NPC contracts only)
`reward = base * (1 + skill perk % + streak bonus + gang bonus) * region multiplier`.
- Skill perk: `GetPerk(src, Config.Skills.Key, Config.Skills.RewardPerk)` from rsg-skills.
- Streak: `Streaks[citizenid]` counts consecutive completions within `Config.Streak.WindowMinutes`; a lost, abandoned or expired contract resets it.
- Gang bonus: after spawning, the client sends `rsg-bountyhunter:server:registerGang(ids)`. The server accepts only existing entities of the tier's models within 60 m of the hideout, owned by the hunter, not the target and not held by another contract, capped at the poster's gang size. At turn-in the members with health <= 0 are counted. A modified client can only fake up to `Config.GangBonus.MaxBonus`.
- Region: `Config.Economy.Multipliers[region]` where region is `Config.Reputation.Regions[office.id]` or the office id. With `PayFromTreasury` the amount is also withdrawn with rsg-economy `WithdrawTreasury`.

### rsg-skills
Registered at start and on `rsg-skills:server:ready` with `Config.Skills.Definition`. `Config.Skills.TierLevels` gates which tier a hunter can accept (`tier_locked`); locked posters show on the board. Add a `perk_reward_bonus` label to rsg-skills locales if you want a translated perk name.

### Evidence
`Config.Evidence.Items[tier]` lists `{ name, amount = {min, max}, chance }`. Items missing from the shared items are skipped with one console warning. Definitions are in `installation/items.lua`; images are not included.

### Telegram and jail
`Config.Telegram` sends through `exports['rsg-telegram']:SendTelegram(citizenid, subject, message, { senderName })`. `Config.Jail` sets `injail` metadata and triggers `rsg-lawman:client:sendtojail` on the target only when the capture was alive and both rsg-prison and rsg-lawman are started.

### Hideouts and ambush
A hideout in `Config.Hideouts` is a `vector3` or `{ coords = vector3, props = { { model, offset, heading } } }`. Props are client side, frozen and removed with the contract. With `IdleUntilAlert` the outlaws run a scenario until the hunter is within `AlertDistance`, an outlaw dies or the target is hurt. The server rolls `ambush` when the poster is created (tier >= `MinTier`, `Chance`) and sends it with the contract; the client spawns the riders once the target is down and the hunter is at least `MinDistance` from the hideout and `SafeOfficeRadius` from every office. Scenario names are community names: test them in game.

### Export: CancelBounty
```lua
-- server
local found = exports['rsg-bountyhunter']:CancelBounty(ref)
```
`ref` is the value you passed to `PostBounty`. Removes the poster; a hunter who holds it is told (`poster_cancelled`) and released without a cooldown. Returns `true` if a poster with that ref existed. No `posterClosed` event is sent for a cancel, so refund your own escrow after a `true`. On a full server shutdown sponsored posters still close as `'expired'`.

### Events
| Event | Side | Purpose |
|---|---|---|
| `rsg-bountyhunter:server:registerGang` | server (from client) | Gang netIds for the gang bonus, validated as above |

`startContract` now also carries `props`, `idle`, `alertDistance`, `scenarios` and `ambush`. The board callback returns `level` and `streak`, and every poster has `condition`, `minLevel` and `locked`.

## 8. Troubleshooting
| Problem | Fix |
|---|---|
| Clerk missing | Move within `ClerkSpawnDistance`; check coords |
| Can't accept | Cooldown after abandon/fail, or a job lock |
| Turn-in refused | Target must be within `DeliverRadius` of the office and the hunt long enough |
| Poster gone | Another hunter took it, or the board re-rolled |
| "The sheriff is still verifying the capture" | Turned in too early; wait the seconds shown (the minimum grows with the hideout to office distance) |
| "Something went wrong at the hideout" | The outlaw could not spawn: check the ped models in `Config.Tiers` and the coords in `Config.Hideouts` |
| Board closes by itself | The player died while it was open |
| Player never gets a poster | rsg-reputation not started, honor above `Threshold`, lawman job type, jailed, or on the repost cooldown |
| "The target must be dead, hogtied or cuffed" | Hogtie or cuff the target (or kill them) and keep them at the office; a dead player must not have respawned yet |

## Sponsored posters (server export)

`exports['rsg-bountyhunter']:PostBounty(opts)` lets another resource (rsg-gangs uses it) put a poster on every board. `opts = { ref, reward, sponsor, expireMinutes, targetCitizenid, targetGang, targetName, sponsorGang }`: `ref` is any unique value the caller uses to settle it, `reward` is the alive reward (dead pays the tier's `deadMultiplier`), `sponsor` is shown next to the crime, `expireMinutes` defaults to 360. Without a target the poster is a normal NPC contract. With `targetCitizenid` the hunter must bring in that player; with `targetGang` (an rsg-gangs gang name) any online member of that gang counts. Both follow a moving search area on the hunter's map and are turned in dead, hogtied or cuffed at an office, like reputation bounties. `targetName` is the name shown on the board and `sponsorGang` is the gang that cannot take its own bounty; hunters can never take a bounty on their own gang or on themselves. Gang membership is read from rsg-gangs (`GetPlayerGang`, `GetGangOnlineSources`). Returns the poster id or `nil`.

The caller holds the money in escrow. When the poster ends the server fires `rsg-bountyhunter:server:posterClosed(ref, reason, paid)` (server-only, not callable by clients) with reason `'completed'` (hunter was paid `paid`) or `'expired'` (nobody delivered it). A sponsored poster that is abandoned or failed goes back on the board; sponsored posters are never re-rolled. When rsg-bountyhunter stops or restarts, every sponsored poster (taken or not) is closed with `'expired'` and `paid = 0`, so the caller must refund its escrow. If the hunter could not be paid, `'completed'` is sent with `paid = 0`.

## Reputation bounties

Needs rsg-reputation (optional). Config in `Config.ReputationBounty`, see the README table for every option.

**Posting.** `evaluateRep(src)` runs when rsg-reputation fires `rsg-reputation:server:honorChanged`, 5 seconds after a character loads, and for every online player each `SweepSeconds` (jail, honor decay and cooldown expiry raise no honor event). It reads `exports['rsg-reputation']:GetHonor(src)`:
- no poster and honor <= `Threshold` and eligible: a sponsored poster (tier 3, character name, crime `crime_reputation`, `playerTarget = citizenid`) is added to the board
- poster exists and honor <= `ClearAbove`: an untaken poster's reward is updated
- poster exists and honor > `ClearAbove`, or the player became ineligible (exempt job, jailed): the poster is removed and a hunter holding it is released without a cooldown

Eligibility: not an `ExemptJobTypes` job type, not jailed (`metadata.injail`, when `SkipJailed`), not on the `RepostCooldownMinutes` cooldown. The poster is also removed when the character logs out or disconnects. Reputation posters are kept in memory only, so no database table is added; they are re-created from honor after a restart.

**Hunting.** `accept` rejects your own poster, a target who is no longer online and (with `BlockSameGang`) a member of your own gang. No outlaw is spawned. Every `TrackSeconds` the server sends `client:trackArea` with the target's position plus a fixed random offset inside `TrackRadius`.

**Turn-in.** `turnIn` runs `turnInPlayer`: the target must be online and not jailed, within `DeliverRadius` of the office, the hunt must have lasted `MinHuntSeconds`, and the target must be secured:
- dead: `metadata.isdead` (set by rsg-medic)
- alive: `metadata.ishandcuffed` (rsg-lawman), or hogtied as reported by the target's own client through `rsg-bountyhunter:client:isRestrained`

The contract and poster are removed before the money is paid. The target gets the repost cooldown, the hunter's stats are updated and the normal rsg-reputation `bounty_delivered` action is applied to the hunter.

**Export.** `exports['rsg-bountyhunter']:IsReputationWanted(citizenid)` returns `true` while that character has a reputation poster on the board.

**Trust model.** Everything is decided on the server. The only client-reported fact is "hogtied", asked of the target's own client: a target can only lose by lying, and the hunter cannot influence the answer.

## rsg-reputation integration

`Config.Reputation = { Enabled, Action, Regions }`. After the server has paid the reward in `turnIn`, it calls `exports['rsg-reputation']:ApplyAction(src, Action, region)` where `region = Regions[office.id] or office.id`. The default `saintdenis` office id is mapped to `saint_denis`. The honor and standing amounts live in rsg-reputation's `Config.Actions`. Skipped when rsg-reputation is not started.


Support the Project : https://rexshack.tebex.store/

<!-- BEGIN AUTO-REFERENCE (generated from the code; re-run the generator instead of editing by hand) -->

## Technical reference

Generated from the source of **rsg-bountyhunter 3.5.0**. Names, arguments and defaults below are read straight from the code.

### Dependencies

`rsg-core`, `rsg-target`, `oxmysql`

### Database

Tables: `rsg_bountyhunter`.

Tables are created automatically on start while `Config.AutoDatabase = true` (default). Nothing is ever dropped or overwritten.
For a manual install set `Config.AutoDatabase = false` and import `install.sql` once.

```lua
-- shared/config.lua
Config.AutoDatabase = true -- false = import the SQL file yourself
```

### Configuration

| Option | Default | Notes |
|---|---|---|
| `Config.AutoDatabase` | `true` | build the database tables automatically on start (set false and import the SQL file for a manual install) |
| `Config.Debug` | `false` | prints distance checks to the server console |
| `Config.AllowPushToTalkWhileOpen` | `true` | while the bounty board is open, block game controls but keep push-to-talk working (rsg-voice) |
| `Config.PushToTalkControls` | `table` | controls left enabled while the board is open |
| `Config.RequiredJob` | `nil` | job-lock contracts (checked on the server): 'bountyhunter' or { 'bountyhunter', 'sheriff' }, nil = anyone |
| `Config.MoneyType` | `'cash'` | paid with Player.Functions.AddMoney |
| `Config.BoardSize` | `6` | posters shown on the board at once |
| `Config.RefreshMinutes` | `30` | board re-rolls unclaimed posters this often |
| `Config.ContractMinutes` | `30` | time to bring the target in before the contract expires |
| `Config.WarnMinutes` | `5` | warn the hunter when this many minutes are left |
| `Config.AcceptCooldown` | `120` | seconds before another contract can be taken after abandon/fail/expiry |
| `Config.MinHuntSeconds` | `60` | anti-exploit: minimum time between finding the target and turning it in |
| `Config.MaxTravelSpeed` | `25.0` | anti-exploit: metres per second. The minimum hunt time also grows with the hideout to office distance (distance / this); 0 = off |
| `Config.AbandonCommand` | `'abandonbounty'` | abandon the current contract from anywhere, false to disable |
| `Config.InteractDistance` | `3.0` | rsg-target reach to the clerk |
| `Config.ServerCheckDistance` | `10.0` | server-side radius around the office coords (keep larger than InteractDistance) |
| `Config.DeliverRadius` | `12.0` | target must be within this distance of the office to turn in |
| `Config.ClerkSpawnDistance` | `60.0` | clerk peds only exist while a player is this close |
| `Config.SpawnDistance` | `150.0` | outlaws spawn when the hunter gets this close to the hideout |
| `Config.SearchRadius` | `120.0` | size of the search area blip (hideout is somewhere inside) |
| `Config.TargetBlipDistance` | `60.0` | target gets a bounty blip when the hunter is this close |
| `Config.LeaderboardSize` | `5` |  |
| `Config.LeaderboardCache` | `60` | seconds to cache the leaderboard query |
| `Config.ClerkModel` | `'s_m_m_valdeputy_01'` | data/rdr3_discoveries/peds/peds_list.lua |
| `Config.Offices` | `table` |  |
| `Config.OfficeBlipSprite` | `-693644997` | blip sprite hash: blip_ambient_sheriff (data/rdr3_discoveries/useful_info_from_rpfs/textures/blips/README.md) |
| `Config.Hideouts` | `table` |  |
| `Config.Tiers` | `table` |  |
| `Config.FirstNames` | `{ 'Jebediah', 'Silas', 'Amos', 'Cletus', 'Ezra', 'Horace', 'Virgil', '` | random poster names (proper nouns, not translated) and crimes (locale keys in locales/*.json) |
| `Config.LastNames` | `{ 'Crane', 'Hollister', 'McCready', 'Thorne', 'Pike', 'Vance', 'Dutton` |  |
| `Config.Crimes` | `table` |  |
| `Config.ReputationBounty` | `table` | Reputation bounties (optional): auto-post players whose honor is low; every option is listed in the README |
| `Config.Reputation` | `table` | rsg-reputation integration (optional). Needs the rsg-reputation resource; does nothing when it is not started. |
| `Config.Enabled` | `true` |  |
| `Config.Action` | `'bounty_delivered'` |  |
| `Config.Regions` | `{ saintdenis = 'saint_denis' }` | office id -> rsg-reputation region id (an id that is not listed here is used as it is) |

### Callbacks

| Callback | Side | Arguments | File |
|---|---|---|---|
| `rsg-bountyhunter:server:getBoard` | server | `src, cb, officeId` | `server/server.lua` |
| `rsg-bountyhunter:server:accept` | server | `src, cb, officeId, posterId` | `server/server.lua` |
| `rsg-bountyhunter:server:abandon` | server | `src, cb` | `server/server.lua` |
| `rsg-bountyhunter:server:turnIn` | server | `src, cb, officeId` | `server/server.lua` |
| `rsg-bountyhunter:client:isRestrained` | client | `cb` | `client/client.lua` |

```lua
-- client side
RSGCore.Functions.TriggerCallback('rsg-bountyhunter:server:getBoard', function(result)
    -- use result
end, officeId)
```

### Events

Server events can be fired by any client, so every handler re-validates the player, the arguments and any permission, distance or cooldown on the server. Never add a reward to a handler without those checks.

| Event | Side | Arguments | File |
|---|---|---|---|
| `rsg-bountyhunter:client:startContract` | client | `data` | `client/client.lua` |
| `rsg-bountyhunter:client:endContract` | client | `reason` | `client/client.lua` |
| `rsg-bountyhunter:client:startPlayerContract` | client | `data` | `client/client.lua` |
| `rsg-bountyhunter:client:trackArea` | client | `area` | `client/client.lua` |
| `RSGCore:Client:OnPlayerUnload` | client | `` | `client/client.lua` |
| `rsg-bountyhunter:server:registerTarget` | server | `netId` | `server/server.lua` |

```lua
-- from a client script
TriggerServerEvent('rsg-bountyhunter:server:registerTarget', netId)
-- from a server script
TriggerClientEvent('rsg-bountyhunter:client:startContract', source, data)
```

### Locales

Language files in `locales/`: `de`, `el`, `en`, `es`, `fr`, `ja`, `nl`, `pl`, `pt-br`, `ro`, `ru`, `zh-cn`, `zh-tw`. Set the language with `setr rsg:locale "en"`.

<!-- END AUTO-REFERENCE -->
