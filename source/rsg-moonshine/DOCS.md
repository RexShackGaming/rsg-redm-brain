# rsg-moonshine 3.0.0 - Documentation

## Contents
[Files](#files) · [Menu position](#menu-position) · [Brewing](#brewing-and-saving) · [Events and callbacks](#events-and-callbacks) · [Security](#security-model) · [Database](#database) · [Server owners](#server-owner-notes) · [Troubleshooting](#troubleshooting)

## Files
| File | Purpose |
|---|---|
| `shared/config.lua` | Settings, fuels, recipes |
| `server/server.lua` | Still state, brewing, actions, placement, database |
| `server/versionchecker.lua` | GitHub version check |
| `client/client.lua` | Props, effects, targeting, NUI bridge, placement |
| `html/` | Still menu |
| `installation/` | Items and manual SQL |

The resource has no exports and registers no player commands apart from the client command `moonshine_unfocus`.

## Menu position
Dragging the header sets an offset from the screen centre, kept in each player's NUI `localStorage` (`rsg-moonshine:position`). It is clamped so the panel stays on screen. Nothing is sent to the server.

## Brewing and saving
- Progress is worked out from the saved state and `last_tick`, so the background tick does not write to the database.
- A batch starts when there is fuel, a full batch in the hopper and room in the tank. It pauses without fuel.
- Stills are saved after each player change and when the resource stops. Time while the server is offline counts as brewing time.
- `fuel` is the total burn seconds left. `fuel_mix` records which fuel items supplied it, so refunds use the same type. Fuels burn in `Config.Fuels` order.
- If a config change removes a recipe or ingredient, orphaned hopper items return to the owner when they next open the still, as far as they can carry them. Once the hopper is clear, a removed recipe is reset. Its unfinished batch and uncollected bottles are lost.

## Events and callbacks
| Name | Type | Arguments / result |
|---|---|---|
| `rsg-moonshine:server:getStills` | callback | List of nearby stills `{ id, coords, heading, brewing, mine }`, or nil for "no update" |
| `rsg-moonshine:server:getState` | callback | `id` → menu state or nil |
| `rsg-moonshine:server:action` | callback | `id, action, data` → state (refresh), `false` (still gone) or nil (ignored) |
| `rsg-moonshine:server:placeStill` | server event | `coords (vector3), heading` |
| `rsg-moonshine:client:placeStill` | client event | Starts placement |
| `rsg-moonshine:client:syncStill` | client event | One still, same shape as in `getStills` |
| `rsg-moonshine:client:removeStill` | client event | `id` |

Actions: `selectRecipe {recipe}`, `clearRecipe`, `load {item, amount}`, `unload {item}`, `loadFuel {item, amount}`, `collect`, `pickup`.

## Security model
- Items, recipes, amounts and outputs are checked against the server config and inventory. Amounts must be finite positive numbers.
- Opening a still or running an action requires ownership and server-side distance. Dead or handcuffed players are refused, including for placement.
- Placement is checked with `rsg-gizmo:IsPlacementValid`, the per-character limit and spacing (including placements still being saved).
- Callbacks and placement are rate limited per player.
- Citizen IDs are never sent to clients, and still locations are only sent within `SyncDist`.
- Not checked: restricted placement zones, and ground height or water on the server (water is blocked only in the client placement tool). Stills are not routing-bucket aware.

## Database
Table `rsg_moonshine_stills`: `id`, `citizenid`, `x`, `y`, `z`, `heading`, `recipe`, `hopper` (JSON), `output`, `fuel`, `fuel_mix` (JSON), `batch_left`, `last_tick`. See `installation/rsg-moonshine.sql`.

Rows left by older versions (`kind = 'barrel'` or `citizenid = 'world'`) are ignored and left untouched.

## Server owner notes
- Add a recipe: add an entry to `Config.Recipes` with a unique `key`, add its items to rsg-core, and add `recipe_<key>` to every locale file.
- Add a fuel: add `{ item, burnTime }` to `Config.Fuels`. Put the cheapest fuel first. Don't remove a fuel while stills still hold it, because that share is then treated as the first fuel.
- Drinking effects for the bottles are not part of this resource (rsg-consume has entries for them).

## Troubleshooting
| Problem | Fix |
|---|---|
| Menu doesn't open, console says the NUI did not respond | Check the `html` files, then `refresh` and `ensure rsg-moonshine` |
| "could not create the database table" or "could not add column" | Check database permissions, or install manually |
| Using the still item does nothing | Check the console for "loaded N stills". The item is registered only after stills load. Dead or cuffed players can't place |
| No "Check Still" option | Only the owner sees it |
| Cursor stuck | Run `moonshine_unfocus` |

Support: https://rexshack.tebex.store
