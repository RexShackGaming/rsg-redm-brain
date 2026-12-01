-- Copyright (C) 2026 RexShackGaming
-- SPDX-License-Identifier: GPL-3.0-or-later
-- Free software under the GNU GPL v3 or later, WITHOUT ANY WARRANTY. See LICENSE.
-- Table definitions used by Config.AutoDatabase. install.sql holds the same schema for manual installs:
-- change both together. Never read install.sql at runtime.
local SCHEMA = {
    -- [[
    -- CREATE TABLE IF NOT EXISTS `rsg_template` (
    --   `id` INT NOT NULL AUTO_INCREMENT,
    --   `citizenid` VARCHAR(50) NOT NULL,
    --   `created_at` TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    --   PRIMARY KEY (`id`), KEY (`citizenid`)
    -- )
    -- ]],
}

--- Creates any missing table. Call from a thread (uses await).
function EnsureDatabase()
    local ok, err = pcall(function()
        for i = 1, #SCHEMA do MySQL.query.await(SCHEMA[i]) end
    end)
    if not ok then
        print(('^1[%s] database setup failed: %s^7'):format(GetCurrentResourceName(), tostring(err)))
        return false
    end
    print(('^2[%s] database tables ready^7'):format(GetCurrentResourceName()))
    return true
end
