-- rsg-searchprops 3.0.0
-- MANUAL INSTALL ONLY. With Config.AutoDatabase = true (default) the table is created
-- automatically on start from server/database.lua. Keep this file in sync with it.

CREATE TABLE IF NOT EXISTS `rsg_searchprops_searched` (
    `prop_key`    VARCHAR(100) NOT NULL,
    `model`       VARCHAR(64)  NOT NULL,
    `searched_by` VARCHAR(50)  NOT NULL,
    `expires_at`  INT UNSIGNED NOT NULL,
    PRIMARY KEY (`prop_key`),
    INDEX `idx_expires_at` (`expires_at`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;
