# rsg-scratchcards

Version 3.0.1. Old western scratch cards for RSG Framework

Old western "match three" scratch cards for the RSG Framework. Requires `rsg-core`, `rsg-inventory` and `oxmysql`. Full details in [DOCS.md](DOCS.md). - Usable inventory item with a scratch-off NUI - Cash prizes, with the result decided on the server

Source: https://github.com/Rexshack-RedM/rsg-scratchcards

**Dependencies:** `rsg-core`, `rsg-inventory`, `oxmysql`

Has NUI (`ui_page`).

## Net events registered

**server:** `rsg-scratchcards:server:claim`

**client:** `RSGCore:Client:OnPlayerUnload`, `rsg-scratchcards:client:open`

## Event handlers

**server:** `RSGCore:Server:PlayerLoaded`

## Database tables

`rsg_scratchcards`
