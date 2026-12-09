# rsg-railroad — Railroad Company Management System

Advanced train management system for RedM (rsg-core). Buy railroad companies, hire drivers, manage trains, run missions, and build a railroad empire.

---

## Features

### 🏢 Company Ownership
- **Buy a Railroad Company** — 4 companies available across the map ($50,000 each, configurable)
- **Rename Your Company** — Custom company names shown on UI
- **Cash Register** — Mission earnings split between driver and company fund
- **Withdraw Funds** — Owner can withdraw from the company cash register
- **Sell Company** — Sell back with refund + remaining cash register balance

### 👥 Employee System
- **Apply as Driver** — Players apply at any company station
- **Approve / Reject** — Owner reviews applications from the management panel
- **Fire Drivers** — Remove underperforming employees
- **Real-time Notifications** — Driver gets notified when approved/rejected/fired
- **Owner gets notified** when a new application is submitted

### 🚆 Train Fleet
- **30+ Preconfigured Trains** — Across 4 companies (Lemoyne Central, Heartlands Express, Cumberland & Western, New Austin Rail Co.)
- **Rank-Gated Access** — Drivers earn XP to unlock better trains (Brakeman → Foreman)
- **Deploy at Any Station** — Forward or reverse direction
- **Trains Start at 50%** fuel, water, and condition

### 🎮 Train Controls
- **Native RDR3 Controls** — L SHIFT accelerate, L CTRL brake/reverse, Left Mouse bell, G whistle
- **Cruise Control** — R for forward cruise, B for reverse. Train maintains speed hands-free
- **Cruise Continues When Leaving Seat** — Set cruise and walk around while the train moves
- **Emergency Brake** — X key for gradual stop
- **Track Switching** — Q key toggles between main and alternate routes
- **Engine Toggle** — via rsg-target menu on the train

