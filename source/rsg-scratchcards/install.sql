-- For manual installs only (Config.AutoDatabase = false). Not read by the script.
CREATE TABLE IF NOT EXISTS `rsg_scratchcards` (
  `id` INT NOT NULL AUTO_INCREMENT,
  `citizenid` VARCHAR(50) NOT NULL,
  `prize` INT NOT NULL DEFAULT 0,
  `claimed` TINYINT(1) NOT NULL DEFAULT 0,
  `created_at` TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
  PRIMARY KEY (`id`), KEY `citizen_claimed` (`citizenid`, `claimed`)
);
