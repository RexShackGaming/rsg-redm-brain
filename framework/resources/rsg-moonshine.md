# rsg-moonshine

Version 3.0.0. rsg-moonshine

Version 3.0.0. Player-placed copper moonshine stills for the RSG Framework: pick a recipe, load the hopper, feed the firebox, then bottle the result. Requires `rsg-core`, `rsg-inventory`, `rsg-target`, `rsg-gizmo` and `oxmysql`. See [DOCS.md](DOCS.md) for technical details. - Place a still anywhere on dry ground with rsg-gizmo (limit per character, minimum spacing between stills)

Source: https://github.com/Rexshack-RedM/rsg-moonshine

**Dependencies:** `rsg-core`, `rsg-inventory`, `rsg-target`, `rsg-gizmo`, `oxmysql`

Has NUI (`ui_page`).

## Net events registered

**server:** `rsg-moonshine:server:placeStill`

**client:** `RSGCore:Client:OnPlayerLoaded`, `RSGCore:Client:OnPlayerUnload`, `rsg-moonshine:client:placeStill`, `rsg-moonshine:client:removeStill`, `rsg-moonshine:client:syncStill`

## Callbacks (RSGCore.Functions.CreateCallback)

**server:** `rsg-moonshine:server:action`, `rsg-moonshine:server:getState`, `rsg-moonshine:server:getStills`

## Commands (RegisterCommand)

**client:** `/moonshine_unfocus`

## Database tables

`rsg_moonshine_stills`
