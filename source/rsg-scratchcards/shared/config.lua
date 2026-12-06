-- Copyright (C) 2026 RexShackGaming
-- SPDX-License-Identifier: GPL-3.0-or-later
-- Free software under the GNU GPL v3 or later, WITHOUT ANY WARRANTY. See LICENSE.
Config = {}

-- Create the database table on start. Set false and import install.sql to install manually.
Config.AutoDatabase = true

-- While the card is open, block game controls but allow push-to-talk.
Config.AllowPushToTalkWhileOpen = true
Config.PushToTalkControls = {
    0x4BC9DABB, -- INPUT_PUSH_TO_TALK
}

Config.Item = 'scratchcard'  -- usable item name
Config.UseCooldown = 3       -- seconds between cards, per player
Config.PayType = 'cash'      -- money type prizes are paid in
Config.LogWinsFrom = 25      -- send an rsg-log entry for prizes of this much or more (0 = never)

-- Chances are out of TotalWeight. Whatever the prizes do not use is a losing card.
Config.TotalWeight = 10000
Config.Prizes = {
    -- symbol            prize ($)    weight
    { symbol = 'horseshoe', prize = 1,   weight = 1500 }, -- 15%
    { symbol = 'wheel',     prize = 2,   weight = 800 },  -- 8%
    { symbol = 'bottle',    prize = 5,   weight = 300 },  -- 3%
    { symbol = 'hat',       prize = 10,  weight = 120 },  -- 1.2%
    { symbol = 'star',      prize = 25,  weight = 40 },   -- 0.4%
    { symbol = 'gold',      prize = 100, weight = 8 },    -- 0.08%
}
-- Available symbols: horseshoe, wheel, bottle, hat, star, gold. Keep at least five prizes
-- so a losing card can fill nine panels without showing three of a kind.
