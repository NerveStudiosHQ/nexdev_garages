-- nexdev_garages feature tables & columns (appended to schema-qb.sql / schema-esx.sql)

ALTER TABLE `player_vehicles`
    ADD COLUMN IF NOT EXISTS `garage_mileage`   FLOAT        DEFAULT 0,
    ADD COLUMN IF NOT EXISTS `garage_shared`    LONGTEXT     DEFAULT '[]',
    ADD COLUMN IF NOT EXISTS `left_out_at`      INT          DEFAULT 0;

ALTER TABLE `owned_vehicles`
    ADD COLUMN IF NOT EXISTS `garage_mileage`   FLOAT        DEFAULT 0,
    ADD COLUMN IF NOT EXISTS `garage_shared`    LONGTEXT     DEFAULT '[]',
    ADD COLUMN IF NOT EXISTS `left_out_at`      INT          DEFAULT 0;

ALTER TABLE `nexdev_custom_garages`
    ADD COLUMN IF NOT EXISTS `max_vehicles` INT DEFAULT 0,
    ADD COLUMN IF NOT EXISTS `store_fee`    INT DEFAULT 0;

CREATE TABLE IF NOT EXISTS `nexdev_vehicle_pins` (
    `identifier` VARCHAR(64) NOT NULL,
    `plate`      VARCHAR(12) NOT NULL,
    PRIMARY KEY (`identifier`, `plate`)
);

CREATE TABLE IF NOT EXISTS `nexdev_garage_logs` (
    `id`               INT UNSIGNED NOT NULL AUTO_INCREMENT,
    `created_at`       INT          NOT NULL,
    `action`           VARCHAR(50)  NOT NULL,
    `plate`            VARCHAR(12)  NOT NULL,
    `actor_identifier` VARCHAR(64)  DEFAULT '',
    `actor_name`       VARCHAR(100) DEFAULT '',
    `garage_id`        VARCHAR(255) DEFAULT '',
    `detail`           LONGTEXT     DEFAULT '',
    PRIMARY KEY (`id`),
    KEY `plate` (`plate`),
    KEY `created_at` (`created_at`)
);
