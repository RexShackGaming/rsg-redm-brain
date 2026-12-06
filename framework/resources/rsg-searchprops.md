# rsg-searchprops

Version 3.0.0. Search props (crates, barrels, chests...) for money or items

Players target a prop (crate, barrel, chest, trunk, cupboard, trash bin...) and search it. A successful search pays cash or gives an item. Searched props are locked for a configurable time, saved in the database. Dependencies: `rsg-core`, `rsg-inventory`, `rsg-target`, `oxmysql`. No ox_lib. Full technical reference: [DOCS.md](DOCS.md)

Source: https://github.com/Rexshack-RedM/rsg-searchprops

**Dependencies:** `rsg-core`, `rsg-inventory`, `rsg-target`, `oxmysql`

## Net events registered

**server:** `rsg-searchprops:server:cancelSearch`, `rsg-searchprops:server:finishSearch`

**client:** `RSGCore:Client:OnPlayerLoaded`, `rsg-searchprops:client:setSearched`

## Callbacks (RSGCore.Functions.CreateCallback)

**server:** `rsg-searchprops:server:getSearched`, `rsg-searchprops:server:startSearch`

## Public (table) functions

**server/database.lua:** `SearchProps.EnsureDatabase()`

**shared/shared.lua:** `SearchProps.PropKey(model, x, y, z)`, `SearchProps.KeyPos(key)`, `SearchProps.IsNearAny(positions, x, y, z, radius)`

## Database tables

`rsg_searchprops_searched`
