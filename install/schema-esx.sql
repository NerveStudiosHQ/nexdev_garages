-- ================================================================
--   nex_garages | ESX install
-- ----------------------------------------------------------------
--   Extends `owned_vehicles` with garage / impound state and
--   creates the private garage table. Safe to re-run at any time.
-- ================================================================

ALTER TABLE `owned_vehicles`
    ADD COLUMN IF NOT EXISTS `fuel`                INT          DEFAULT 100,
    ADD COLUMN IF NOT EXISTS `engine`              INT          DEFAULT 1000,
    ADD COLUMN IF NOT EXISTS `body`                INT          DEFAULT 1000,
    ADD COLUMN IF NOT EXISTS `damage`              LONGTEXT     DEFAULT '',
    ADD COLUMN IF NOT EXISTS `in_garage`           TINYINT(1)   DEFAULT 1,
    ADD COLUMN IF NOT EXISTS `garage_id`           VARCHAR(255) DEFAULT 'Legion Square',
    ADD COLUMN IF NOT EXISTS `job_vehicle`         TINYINT(1)   DEFAULT 0,
    ADD COLUMN IF NOT EXISTS `job_vehicle_rank`    INT          DEFAULT 0,
    ADD COLUMN IF NOT EXISTS `gang_vehicle`        TINYINT(1)   DEFAULT 0,
    ADD COLUMN IF NOT EXISTS `gang_vehicle_rank`   INT          DEFAULT 0,
    ADD COLUMN IF NOT EXISTS `impound`             INT          DEFAULT 0,
    ADD COLUMN IF NOT EXISTS `impound_retrievable` INT          DEFAULT 0,
    ADD COLUMN IF NOT EXISTS `impound_data`        LONGTEXT     DEFAULT '',
    ADD COLUMN IF NOT EXISTS `nickname`            VARCHAR(255) DEFAULT '';

-- Player-owned private garages ----------------------------------

CREATE TABLE IF NOT EXISTS `player_priv_garages` (
    `id`       INT UNSIGNED NOT NULL AUTO_INCREMENT,
    `owners`   LONGTEXT,
    `name`     VARCHAR(255),
    `type`     VARCHAR(50),
    `x`        FLOAT,
    `y`        FLOAT,
    `z`        FLOAT,
    `h`        FLOAT,
    `distance` INT DEFAULT 10,
    PRIMARY KEY (`id`)
);
