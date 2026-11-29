# rsg-moonshine

Version 3.0.1. rsg-moonshine

RSG Framework Copyright (C) 2026 RexShack This program is free software: you can redistribute it and/or modify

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
