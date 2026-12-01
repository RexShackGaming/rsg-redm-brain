-- Table definitions and automatic database setup (Config.AutoInstallDatabase).
-- install/rsg_railroad_full.sql holds the same schema for manual installs only: change both together.
-- Never read the .sql file at runtime.

local SCHEMA = {
    [[
CREATE TABLE IF NOT EXISTS `railroad_trains` (
    `id` INT(11) NOT NULL AUTO_INCREMENT,
    `citizenid` VARCHAR(50) NOT NULL DEFAULT '',
    `company_id` VARCHAR(50) NOT NULL DEFAULT '',
    `train_model` VARCHAR(50) NOT NULL,
    `label` VARCHAR(100) NOT NULL DEFAULT '',
    `fuel` INT(11) NOT NULL DEFAULT 100,
    `water` INT(11) NOT NULL DEFAULT 100,
    `condition` INT(11) NOT NULL DEFAULT 100,
    `upgrade_speed` INT(11) NOT NULL DEFAULT 0,
    `upgrade_fuel_cap` INT(11) NOT NULL DEFAULT 0,
    `upgrade_water_cap` INT(11) NOT NULL DEFAULT 0,
    `upgrade_durability` INT(11) NOT NULL DEFAULT 0,
    `total_miles` FLOAT NOT NULL DEFAULT 0,
    `is_parked` TINYINT(1) NOT NULL DEFAULT 1,
    `parked_station` VARCHAR(50) DEFAULT NULL,
    `parked_direction` TINYINT(1) NOT NULL DEFAULT 0,
    `created_at` TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    PRIMARY KEY (`id`),
    INDEX `idx_citizenid` (`citizenid`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4
    ]],
    [[
CREATE TABLE IF NOT EXISTS `railroad_companies` (
    `id` INT(11) NOT NULL AUTO_INCREMENT,
    `citizenid` VARCHAR(50) NOT NULL DEFAULT '',
    `company_id` VARCHAR(50) NOT NULL DEFAULT '',
    `rank` INT(11) NOT NULL DEFAULT 1,
    `xp` INT(11) NOT NULL DEFAULT 0,
    `missions_completed` INT(11) NOT NULL DEFAULT 0,
    `total_earnings` FLOAT NOT NULL DEFAULT 0,
    `joined_at` TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    PRIMARY KEY (`id`),
    UNIQUE INDEX `idx_citizen_company` (`citizenid`, `company_id`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4
    ]],
    [[
CREATE TABLE IF NOT EXISTS `railroad_rewards` (
    `id` INT(11) NOT NULL AUTO_INCREMENT,
    `citizenid` VARCHAR(50) NOT NULL DEFAULT '',
    `reward_id` VARCHAR(50) NOT NULL DEFAULT '',
    `claimed_at` TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    PRIMARY KEY (`id`),
    UNIQUE INDEX `idx_citizen_reward` (`citizenid`, `reward_id`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4
    ]],
    [[
CREATE TABLE IF NOT EXISTS `railroad_companies_owned` (
    `id` INT(11) NOT NULL AUTO_INCREMENT,
    `company_id` VARCHAR(50) NOT NULL,
    `owner_citizenid` VARCHAR(50) NOT NULL,
    `owner_name` VARCHAR(100) NOT NULL DEFAULT '',
    `company_name` VARCHAR(100) DEFAULT NULL,
    `cash_register` FLOAT NOT NULL DEFAULT 0,
    `wage_percent` TINYINT UNSIGNED NOT NULL DEFAULT 0,
    `purchased_at` TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    PRIMARY KEY (`id`),
    UNIQUE INDEX `idx_company` (`company_id`),
    INDEX `idx_owner` (`owner_citizenid`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4
    ]],
    [[
CREATE TABLE IF NOT EXISTS `railroad_employees` (
    `id` INT(11) NOT NULL AUTO_INCREMENT,
    `company_id` VARCHAR(50) NOT NULL,
    `citizenid` VARCHAR(50) NOT NULL,
    `firstname` VARCHAR(50) DEFAULT '',
    `lastname` VARCHAR(50) DEFAULT '',
    `status` VARCHAR(20) NOT NULL DEFAULT 'pending',
    `xp` INT(11) NOT NULL DEFAULT 0,
    `rank` INT(11) NOT NULL DEFAULT 1,
    `missions_completed` INT(11) NOT NULL DEFAULT 0,
    `total_earnings` FLOAT NOT NULL DEFAULT 0,
    `applied_at` TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    `approved_at` TIMESTAMP NULL DEFAULT NULL,
    PRIMARY KEY (`id`),
    UNIQUE INDEX `idx_company_citizen` (`company_id`, `citizenid`),
    INDEX `idx_citizenid` (`citizenid`),
    INDEX `idx_status` (`status`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4
    ]],
    [[
CREATE TABLE IF NOT EXISTS `railroad_company_upgrades` (
    `id` INT(11) NOT NULL AUTO_INCREMENT,
    `company_id` VARCHAR(50) NOT NULL,
    `train_model` VARCHAR(50) NOT NULL,
    `upgrade_speed` INT(11) NOT NULL DEFAULT 0,
    `upgrade_fuel_cap` INT(11) NOT NULL DEFAULT 0,
    `upgrade_water_cap` INT(11) NOT NULL DEFAULT 0,
    `upgrade_durability` INT(11) NOT NULL DEFAULT 0,
    PRIMARY KEY (`id`),
    UNIQUE INDEX `idx_company_model` (`company_id`, `train_model`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4
    ]],
    [[
CREATE TABLE IF NOT EXISTS `railroad_company_supplies` (
    `id` INT(11) NOT NULL AUTO_INCREMENT,
    `company_id` VARCHAR(50) NOT NULL,
    `item_name` VARCHAR(50) NOT NULL,
    `quantity` INT(11) NOT NULL DEFAULT 0,
    PRIMARY KEY (`id`),
    UNIQUE INDEX `idx_company_item` (`company_id`, `item_name`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4
    ]],
}

function DB.EnsureTables()
    local failed = 0
    for _, statement in ipairs(SCHEMA) do
        local ok, err = pcall(function()
            MySQL.query.await(statement)
        end)
        if not ok then
            failed = failed + 1
            print(('^1[rsg-railroad]^7 Database setup statement failed: %s'):format(tostring(err)))
        end
    end

    -- v3.3.0: wage_percent column for installs created before driver wages existed
    local okCol = pcall(function()
        local has = MySQL.scalar.await("SELECT COUNT(*) FROM INFORMATION_SCHEMA.COLUMNS WHERE TABLE_SCHEMA = DATABASE() AND TABLE_NAME = 'railroad_companies_owned' AND COLUMN_NAME = 'wage_percent'")
        if tonumber(has) == 0 then
            MySQL.query.await("ALTER TABLE railroad_companies_owned ADD COLUMN wage_percent TINYINT UNSIGNED NOT NULL DEFAULT 0")
        end
    end)
    if not okCol then failed = failed + 1 end

    if failed == 0 then
        print('^2[rsg-railroad]^7 Database tables verified/created successfully (' .. #SCHEMA .. ' statements).')
    else
        print(('^1[rsg-railroad]^7 Database setup finished with %s failed statement(s). Check your MySQL user permissions (CREATE TABLE) and the log above.'):format(failed))
    end
end

AddEventHandler('onResourceStart', function(resourceName)
    if resourceName ~= GetCurrentResourceName() then return end
    if Config.AutoInstallDatabase == false then
        print('^3[rsg-railroad]^7 Config.AutoInstallDatabase is false - skipping automatic database setup.')
        return
    end

    CreateThread(function()
        -- oxmysql queues queries until the pool is connected, but give it a
        -- brief moment on a fresh server boot before we hit it with the
        -- whole schema.
        Wait(500)
        DB.EnsureTables()
    end)
end)
