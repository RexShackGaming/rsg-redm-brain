# rsg-character

**Version 3.6.3**

Character selection, character creation, clothing stores, wardrobe and spawn selection for **RSG-Core** (RedM).

> Server owners and developers: see **[DOCS.md](DOCS.md)** for the full flow, database layout, security model, exports and how to extend the script.

---

## Features

### Character Select
- In-world select screen: your characters' peds line up at a configurable location, with the camera framing every slot automatically.
- Title header, slot counter, details card for the highlighted character and a key hints bar (hints show when `RSG.AllowPushToTalkWhileOpen` is on).
- Multiple character slots per player license (default **4**, configurable).
- Extra slots can be granted from the database (`/addslot`, store webhooks) as well as by ACE permission.
- Create, play and delete characters. Deleting asks for the character's first name and hides the character for a grace period (default 7 days) before removing it and its skin and outfits; staff can restore it with `/restorechar`.

### Character Creator
- Male / female selection.
- Body: body type (slim, sporty, medium, fat, strong), waist, chest and skin tone.
- Face: eyes, eyelids, eyebrows, nose, mouth, lips, teeth, cheekbones, jaw, ears and chin.
- Hair and beard styles and colours.
- Overlays: scars, freckles, moles, spots, ageing, eye shadow, blush, lipstick and eyeliner, each with colour and opacity.
- Identity form: first name, last name, nationality dropdown and a Day / Month / Year birth date picker (range set in config).
- Names, nationality and birth date are all checked on the server. Names may use accents, apostrophes and hyphens (O'Brien, Mary-Jane); a blocklist and a reserved-name list keep bad names out.
- Starter items given once to each new character.

### Clothing Stores & Wardrobe
- Stores in Valentine, Rhodes, Saint Denis, Blackwater, Strawberry, Armadillo and Tumbleweed, with map blips.
- Clothing split into categories (Head, Shirts & Vests, Belts & Holsters, Coats & Outerwear, Legs, Feet, Hands, Belts & Satchels, Misc Gear).
- Every category has its own cash price; you only pay for items you changed.
- Fitting room runs in a private routing bucket so other players don't see you changing.
- Every purchase is saved as a named outfit (up to **30** per character).
- Wear or delete outfits at a cloakroom or any wardrobe / dresser / armoire prop (via rsg-target). With rsg-wardrobe running, these open its wardrobe menu on the Outfits tab.
- New characters get a protected **Default** outfit that can't be deleted.
- Clothing layers are applied in a fixed order to stop clipping (see [Clothing Order](#clothing-order)).

### Spawn Select
- Card-based spawn screen with an image per location (Valentine, Rhodes, Saint Denis, Blackwater by default).
- New characters pick a spawn; returning characters spawn back where they logged out.

### Other
- `/logout` saves the character and returns to character select (cooldown; blocked while dead, handcuffed, jailed or right after a fight).
- `/loadskin` reloads your appearance if something looks wrong.
- Discord webhook logging: character created, deleted, restored, selected, logout, appearance saved and outfit purchased (rate-limit aware; all off by default).
- Locales: en, de, el, es, fr, ja, nl, pl, pt-br, ro, ru, zh-cn, zh-tw.
- No ox_lib dependency — uses rsg-core notify, callbacks, locales and `require`.
- Exports, events and callbacks for other resources.

---

## Dependencies
- [rsg-core](https://github.com/Rexshack-RedM/rsg-core)
- [oxmysql](https://github.com/Rexshack-RedM/oxmysql)
- [rsg-inventory](https://github.com/Rexshack-RedM/rsg-inventory) (starter items)
- Optional: [rsg-target](https://github.com/Rexshack-RedM/rsg-target) (wardrobe props)
- Optional: [rsg-weather](https://github.com/Rexshack-RedM/rsg-weather) (paused during character select; weather, time and rain are handed back to it when the scene ends)

---

## Installation

1. Download the resource and place the `rsg-character` folder in your resources (e.g. `resources/[rsg]/rsg-character`). Keep the folder name `rsg-character` — NUI image paths use it.
2. Database: the `playerskins`, `playeroutfit`, `playerslots`, `rsg_character_names` and `rsg_character_deleted` tables are **created automatically** on first start (`RSG.AutoDatabase = true`). To install manually instead, set `RSG.AutoDatabase = false` and import `install.sql`.

   On start the script also adds the `is_default` column if it's missing and gives every existing character a **Default** outfit copied from what they're wearing.

3. Add it to `server.cfg` **after** its dependencies:

```cfg
ensure oxmysql
ensure rsg-core
ensure rsg-inventory
ensure rsg-target
ensure rsg-character
```

4. Remove or disable any other multicharacter, appearance or clothing resource (`rsg-multicharacter`, `rsg-appearance`, `rsg-clothing` etc.) so they don't conflict.
5. Set your language (optional, defaults to `en`):

```cfg
setr rsg:locale en
```

6. Edit `shared/config.lua` (paste your Discord webhook URLs, check spawn points and prices), then restart the server.

---

## Configuration

Everything is in `shared/config.lua`.

| Option | Description |
|---|---|
| `RSG.Debug` | Prints extra debug info to the client console. |
| `RSG.SlotRules` | Extra character slots by ACE permission: `{ slots = 6, ace = 'rsgchar.slots6' }`. The highest matching rule wins; empty by default. The larger of this and the database slots applies. |
| `RSG.Slots` | Database slots: `Cap` (hard limit per license), `Permission`, and the command names `Add` (`/addslot`), `Set` (`/setslots`), `Info` (`/charslots`). |
| `RSG.Delete` | `Enabled`, `ConfirmName`, `SoftDelete`, `GraceDays`, `PurgeInterval` (minutes), `Restore` (`/restorechar`), `List` (`/deletedchars`), `Permission`. |
| `RSG.DedupeSkins` | Remove older duplicate `playerskins` rows when adding the unique key (default `true`). |
| `RSG.UniqueNames` | Only one character per first + last name (checked in the creator and again on the server). Default `true`. |
| `RSG.SpawnMenuWithLastLocation` | Show a "Last Location" card in the spawn menu instead of spawning returning characters automatically. Default `false`. |
| `RSG.AdminCommands` | `Enabled`, `Permission`, and the command names for `/charinfo`, `/resetskin`, `/changename`. |
| `RSG.OutfitSharing` | Outfit sharing: `Enabled`, `MaxDistance`, `Cooldown` (s), `AcceptTimeout` (s). |
| `RSG.AutoDatabase` | Create the `playerskins` / `playeroutfit` tables on start (default `true`). Set `false` to import `install.sql` manually. |
| `RSG.AllowPushToTalkWhileOpen` | While a menu/NUI is open, game controls are blocked but push-to-talk keeps working (default `true`). |
| `RSG.PushToTalkControls` | Control hashes that stay enabled while the NUI is open (default `INPUT_PUSH_TO_TALK`). |
| `RSG.MaxCharacterSlots` | Character slots per player license (default `4`). |
| `RSG.Birthdate` | `Min`, `Max` and `Default` birth dates (`YYYY-MM-DD`), plus `GameYear`, `MinAge`, `MaxAge` which narrow the range. Checked on client and server. |
| `RSG.Logout` | `/logout` settings: `Enabled`, `Command`, `Cooldown` (seconds), `BlockWhenDead`, `BlockWhenCuffed`, `BlockWhenJailed`, `CombatCooldown` (seconds, `0` = off). |
| `RSG.NameRules` | `MinLength`, `MaxLength`, `AllowSpaces`, `MaxCapitals`, `ProfanityWords` (whole-name matches), `BlockedSubstrings`, `ReservedNames` (full `first last`, lowercase). `RSG.ProfanityWords` still points at the first list. |
| `RSG.Nationalities` | Locale keys for the nationality dropdown. Names live under `nationalities` in `locales/*.json`. |
| `RSG.StarterItems` | Items given once to a new character: `{ item = 'bread', amount = 2 }`. Unknown items are skipped. |
| `RSG.CharSelectLocation` | `coords` (vector4) where peds line up, `spacing` between them, and `camera` (`back`, `height`, `fov`). |
| `RSG.Webhooks` | One entry per log event: `enabled`, `url`, `name`, `avatar`, `color`. |
| `RSG.SpawnLocations` | Spawn cards: `label`, `coords` (vector4) and `image` (path under `html/`). |
| `RSG.SpawnChecks` | Safety net: anyone who loads within `Radius` of a `badSpawn` point is moved to `moveTo`. |
| `RSG.Prompt` | Control hashes used in the creator (gender, confirm, camera, rotate, zoom). |
| `RSG.OpenKey` / `RSG.Keybind` | Key that opens the clothing store / cloakroom. |
| `RSG.BlipSprite`, `RSG.BlipSpriteCloakRoom`, `RSG.BlipScale` | Map blip settings. |
| `RSG.SetDoorState` | Store door hashes and state (`0` = open, `1` = locked). |
| `RSG.Zones1` | Clothing stores: `blipcoords`, `fittingcoords`, `quitcoords`, `promtcoords`, `showblip`. |
| `RSG.Cloakroom` | Cloakroom (wardrobe) locations, vector3. |
| `RSG.UseRsgWardrobe` | `true`: open the rsg-wardrobe menu when it is running; `false`: always use the built-in outfits menu. |
| `RSG.WardrobeTarget` | rsg-target wardrobe props: `enabled`, `distance`, `icon`, `label`, `models`. |
| `RSG.MenuElements` | Which clothing categories appear in each store menu section. |
| `RSG.Price` | Cash price per clothing category. |

### Adding a spawn location
```lua
{ label = 'Strawberry', coords = vector4(-1790.0, -390.0, 160.3, 0.0), image = 'img/spawn/strawberry.webp' },
```
Put the image in `html/img/spawn/` as a `.webp` file (the only spawn image type listed in `fxmanifest.lua`; add another pattern there to use a different format). To translate the label, add a key under `spawn_locations` in every locale file and use `locale('spawn_locations.strawberry')`. A card with no image shows a placeholder emblem.

### Adding a clothing store
Add an entry to `RSG.Zones1` (stand in the spot and grab coords in-game):
```lua
{
    location = 'annesburg',
    blipcoords    = vector3(x, y, z),       -- map blip
    fittingcoords = vector4(x, y, z, h),    -- where the player stands while changing
    quitcoords    = vector4(x, y, z, h),    -- where they are placed when leaving
    promtcoords   = vector3(x, y, z),       -- where the open prompt shows
    showblip = true
},
```

### Webhooks
Replace the placeholder `https://discord.com/api/webhooks/XXXXXXXX/XXXXXXXX` URLs with your own. All categories are off by default; set `enabled = true` for the ones you fill in. An enabled category without a real URL prints a single console warning instead of erroring.

---

## Usage

### Players
1. **Join the server.** The character select screen opens with your characters lined up.
2. **Choose a slot.** Click a character to play, or an empty slot to create one.
3. **Create.** Pick male or female, shape body and face, choose hair and makeup, then enter your name, nationality and birth date. Use the on-screen prompts to move the camera, rotate and zoom.
   - Names must be 2–20 characters, start with a capital and use letters, apostrophes or hyphens (e.g. `Arthur`, `O'Brien`, `Mary-Jane`).
4. **Spawn.** New characters choose a town from the spawn cards. Existing characters return to where they logged out.
5. **Shop for clothes.** Head to a clothing store blip, stand at the prompt and press the open key. Browse categories, try items on, then pay in cash and name the outfit.
6. **Change outfits.** At a cloakroom or any wardrobe/dresser prop (target it), wear or delete saved outfits.

### Commands (admin)
| Command | Permission | What it does |
|---|---|---|
| `/charinfo [id]` | `RSG.AdminCommands.Permission` | Shows name, citizenid, slot, whether a skin exists and the outfit count. |
| `/resetskin [id]` | same | Deletes the character's appearance (and Default outfit) so the creator opens on their next login (`/logout`). |
| `/changename [id] [first] [last]` | same | Renames a character (same name rules and uniqueness check as the creator). |
| `/restorechar [citizenid]` | `RSG.Delete.Permission` | Brings a deleted character back into a free slot while it is still in the grace period. |
| `/deletedchars [id]` | same | Lists characters waiting for deletion (of an online player's license, or all of them). |
| `/addslot [id] [amount]` | `RSG.Slots.Permission` | Adds extra character slots to a player's license. |
| `/setslots [id] [extra]` | same | Sets the player's extra slots to an exact number. |
| `/charslots [id]` | same | Shows extra and total slots. |

Use `add_ace group.admin rsgchar.slots6 allow`-style ACE entries to unlock extra slots from `RSG.SlotRules`, or grant slots with `/addslot` (stored in the database, no restart needed). Command names are set in `RSG.Slots` and `RSG.Delete`.

### Commands
| Command | Description |
|---|---|
| `/logout` | Saves your character and returns you to character select. Has a cooldown and is blocked while dead, downed, handcuffed, jailed or right after taking damage or firing a weapon. |
| `/loadskin` | Reloads your saved skin and clothing. Blocked while dead, cuffed, hogtied, lassoed, dragged, ragdolled, falling or jailed. |

---

## Clothing Order

RedM draws clothing in layers, so the order items go on matters (coat before shirt = clipping). rsg-character always applies clothing in a fixed order:

1. **Base body** — bare upper/lower body for your skin tone and body type, wherever no clothing covers it.
2. **Clothing in layer order** — inner → middle → outer → equipment & accessories.
3. **Unknown categories last**, alphabetically.

| Layer | Categories |
|---|---|
| 1. Inner | `pants`, `skirts`, `boots`, `shirts_full` |
| 2. Middle | `vests`, `suspenders`, `chaps`, `spats`, `boot_accessories`, `leg_attachments` |
| 3. Outer | `coats`, `coats_closed`, `ponchos`, `cloaks`, `aprons`, `armor`, `neckwear`, `neckties`, `gloves`, `gauntlets` |
| 4. Equipment & accessories | `gunbelts`, holsters, `loadouts`, ammo, `satchels`, `belts`, `belt_buckles`, talismans, `badges`, `accessories`, jewellery, `masks`, `eyewear`, `hats` |

Change it with the `CLOTHING_ORDER` table at the top of `client/clothes.lua` (later = drawn on top). See [DOCS.md](DOCS.md#clothing-order) for details.

---

## For developers

Full API reference with examples: [DOCS.md, section 11](DOCS.md#11-developer-api).

Quick reference — full details in [DOCS.md](DOCS.md).

```lua
-- get the logged-in character's appearance (server callback)
local data = RSGCore.Functions.AwaitCallback('rsg-character:server:getAppearance')
-- data = { skin = {...}, clothes = {...} } or nil

-- reload the local player's saved skin + clothes (client)
exports['rsg-character']:ApplySkin()

-- apply a skin/clothes table to any ped (client)
exports['rsg-character']:ApplySkinMultiChar(skinData, ped, clothesData)

-- is the player in the clothing store? (client)
local busy = exports['rsg-character']:IsCothingActive()
```

---

## Changelog

See [CHANGELOG.md](CHANGELOG.md) for the full history. Latest: **3.4.0** - safer character deletion with a grace period and restore, database-driven extra slots, tougher `/logout` rules, better name rules and database indexes.

---

## Credits
- RexShack / RSG Framework

## Support
If you enjoy this script, you can support development here: https://buymeacoffee.com/rexshack

## License

GNU General Public License v3.0 or later (GPL-3.0-or-later). See [LICENSE](LICENSE).
