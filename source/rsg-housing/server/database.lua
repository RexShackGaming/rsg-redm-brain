-- Table definitions and automatic database setup (Config.AutoDatabase).
-- installation/rsg-housing.sql holds the same schema for manual installs only: change both together.
-- Never read the .sql file at runtime.

local SCHEMA = {
    [[
CREATE TABLE IF NOT EXISTS `rsg_housing` (
  `id` int(11) NOT NULL AUTO_INCREMENT,
  `region` varchar(30) NOT NULL,
  `houseid` varchar(20) NOT NULL,
  `citizenid` varchar(50) NOT NULL DEFAULT '0',
  `fullname` varchar(255) NOT NULL DEFAULT '0',
  `rented` tinyint(1) NOT NULL DEFAULT 0,
  `rent` int(11) NOT NULL DEFAULT 0,
  `rent_due` datetime DEFAULT NULL,
  `reminder_sent` tinyint(1) NOT NULL DEFAULT 0,
  `custom_name` varchar(30) DEFAULT NULL,
  `storage_tier` tinyint(4) NOT NULL DEFAULT 1,
  PRIMARY KEY (`id`),
  UNIQUE KEY `uniq_houseid` (`houseid`),
  KEY `idx_rented` (`rented`),
  KEY `idx_citizenid` (`citizenid`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4
    ]],
    [[
CREATE TABLE IF NOT EXISTS `rsg_housekeys` (
  `id` int(11) NOT NULL AUTO_INCREMENT,
  `houseid` varchar(20) NOT NULL DEFAULT '0',
  `citizenid` varchar(50) NOT NULL DEFAULT '0',
  `guest` int(1) NOT NULL DEFAULT 0,
  `perm_doors` tinyint(1) NOT NULL DEFAULT 1,
  `perm_storage` tinyint(1) NOT NULL DEFAULT 1,
  `perm_wardrobe` tinyint(1) NOT NULL DEFAULT 1,
  `perm_mailbox` tinyint(1) NOT NULL DEFAULT 1,
  `expires` datetime DEFAULT NULL,
  PRIMARY KEY (`id`),
  KEY `idx_citizenid` (`citizenid`),
  KEY `idx_houseid` (`houseid`),
  KEY `idx_house_citizen` (`houseid`,`citizenid`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4
    ]],
    [[
CREATE TABLE IF NOT EXISTS `rsg_housing_props` (
  `id` int(11) NOT NULL AUTO_INCREMENT,
  `houseid` varchar(20) NOT NULL,
  `model_key` varchar(32) NOT NULL,
  `x` double NOT NULL,
  `y` double NOT NULL,
  `z` double NOT NULL,
  `rx` double NOT NULL DEFAULT 0,
  `ry` double NOT NULL DEFAULT 0,
  `rz` double NOT NULL DEFAULT 0,
  PRIMARY KEY (`id`),
  KEY `idx_houseid` (`houseid`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4
    ]],
    [[
CREATE TABLE IF NOT EXISTS `rsg_housing_retrieval` (
  `id` int(11) NOT NULL AUTO_INCREMENT,
  `houseid` varchar(20) NOT NULL,
  `citizenid` varchar(50) NOT NULL,
  `expires` datetime NOT NULL,
  PRIMARY KEY (`id`),
  UNIQUE KEY `uniq_house_citizen` (`houseid`,`citizenid`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4
    ]],
}

local SEED = {
    [[
INSERT IGNORE INTO `rsg_housing` (`id`, `region`, `houseid`, `rent`) VALUES
(1, 'newhanover', 'house1', 50),
(2, 'westelizabeth', 'house2', 50),
(3, 'newhanover', 'house3', 50),
(4, 'lemoyne', 'house4', 50),
(5, 'lemoyne', 'house5', 50),
(6, 'lemoyne', 'house6', 50),
(7, 'newaustin', 'house7', 50),
(8, 'newhanover', 'house8', 50),
(9, 'newhanover', 'house9', 50),
(10, 'newhanover', 'house10', 50),
(11, 'lemoyne', 'house11', 50),
(12, 'lemoyne', 'house12', 50),
(13, 'lemoyne', 'house13', 50),
(14, 'lemoyne', 'house14', 50),
(15, 'lemoyne', 'house15', 50),
(16, 'lemoyne', 'house16', 50),
(17, 'newhanover', 'house17', 50),
(18, 'newhanover', 'house18', 50),
(19, 'newhanover', 'house19', 50),
(20, 'ambarino', 'house20', 50),
(21, 'newhanover', 'house21', 50),
(22, 'ambarino', 'house22', 50),
(23, 'ambarino', 'house23', 50),
(24, 'ambarino', 'house24', 50),
(25, 'westelizabeth', 'house25', 50),
(26, 'westelizabeth', 'house26', 50),
(27, 'westelizabeth', 'house27', 50),
(28, 'westelizabeth', 'house28', 50),
(29, 'newaustin', 'house29', 50),
(30, 'newaustin', 'house30', 50),
(31, 'newaustin', 'house31', 50),
(32, 'newaustin', 'house32', 50),
(33, 'newaustin', 'house33', 50),
(34, 'ambarino', 'house34', 50),
(35, 'ambarino', 'house35', 50),
(36, 'newhanover', 'house36', 50),
(37, 'ambarino', 'house37', 50),
(38, 'newhanover', 'house38', 50),
(39, 'newhanover', 'house39', 50),
(40, 'lemoyne', 'house40', 50),
(41, 'lemoyne', 'house41', 50),
(42, 'ambarino', 'house42', 50),
(43, 'newaustin', 'house43', 50),
(44, 'newhanover', 'house44', 50),
(45, 'lemoyne', 'house45', 50),
(46, 'westelizabeth', 'house46', 50),
(47, 'newhanover', 'house47', 50),
(48, 'westelizabeth', 'house48', 50)
    ]],
}

local function columnExists(tbl, col)
    return (MySQL.scalar.await('SELECT COUNT(*) FROM information_schema.columns WHERE table_schema = DATABASE() AND table_name = ? AND column_name = ?', { tbl, col }) or 0) > 0
end

local function tableExists(tbl)
    return (MySQL.scalar.await('SELECT COUNT(*) FROM information_schema.tables WHERE table_schema = DATABASE() AND table_name = ?', { tbl }) or 0) > 0
end

local function addColumn(tbl, col, definition)
    if not columnExists(tbl, col) then
        MySQL.query.await(('ALTER TABLE `%s` ADD COLUMN `%s` %s'):format(tbl, col, definition))
    end
end

-- only widens a varchar column when it is currently shorter (avoids an ALTER on every start)
local function widenColumn(tbl, col, length, definition)
    local current = MySQL.scalar.await('SELECT CHARACTER_MAXIMUM_LENGTH FROM information_schema.columns WHERE table_schema = DATABASE() AND table_name = ? AND column_name = ?', { tbl, col })
    if current and tonumber(current) < length then
        MySQL.query.await(('ALTER TABLE `%s` MODIFY `%s` %s'):format(tbl, col, definition))
    end
end

local function addIndex(tbl, name, columns)
    local found = MySQL.scalar.await('SELECT COUNT(*) FROM information_schema.statistics WHERE table_schema = DATABASE() AND table_name = ? AND index_name = ?', { tbl, name }) or 0
    if found == 0 then
        MySQL.query.await(('ALTER TABLE `%s` ADD INDEX `%s` (%s)'):format(tbl, name, columns))
    end
end

--- Used by server/server.lua on start. guestPerms: guest permission names (perm_<name> columns).
function HousingEnsureDatabase(guestPerms)
    if not Config.AutoDatabase then return true end

    local ok, err = pcall(function()
        local firstInstall = not tableExists('rsg_housing')
        for i = 1, #SCHEMA do MySQL.query.await(SCHEMA[i]) end
        -- default house rows are only added on a first install
        if firstInstall then
            for i = 1, #SEED do MySQL.query.await(SEED[i]) end
        end

        -- columns from newer versions (MySQL and MariaDB safe, never destructive)
        addColumn('rsg_housing', 'custom_name', 'varchar(30) DEFAULT NULL')
        addColumn('rsg_housing', 'storage_tier', 'tinyint(4) NOT NULL DEFAULT 1')
        for _, perm in ipairs(guestPerms) do
            addColumn('rsg_housekeys', 'perm_' .. perm, 'tinyint(1) NOT NULL DEFAULT 1')
        end
        addColumn('rsg_housekeys', 'expires', 'datetime DEFAULT NULL')
        addIndex('rsg_housekeys', 'idx_house_citizen', '`houseid`, `citizenid`')
        -- house ids longer than 7 characters (house100+)
        widenColumn('rsg_housing', 'houseid', 20, 'varchar(20) NOT NULL')
        widenColumn('rsg_housekeys', 'houseid', 20, "varchar(20) NOT NULL DEFAULT '0'")

        -- houses added to Config.Houses get a database row (needs region = '...' in the house entry)
        for _, house in ipairs(Config.Houses) do
            if house.region then
                MySQL.insert.await('INSERT IGNORE INTO rsg_housing (region, houseid, rent) VALUES (?, ?, ?)', { house.region, house.houseid, house.rent or 50 })
            end
        end
    end)

    if not ok then
        print(('^1[rsg-housing] database setup failed: %s^7'):format(tostring(err)))
        return false
    end
    print('^2[rsg-housing] database tables ready^7')
    return true
end
