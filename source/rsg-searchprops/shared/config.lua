--[[
    Copyright (C) 2026 RexShackGaming
    SPDX-License-Identifier: GPL-3.0-or-later
    Free software under the GNU GPL v3 or later, WITHOUT ANY WARRANTY. See LICENSE.
]]

Config = {}

-- Build the database table automatically on start.
-- Set to false to import install.sql manually instead.
Config.AutoDatabase = true

-- Check GitHub for a newer version on start.
Config.VersionCheck = true

-- How close (in game units) a player must be for the target option to show.
Config.SearchDistance = 2.0

-- Extra distance the server allows on top of SearchDistance (lag / movement).
Config.ServerDistanceTolerance = 3.0

-- Props closer together than this (game units) count as the same prop. Stops a prop being
-- searched again by reporting it at a slightly different position.
Config.PropSpacing = 1.5

-- Time a search takes, in milliseconds.
Config.SearchTime = 6000

-- Seconds a player must wait after finishing a search before starting another.
Config.PlayerCooldown = 10

-- Most finished searches one character can do per hour (0 = no limit).
Config.MaxSearchesPerHour = 30

-- Seconds before the SAME prop can be searched again (by anyone). Saved in the database.
Config.PropCooldown = 3600

-- Scenario the player plays while searching (WORLD_HUMAN_CROUCH_INSPECT exists in rdr3_discoveries scenarios).
Config.Scenario = 'WORLD_HUMAN_CROUCH_INSPECT'

-- Chance (0-100) that a search finds something at all. The loot table's own
-- 'successChance' overrides this when set.
Config.SuccessChance = 65

-- Searchable props. Key = model name, loot = key of Config.Loot.
-- All model names below were checked against femga/rdr3_discoveries object_list.lua.
Config.Props = {
    p_streettrashcannbx01x = { loot = 'trash'},
}

-- Loot tables. One entry is picked by weight when a search succeeds.
--   type = 'money'  -> pays cash, random amount between min and max (cents allowed, e.g. 0.25)
--   type = 'item'   -> gives `name`, random amount between min and max
-- Item names must exist in rsg-core shared items (unknown ones are skipped with a console warning).
Config.Loot = {
    trash = {
        successChance = 50,
        entries = {
            { type = 'money', weight = 50, min = 0.05, max = 0.75 },
            { type = 'item',  weight = 25, name = 'resource_string', min = 1, max = 1 },
            { type = 'item',  weight = 15, name = 'resource_cloth',  min = 1, max = 1 },
            { type = 'item',  weight = 10, name = 'apple',           min = 1, max = 1 },
        },
    },
}
