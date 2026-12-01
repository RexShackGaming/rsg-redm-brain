-- rsg-mdt: OPTIONAL one-time cleanup of the duplicate default charges created by 3.1.3 and earlier.
-- Never run automatically. BACK UP your database first, stop rsg-mdt, then run the whole file once (MySQL / MariaDB).
-- Only affects templates with no creator (created_by IS NULL) that are identical in name, description, fine,
-- jail time and category. The oldest copy is kept. Charges created in the MDT and edited copies that differ are kept.

START TRANSACTION;

-- 1. Point issued charges at the copy being kept (otherwise deleting would blank their template link)
UPDATE `mdt_issued_charges` AS ic
JOIN `mdt_charge_templates` AS t ON t.`id` = ic.`charge_template_id`
JOIN (
    SELECT MIN(`id`) AS `keep_id`, `name`, `description`, `fine`, `jailtime`, `category`
    FROM `mdt_charge_templates`
    WHERE `created_by` IS NULL
    GROUP BY `name`, `description`, `fine`, `jailtime`, `category`
) AS k
    ON k.`name` = t.`name` AND k.`description` <=> t.`description` AND k.`fine` <=> t.`fine`
    AND k.`jailtime` <=> t.`jailtime` AND k.`category` <=> t.`category`
SET ic.`charge_template_id` = k.`keep_id`
WHERE t.`created_by` IS NULL AND t.`id` <> k.`keep_id`;

-- 2. Delete the extra copies
DELETE t FROM `mdt_charge_templates` AS t
JOIN (
    SELECT MIN(`id`) AS `keep_id`, `name`, `description`, `fine`, `jailtime`, `category`
    FROM `mdt_charge_templates`
    WHERE `created_by` IS NULL
    GROUP BY `name`, `description`, `fine`, `jailtime`, `category`
) AS k
    ON k.`name` = t.`name` AND k.`description` <=> t.`description` AND k.`fine` <=> t.`fine`
    AND k.`jailtime` <=> t.`jailtime` AND k.`category` <=> t.`category`
WHERE t.`created_by` IS NULL AND t.`id` <> k.`keep_id`;

COMMIT;
