--[[
    Copyright (C) 2026 RexShackGaming
    SPDX-License-Identifier: GPL-3.0-or-later
    Free software under the GNU GPL v3 or later, WITHOUT ANY WARRANTY. See LICENSE.
]]

SearchProps = SearchProps or {}

-- Keep in sync with install.sql
local SCHEMA = {
    [[
        CREATE TABLE IF NOT EXISTS `rsg_searchprops_searched` (
            `prop_key`    VARCHAR(100) NOT NULL,
            `model`       VARCHAR(64)  NOT NULL,
            `searched_by` VARCHAR(50)  NOT NULL,
            `expires_at`  INT UNSIGNED NOT NULL,
            PRIMARY KEY (`prop_key`),
            INDEX `idx_expires_at` (`expires_at`)
        ) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;
    ]],
}

function SearchProps.EnsureDatabase()
    for i = 1, #SCHEMA do
        local ok, err = pcall(MySQL.query.await, SCHEMA[i])
        if not ok then
            print(('^1[rsg-searchprops] database error: %s^7'):format(tostring(err)))
            return false
        end
    end
    print('^2[rsg-searchprops] database tables ready^7')
    return true
end