### 📋 Train HUD
- **Mini Clipboard UI** — Matches the station menu style, positioned top-left
- **Live Gauges** — Speed, fuel, water, condition with colored bars
- **Status Info** — Engine, cruise, junction, nearest station
- **Mission Tracker** — Shows active mission type and destination
- **Toggle with [ key** — Hide/show the HUD while driving

### 🔧 Train Maintenance (rsg-target)
- **Add Coal** (+10% fuel per `resource_coal`, with shoveling animation)
- **Fill Water** (+10% per `fullbucket`, with pouring animation)
- **Oil & Repair** (+10% condition per oilcan item, with repair animation)
- **Check Condition** — NUI panel showing all stats with visual bars
- **Start/Stop Engine** — Toggle engine from outside the train
- **Send to Yard** — Despawn train, saves state

### 📦 Missions
- **One-Click Job Requests** — Just click "Start a Delivery Job" or "Start a Maintenance Job", no need to browse or pick a destination
- **Auto-Routed Job Chains** — Each job strings together multiple stops (3 by default); the script always sends you to the closest unvisited stop for the next leg
- **Cargo Delivery** — Transport goods between stations with blip guidance
- **Passenger Service** — NPCs board at stations; ticket revenue is paid when you stop at the next station
- **Rail Maintenance** — Travel to repair locations with progress bar
- **Distance Notifications** — "Approaching destination", "You have arrived"
- **Live Job Progress** — Train HUD shows the current leg (e.g. "Delivery (2/3)") until the whole job is complete
- **Company Pay** — Mission pay goes into the company cash register after each completed stop
- **Passenger Split** — Ticket revenue is split between driver and company (`Config.PassengerSystem.CompanyShare`)

### 🏪 Company Supply Store
- **Owner Stocks Supplies** — Add `resource_coal`, `fullbucket`, `oilcan` from personal inventory
- **Drivers Take for Free** — Employees access supplies at any company station
- **Per-Company Isolation** — Company A supplies are separate from Company B
- **Stock Tracking** — Owner sees current quantities

### 📊 Progression System
- **5 Ranks** — Brakeman → Fireman → Engineer → Conductor → Foreman
- **XP from Missions** — Complete deliveries to level up
- **Rank-Up Rewards** — Cash bonuses on promotion
- **Railwayman Milestones** — Personal achievement rewards

### 🎫 Train Tickets
- Boarding a train you are not driving uses one `trainticket` (price goes to the nearest company's register)
- No ticket? You're charged the on-board markup (`Config.MarkupPrice`); no cash = thrown off the train
- Company owners ride free, drivers are never charged on their own train

### 🔔 All Notifications via rsg-core
- Consistent notification style across all actions

### 🔒 Server-Side Validation
- All money and items are handled on the server only, with reasons passed to rsg-core/rsg-inventory logs
- Mission payouts require a train out and the player's **server-side position** at the destination
- Passenger revenue requires a train out, a real station nearby, a cooldown and a different station each stop
- Cash register withdrawals, supply taking, train/company sales are atomic (no double-spend by spamming)
- Buying/selling trains and companies, renaming, withdrawing, hiring/firing, supplies and upgrades all require the player to be **at a company station** (checked with the server-side position)
- Mission payouts only count for a leg the server saw start, after a minimum travel time (`Config.Missions.MinLegSeconds`), once per leg
- Mileage credit is capped by how far the train could physically travel since the last report; the parking station is taken from the player's real position
- Discord webhook URLs live in `server/sv_config.lua` and are never sent to players; the cash register balance is only returned to the company owner
- Owners can only approve/reject/fire employees of their own company; employee & supply lists are role-gated

### 🌍 Full Configuration
- Company purchase price, mission pay split, fuel/water/condition rates
- Train speeds, costs, ranks, upgrade tiers
- Station locations, delivery destinations, mission types
- All configurable in a single `config.lua`

---

## Dependencies

- [rsg-core](https://github.com/Rexshack-RedM/rsg-core)
- [rsg-inventory](https://github.com/Rexshack-RedM/rsg-inventory)
- [rsg-target](https://github.com/Rexshack-RedM/rsg-target)
- [oxmysql](https://github.com/overextended/oxmysql)

---

## Installation

1. **Items** — Add items from `install/shared_items.lua` to your `rsg-core/shared/items.lua` (`oilcan`, `trainticket`; `resource_coal` and `fullbucket` are included commented-out in case your server doesn't have them)
2. **Item Images** — Copy the images from `install/images/` into `rsg-inventory/html/images/`
3. **Resource** — Place `rsg-railroad` in your resources folder
4. **Server Config** — Add to `server.cfg`:
   ```
   ensure rsg-railroad
   ```
   (After rsg-core, rsg-inventory, rsg-target, oxmysql). OneSync must be enabled (RedM default) — the server reads player positions to validate payouts.
5. **Restart** your server

**Discord webhooks (optional):** paste your URLs into `server/sv_config.lua` (server-only, never sent to clients). Do not add them to `shared/config.lua`.

**Database:** No manual step needed. The resource automatically creates/verifies all of its MySQL tables (defined in `server/database.lua`) the first time it starts, and every restart after that — it's safe to run repeatedly since it only creates tables that don't already exist. Watch your server console on first boot for:

```
[rsg-railroad] Database tables verified/created successfully (7 statements).
```

If you'd rather import the SQL file yourself (e.g. you don't want the resource's MySQL user to need `CREATE TABLE` rights), set `Config.AutoInstallDatabase = false` in `shared/config.lua` and run `install/rsg_railroad_full.sql` manually as before.

---

## Configuration

All settings are in `shared/config.lua`:

| Setting | Default | Description |
|---------|---------|-------------|
| CompanyPurchasePrice | $50,000 | Cost to buy a railroad company |
| CompanySellPercent | 0.50 | Share of purchase price refunded on sale (plus register balance) |
| TicketItem / TicketPrice / MarkupPrice | trainticket / $20 / $25 | Passenger ticket item, value paid to the company, and on-board price without a ticket |
| PassengerSystem.CompanyShare | 0.50 | Company share of passenger ticket revenue |
| Fuel / Water / Condition `.item` | resource_coal / fullbucket / oilcan | Maintenance items |
| MaxTrainsPerPlayer | 5 | Max personally owned trains |
| ServerInteractRadius | 25.0 | Server-side: how close (m) to a company station a player must be for buy/sell/manage actions |
| Missions.MinLegSeconds | 20 | Minimum seconds between a mission leg starting and its payout being accepted |
| TrainRobbery.CompanyCooldown | 600 | Seconds before the same company's register can be robbed again (robbery is off by default) |
| TrainDespawnDist | 250 | Distance before train auto-recalls |
| Missions.delivery.jobLegs | 3 | Number of stops chained together in a Delivery Job |
| Missions.maintenance.jobLegs | 3 | Number of stops chained together in a Maintenance Job |

---

## Usage

### As a Company Owner
1. Go to any train station → Hold G → "Buy Company"
2. Purchase the company for $50,000
3. Go to "Company Trains" tab → Select a train → Deploy
4. Manage drivers from "Manage Drivers" tab
5. Stock supplies from "Supplies" tab
6. Withdraw earnings from "My Company" tab

### As a Driver
1. Go to a station owned by a company → Hold G → "Apply as Driver"
2. Wait for owner to approve your application
3. Once approved: access Company Trains, Supplies, and Missions
4. Complete missions to earn money and XP
5. Rank up to unlock better trains

---

## Languages

This resource uses rsg-core's locale system (`@rsg-core/shared/locale.lua`) — ox_lib is not required. Translations are provided for:

| Code | Language |
|------|----------|
| en | English (default) |
| de | German |
| el | Greek |
| es | Spanish |
| fr | French |
| ja | Japanese |
| nl | Dutch |
| pl | Polish |
| pt-br | Portuguese (Brazil) |
| ro | Romanian |
| ru | Russian |
| zh-cn | Chinese (Simplified) |
| zh-tw | Chinese (Traditional) |

To change the language, set the `rsg:locale` convar in your `server.cfg` (falls back to `ox:locale`, then `en`; read by rsg-core and this resource's NUI) before this resource starts, e.g.:

```
setr rsg:locale de
```

If the selected language's file is missing, or a key hasn't been translated, the resource automatically falls back to `locales/en.json`. To add or edit a language, copy `locales/en.json`, translate the values (never the keys), and save it as `locales/<code>.json`.

---

## Push-to-Talk While UI Is Open

`Config.AllowPushToTalkWhileOpen = true` (default) keeps rsg-voice push-to-talk working while any rsg-railroad NUI is open; all other game controls are blocked. Extra controls can be whitelisted in `Config.PushToTalkControls`.

---

## Changelog

### 3.3.0
- **Driver wages:** the owner sets a wage share (0 to `Config.DriverWages.MaxPercent`) in the station owner panel. Drivers receive that share of every mission's pay in cash; the rest goes to the company register. New column `wage_percent` is added automatically to existing databases (or via `install/rsg_railroad_full.sql`).
- New config block `Config.DriverWages` (`Enabled`, `DefaultPercent`, `MaxPercent`, `OwnerEarnsWage`).
- **Telegram notices:** the owner gets an rsg-telegram message when a driver applies and when a supply item runs low (`Config.Telegram`). Needs `rsg-telegram` running; skipped silently otherwise.
- **Weather speed caps:** `Config.WeatherSpeedCaps` multiplies the train's max speed by weather (via rsg-weather `getWeather`). Off if rsg-weather isn't running.
- **Train robbery now works end to end:** `client/train_robbery.lua` is loaded and `Config.TrainRobbery.Enabled` is on. Outlaw models are real peds from rdr3_discoveries (`g_m_m_unibanditos_01`, `g_m_m_uniduster_01`, `g_m_m_unicriminals_01`). Added the engine-pressure HUD, a "Repair Engine Pressure" train target, the engine start block while pressure recovers, and the robbery speed cap. Outlaws now spawn on the ground, mount properly, and use a hostile relationship group. Ambient robberies only spawn for trains near the player.
- **Robbery server checks:** a robbery must be announced with `rsg-railroad:robberyStarted` (server checks company role, active train, station safe zone, per-player cooldown) before it can pay out or be defeated, and each announcement resolves once, at least `MinSeconds` later.

### 3.2.1
- **Security:** mission payouts need a server-tracked leg (`rsg-railroad:missionLegStarted`) and a minimum travel time, so `completeMission` can no longer be replayed from a destination for free pay/XP
- **Security:** buy/sell train, buy/sell/rename company, withdraw, hire/fire, supplies and upgrades now require the player to be at a station (server-side position); deploying a train requires being at a station with a known train model
- **Security:** webhook URLs moved to `server/sv_config.lua` (they were in the shared config, which is downloaded by every client); cash register balance only returned to the owner; robbery events ignored while `Config.TrainRobbery.Enabled` is false, with a per-company cooldown when enabled
- **Security:** mileage credit capped by time and train speed; parking station taken from the player's real position; milestone rewards claimed atomically (`INSERT IGNORE`)
- **Fixes:** Reverse Direction no longer resets a train to a blank id-0 record (lost company upgrades and, for personal trains, saving/parking); drivers of rank Engineer+ can now buy upgrades (the check read an employee rank column that was never updated); selling a company now also clears its upgrades; company trains no longer send pointless state/mileage syncs
- **Performance:** train state sync authorises from a cache filled at deploy time instead of a database SELECT per event
- **Cleanup:** removed unused `GetRSGCore`, `ToggleAmbientTrackSwitches`, the `getAllOwnedCompanies` callback, six dead config options (`HUDKeybind`, `MaxTrainsPerCompany`, `SellBackPercent`, `NotifyRadius`, `StationBlipHash`, `MissionPaySplit`) and 95 unused locale keys; 16 untranslated storage/preview keys added to all languages; new key `not_at_station`

### 3.2.0
- Removed the ox_lib dependency: callbacks, notifications, progress bars, text UI and locales now use rsg-core
- Train condition report, train locations and storage put-away confirm now use the resource's own NUI (replaced ox_lib context menu / alert dialog)
- Switched ox_target to rsg-target
- Language convar is now `rsg:locale` (still reads `ox:locale` as a fallback)
- Push-to-talk works while the NUI is open (`Config.AllowPushToTalkWhileOpen`)

### 2.1.0
- **Security:** ticket check no longer pays the company register on every call (ticket is now consumed on boarding); mission completion checks server-side position and an active train; passenger revenue checks station proximity, a 30 s cooldown and a new station each stop; robbery-defeat XP is rate-limited and role-checked
- **Security:** atomic register withdrawals, supply taking, train/company sales (no double payouts); company purchase race refunds the loser; owners can no longer approve/fire employees of other companies; maintenance item is chosen by the server, not the client; train data/employee/supply callbacks are role-gated
- **Fixes:** drivers/employees were charged a ticket when boarding their own train; rejected applicants could never re-apply; `install/shared_items.lua` item names now match the config; model loading no longer hangs forever on an invalid model; duplicate passenger-pay notification removed; ambient train can only be released by the client running it
- **UI:** restyled to the standard RDR2 leather & gold (monochrome) theme — fixed the broken divider glyph, gold hover borders, no vignette, and a themed confirm dialog before selling a company or firing a driver (Esc cancels)
- **Cleanup:** removed unused events/callbacks (`refuelTrain`, `refillWater`, `repairTrain`, `joinCompany`, `getCompanyData`, sync events), unused functions (`AddDriverXP`, `GetPlayerCompanyRank`, `DB.UpdateUpgrade`) and the unused `npc_transport` branch; shared server helpers (`GetCompanyRole`, `NotifyPlayer`, `CompanyLabel`); items go through rsg-inventory exports

---

## Support

RSG Discord

Credit : Mack
