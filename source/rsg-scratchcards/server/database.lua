-- Copyright (C) 2026 RexShackGaming
-- SPDX-License-Identifier: GPL-3.0-or-later
-- Free software under the GNU GPL v3 or later, WITHOUT ANY WARRANTY. See LICENSE.
-- Table definitions for Config.AutoDatabase. Keep install.sql in sync.
local SCHEMA = {
    [[
    CREATE TABLE IF NOT EXISTS `rsg_scratchcards` (
      `id` INT NOT NULL AUTO_INCREMENT,
      `citizenid` VARCHAR(50) NOT NULL,
      `prize` INT NOT NULL DEFAULT 0,
      `claimed` TINYINT(1) NOT NULL DEFAULT 0,
      `created_at` TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
      PRIMARY KEY (`id`), KEY `citizen_claimed` (`citizenid`, `claimed`)
    )
    ]],
}

function EnsureDatabase()
    local ok, err = pcall(function()
        for i = 1, #SCHEMA do MySQL.query.await(SCHEMA[i]) end
    end)
    if not ok then
        print(('^1[rsg-scratchcards] database setup failed: %s^7'):format(tostring(err)))
        return false
    end
    print('^2[rsg-scratchcards] database tables ready^7')
    return true
end
