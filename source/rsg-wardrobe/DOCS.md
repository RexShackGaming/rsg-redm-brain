# rsg-wardrobe 3.2.0 - Technical Documentation

## Summary
Clothing toggles, a wardrobe menu, saved outfits, outfit items and clothing care for players, built on the clothing stored by rsg-character. Outfit data is only ever read and written on the server; the client sends ids and slot numbers.

| | |
|---|---|
| Version | 3.2.0 |
| Dependencies | rsg-core, rsg-character, rsg-inventory, oxmysql |
| Optional | rsg-character 3.5.0+ (needed for Share, furniture opening this menu and the `/wardrobe` proximity check), rsg-medic (keeps removed items off after revive), rsg-weapons (props removed on undress) |
| Database tables | None of its own; uses `playerskins` and `playeroutfit` |
| Exports | 3 server, 6 client |
| Commands | `/wardrobe`, `/undress`, `/dress`, 33 slot toggles, `/hattip`, `/brushoff`, `/dryoff` |
| Interface | NUI (Clothing, Outfits, Care tabs) |

## Contents
1. [Installation](#1-installation)
2. [Architecture](#2-architecture)
3. [How it works](#3-how-it-works)
4. [Configuration](#4-configuration)
5. [Items and commands](#5-items-and-commands)
6. [Exports](#6-exports)
7. [Events and callbacks](#7-events-and-callbacks)
8. [Data and database](#8-data-and-database)
9. [Security](#9-security)
10. [Integration examples](#10-integration-examples)
11. [Localisation](#11-localisation)
12. [Server owner how-tos](#12-server-owner-how-tos)
13. [Troubleshooting](#13-troubleshooting)
14. [Known limitations](#14-known-limitations)

## 1. Installation
1. Start order: `ensure rsg-core`, `rsg-inventory`, `rsg-character`, then `ensure rsg-wardrobe`.
2. Add the item to `rsg-core/shared/items.lua`:
```lua
outfit_bundle = { name = 'outfit_bundle', label = 'Packed Outfit', weight = 500, type = 'item', image = 'outfit_bundle.png', unique = true, useable = true, shouldClose = true, description = 'A folded set of clothes. Use it to change into this outfit.', category = 'clothing' },
```
3. Put `outfit_bundle.png` in `rsg-inventory/html/images/`.
4. Database: nothing to import. rsg-character creates the tables used here.

## 2. Architecture
| File | Side | Purpose |
|---|---|---|
| `fxmanifest.lua` | shared | Manifest; locales via `@rsg-core/shared/locale.lua` |
| `shared/config.lua` | shared | Options, clothing slots, skin colour table |
| `server/server.lua` | server | Commands, checks, saved outfits, outfit items, server exports |
| `server/versionchecker.lua` | server | Checks GitHub for a newer version |
| `client/client.lua` | client | Toggle logic, natives, bare body re-apply, hat anim, revive re-apply, client exports |
| `client/menu.lua` | client | NUI bridge and clothing care |
| `html/` | NUI | `index.html`, `style.css`, `app.js` |
| `locales/*.json` | shared | Player-facing text |

## 3. How it works
**Toggles.** Command or menu click: the server checks permission and cooldown, then the client removes the item and remembers its hash so the next toggle restores it. When clothing is removed the bare upper or lower body is re-applied from rsg-character's `GetBodyComponents()` using `body_size` and `skin_tone` from `playerskins.skin`. Removing pants also removes boots.

**Saved outfits.** Save copies `playerskins.clothes` into `playeroutfit`. Wear copies it back and dresses the player. The Default outfit can't be deleted or renamed. Rename updates the row's name and, if that outfit is worn, the remembered worn name. A packed outfit must be returned before it can be renamed.

**Opening.** `/wardrobe` opens the Clothing tab. With `RequireWardrobe`, the server sends `openFromCommand` and the client checks for a cloakroom or a listed prop within `RequireDistance` (lists from `GetWardrobeLocations()`); if the export is unavailable the menu stays closed. The `OpenWardrobe` export is not restricted. rsg-character 3.5.0+ sends furniture and cloakroom use to `rsg-wardrobe:client:openMenu` with `'outfits'`. That route is a client event, so the `/wardrobe` ACE check isn't run when opening; menu actions are still checked on the server.

**Sharing.** Share is shown when `exports['rsg-character']:GetOutfitSharing()` returns an enabled config. The client finds the closest player within `MaxDistance` and sends `rsg-character:server:ShareOutfit`; rsg-character does all server checks and asks the receiver to accept.

**Outfit items.**
| State | Stored in | Actions |
|---|---|---|
| In wardrobe | `playeroutfit` row | Wear, Pack, Delete |
| Packed | `outfit_bundle` item info | Use (swap with the worn outfit), Return |

- Pack: check space, delete the row (only the request that deletes it continues), add the item, save the player. If adding the item fails, the row is inserted again.
- Use: permission, jail, dead, last stand, handcuff and cooldown checks; re-read the item; check owner and body type. If already wearing it, nothing changes. Otherwise the item info is replaced with the current `playerskins.clothes` (new uid; name from the matching saved outfit, else the remembered worn name, else "Previous outfit"), the packed clothes become current, a matching non-Default saved row is deleted, the player is saved and dressed. With no current clothes the item is left unchanged.
- Wear (menu): when outfit items are enabled and the current look is in no saved row or usable carried item, it is saved first under the same naming rule. If the wardrobe is full or the save fails, the change is refused.
- Return: check slot and uid, owner, body type and `MaxOutfits`; remove the item, insert the row, save the player. If the insert fails the item is given back.
- A per-character lock allows one of use, pack, return or wear at a time.
- The worn outfit's name is kept in character metadata `wardrobeworn = { name, clothes }`, set on Wear, item use, and when the worn outfit is packed. It is only used if its clothes match what is worn.
- Returning clothes identical to the Default outfit only removes the item.
- Outfits are matched by comparing clothing data.
- A returned outfit gets a new row id.
- A packed outfit no longer counts towards the saved outfit limit.

## 4. Configuration
| Option | Default | Description |
|---|---|---|
| `Config.RequiredPermission` | `''` | ACE name (`command.<name>`); empty = everyone |
| `Config.CommandCooldown` | `750` | ms between wardrobe actions per player |
| `Config.KeepRemovedOnRevive` | `true` | Re-remove toggled-off items after an rsg-medic revive |
| `Config.Menu.Command` | `'wardrobe'` | Menu command |
| `Config.Menu.RequireWardrobe` | `true` | `/wardrobe` needs a nearby wardrobe or cloakroom |
| `Config.Menu.RequireDistance` | `2.5` | Metres |
| `Config.Outfits.Enabled` | `true` | Saved outfits |
| `Config.Outfits.MaxOutfits` | `30` | Saved outfits per character, excluding Default |
| `Config.OutfitItem.Enabled` | `true` | Outfit items (packing also needs saved outfits) |
| `Config.OutfitItem.Item` | `'outfit_bundle'` | Item name |
| `Config.OutfitItem.OwnerOnly` | `true` | Only the packer can wear or return |
| `Config.OutfitItem.UseCooldown` | `5000` | ms between changes from an item |
| `Config.HatAnimation.Enabled` | `true` | Animate hat on/off |
| `Config.HatAnimation.Anim` | `dict`, `clip`, `duration = 2200` | Hat animation |
| `Config.HatAnimation.SwapAt` | `900` | ms into the anim when the hat swaps |
| `Config.HatAnimation.FinishAfter` | `700` | ms to finish after the swap |
| `Config.HatAnimation.TipEmote` | `'KIT_EMOTE_GREET_HAT_TIP_1'` | Hat tip emote |
| `Config.HatAnimation.TipCommand` | `'hattip'` | `false` disables |
| `Config.Care.Enabled` | `true` | Care tab and commands |
| `Config.Care.BrushCommand` | `'brushoff'` | Brush command |
| `Config.Care.DryCommand` | `'dryoff'` | Dry command |
| `Config.Care.BrushClearsBlood` | `true` | Brushing also clears blood |
| `Config.Care.BrushAnim` / `DryAnim` | see config | Care animations |
| `Config.ClothingComponents` | list | `name`, rsg-character cache key `comps`, state key `data`, category `hash` (`0` = shirt style) |
| `Config.SkinColours` | list | `body`, `colour`, `index` for bare body parts |

## 5. Items and commands
| Item | Usable | Consumed | Metadata |
|---|---|---|---|
| `outfit_bundle` (`Config.OutfitItem.Item`) | Yes | No | `outfit`, `bundle` (section 8) |

| Command | Action |
|---|---|
| `/wardrobe` | Open the menu |
| `/undress`, `/dress` | Remove everything / wear saved clothes (blocked in jail) |
| `/hat` `/shirt` `/pants` `/boots` `/coat` `/closedcoat` `/gloves` `/poncho` `/vest` `/sleeve` `/collar1` `/collar2` | Slot toggles |
| `/eyewear` `/belt` `/cloak` `/chaps` `/mask` `/neckwear` `/accessories` `/gauntlets` `/neckties` `/loadouts` `/suspenders` | Slot toggles |
| `/satchels` `/gunbelt` `/buckle` `/skirt` `/armor` `/hairaccessories` `/leftring` `/rightring` `/leftholster` `/rightholster` | Slot toggles |
| `/hattip`, `/brushoff`, `/dryoff` | Care actions (client commands, no permission check) |

All other commands use `Config.RequiredPermission`. There are no keybinds or targets.

## 6. Exports
### Server (no permission checks)
| Signature | Returns | Notes |
|---|---|---|
| `TogglePlayerClothing(source, name)` | nothing | Toggle one slot |
| `RemovePlayerClothing(source)` | nothing | Strip all clothing |
| `DressPlayer(source)` | nothing | Apply saved `playerskins.clothes` |

```lua
exports['rsg-wardrobe']:TogglePlayerClothing(src, 'hat')
exports['rsg-wardrobe']:RemovePlayerClothing(src)
exports['rsg-wardrobe']:DressPlayer(src)
```

### Client
| Signature | Returns |
|---|---|
| `ToggleClothing(name)` | nothing |
| `RemoveAllClothing()` | nothing |
| `IsWearing(name)` | truthy when worn; `false` for unknown or shirt style slots |
| `GetClothingState()` | `{ { name, worn, removed, available }, ... }` |
| `OpenWardrobe()` | nothing |
| `CleanClothes()` | nothing; clears dirt and wetness |

```lua
exports['rsg-wardrobe']:ToggleClothing('masks')
exports['rsg-wardrobe']:RemoveAllClothing()
local wearing = exports['rsg-wardrobe']:IsWearing('masks')
local slots = exports['rsg-wardrobe']:GetClothingState()
exports['rsg-wardrobe']:OpenWardrobe()
exports['rsg-wardrobe']:CleanClothes()
```

## 7. Events and callbacks
Events and callbacks here are internal. Other resources should use the exports.

| Name | Direction | Arguments / returns | Server checks |
|---|---|---|---|
| `rsg-wardrobe:client:openFromCommand` | to client | none; proximity check, then `openMenu` | |
| `rsg-wardrobe:client:openMenu` | to client | optional tab (`'outfits'`) | |
| `rsg-wardrobe:client:OnOffClothing` | to client | slot name | |
| `rsg-wardrobe:client:removeAllClothing` | to client | none | |
| `rsg-wardrobe:client:dress` | to client | clothes table | |
| `rsg-wardrobe:server:toggle` | to server | slot name | valid slot, ACE, cooldown |
| `rsg-wardrobe:server:undress` / `:dress` | to server | none | ACE, jail, cooldown |
| `rsg-wardrobe:server:getPlayerSkin` | callback | returns skin JSON | own character |
| `rsg-wardrobe:server:getOutfits` | callback | `{ id, name, is_default }[]` | own character |
| `rsg-wardrobe:server:saveOutfit` | callback | name, returns boolean | ACE, jail, cooldown, limit |
| `rsg-wardrobe:server:wearOutfit` | callback | id, returns boolean | ACE, jail, cooldown, ownership |
| `rsg-wardrobe:server:deleteOutfit` | callback | id, returns boolean | ACE, cooldown, ownership, not Default |
| `rsg-wardrobe:server:renameOutfit` | callback | id, name, returns boolean | ACE, cooldown, ownership, not Default, name cleaned |
| `rsg-wardrobe:server:packOutfit` | callback | id, returns boolean | ACE, jail, cooldown, ownership, not Default, space |
| `rsg-wardrobe:server:returnOutfit` | callback | slot, uid, returns boolean | ACE, jail, cooldown, item, owner, body type, limit |
| `rsg-wardrobe:server:getPackedOutfits` | callback | `{ slot, uid, name, mine }[]` | ACE; own inventory |

NUI callbacks: `close`, `toggle`, `undress`, `dress`, `getOutfits`, `saveOutfit`, `wearOutfit`, `deleteOutfit`, `getPackedOutfits`, `packOutfit`, `returnOutfit`, `shareOutfit`, `renameOutfit`, `care` (`brush`, `dry`, `hattip`). NUI messages: `open`, `state`, `close`.

Listens to `RSGCore:Client:OnPlayerLoaded`, `rsg-character:client:ApplyClothes` (resets remembered items) and `rsg-medic:client:revive`. Triggers `rsg-weapons:server:RemoveAllObjects` when undressing.

## 8. Data and database
Outfit item info:
```lua
{
    outfit = 'Sunday best',        -- shown in the inventory tooltip
    bundle = {                     -- nested, so not shown in the tooltip
        uid = '<time>-<random>',
        owner = '<citizenid>',
        body = 0,                  -- charinfo.gender
        clothes = '<json>',        -- same format as playeroutfit.clothes
    },
}
```
| Table | Columns used | Use |
|---|---|---|
| `playerskins` | `citizenid`, `skin`, `clothes` | Read; `clothes` updated when wearing an outfit or using an item |
| `playeroutfit` | `id`, `citizenid`, `name`, `clothes`, `is_default` | Read, insert, update name, delete |

| What | Where | Lifetime |
|---|---|---|
| Worn outfit name | Player metadata `wardrobeworn` | Saved with the character |
| Saved outfits | `playeroutfit` | Permanent |
| Packed outfits | Item info, saved with the inventory it is in | As long as the item exists |
| Current outfit | `playerskins.clothes` | Permanent |
| Removed items and `wardrobeRemoved` state bag | Client memory / replicated state | Until relog, outfit change or undress |

## 9. Security
- No money is handled.
- Slot names are checked against the server's list.
- Saving copies server data only, so the client can't create clothing.
- Outfit rows are only touched with the caller's `citizenid`.
- The client never sends or receives clothing data for packed outfits; item info is read from the server inventory. rsg-inventory does sync item info to the holder's client as part of their inventory.
- Pack and return are protected against double requests by the lock, the row delete check and the uid check.
- `OwnerOnly = true` stops pack, wear, re-save being used to hand free clothing to other players.
- Names are limited to 40 characters with control characters and `<>` removed; the NUI escapes them.
- Server exports have no permission checks. Calling resources must do their own.
- Other resources that edit item info can change what an outfit item contains.

## 10. Integration examples
```lua
-- client: open the wardrobe from an rsg-target option (placeholder zone coords)
exports['rsg-target']:addSphereZone({
    coords = vector3(0.0, 0.0, 0.0), radius = 1.0,
    options = {{ name = 'my_wardrobe', icon = 'fa-solid fa-shirt', label = 'Wardrobe', distance = 2.0,
        onSelect = function() exports['rsg-wardrobe']:OpenWardrobe() end }},
})

-- any side: which slots a player has taken off
local removed = Player(src).state.wardrobeRemoved
```

## 11. Localisation
`cs`, `de`, `el`, `en`, `es`, `fr`, `it`, `ja`, `nl`, `pl`, `pt-br`, `ro`, `ru`, `zh-cn`, `zh-tw`. Set with `setr rsg:locale de`. The item label and description come from `items.lua` and are not translated here.

## 12. Server owner how-tos
- **Restrict to a group:** `Config.RequiredPermission = 'wardrobe'` and `add_ace group.vip command.wardrobe allow`. This also applies to outfit items.
- **Turn off outfit items:** `Config.OutfitItem.Enabled = false`. Ask players to return packed outfits first, or they can't use or return them.
- **Allow trading outfits:** `Config.OutfitItem.OwnerOnly = false`. The body type must still match. Read section 14 first.
- **Rename the tooltip label:** add an `info_outfit` key to rsg-inventory's locale files.
- **Allow `/wardrobe` anywhere:** `Config.Menu.RequireWardrobe = false`.
- **Add wardrobe furniture or spots:** edit `RSG.WardrobeTarget.models` or `RSG.Cloakroom` in rsg-character.
- **Turn off sharing or change its distance:** edit `RSG.OutfitSharing` in rsg-character.
- **Keep the old furniture menu:** `RSG.UseRsgWardrobe = false` in rsg-character.
- **Open from another script:** `exports['rsg-wardrobe']:OpenWardrobe()`.
- **Change language:** `setr rsg:locale fr`.

## 13. Troubleshooting
| Problem | Cause / fix |
|---|---|
| Console says the outfit item is missing | Add it to `items.lua` and restart the server |
| No Pack button | Default outfit, or saved outfits / outfit items disabled |
| Using the item does nothing | Cooldown, dead, handcuffed, or the item isn't marked useable |
| "Does not belong to you" | `OwnerOnly` is on and another character packed it |
| "Does not fit your character" | Packed by a different body type |
| Can't return an outfit | Wardrobe is full, or you are jailed |
| Missing item picture | Copy `outfit_bundle.png` into `rsg-inventory/html/images/` |
| Missing torso or legs after a toggle | Skin loads 3 s after login or on resource restart |
| Toggle does nothing | The slot isn't part of the current outfit |
| "No saved outfit" on `/dress` | No `clothes` in `playerskins` |
| "Need to be next to a wardrobe" beside furniture | Model not in `RSG.WardrobeTarget.models`, or raise `RequireDistance`; check F8 for the rsg-character version message |
| Outfits tab empty or errors | Update rsg-character (`playeroutfit.is_default`) |

## 14. Known limitations
- A lost, destroyed or wiped outfit item means the outfit is gone. After a swap this includes the outfit you were wearing.
- After a swap the worn outfit may be stored nowhere else. Only this menu's Wear saves it first; rsg-housing, rsg-character's fallback menu, clothing stores and other scripts can replace it without saving.
- With `OwnerOnly = true`, a stolen or given item is useless to the other player, and the owner loses the outfit unless they get it back.
- With `OwnerOnly = false`, a player can wear an outfit, save it again and hand it on, so clothing can be copied between players.
- A player can save the worn outfit again; this only copies their own clothes.
- Using an outfit item has no changing animation.
- Pack, return and the database write are separate steps; a server crash between them can lose that outfit.
- rsg-housing and the rsg-character wardrobe only list saved outfits, not packed ones.
- Slot state (`wardrobeRemoved`) is set by the client and should not be trusted for gameplay checks.
- Share does not apply rsg-wardrobe's ACE or jail checks; rsg-character's sharing rules apply (as in its built-in menu).
- The `/wardrobe` proximity check runs on the client (the server can't see map furniture), so it is a gameplay rule, not protection against cheat clients.
- Slot commands, `/dress`, `/undress`, care commands and outfit items are not restricted by proximity. The menu stays usable if the player walks away while it is open.
- The proximity check has not been tested in game.
- Outfit items, sharing and the furniture route have not been tested in game.

Support: https://rexshack.tebex.store
