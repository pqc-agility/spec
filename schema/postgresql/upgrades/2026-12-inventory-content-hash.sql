-- Upgrade 2026-12 (second): crypto_provider_inventory.content_sha256 and its unique key, so an
-- engine writes a new inventory row only when what it observes changes, and otherwise refreshes the
-- row's time at most hourly. The runtime role may update those two time columns. For a database
-- created before this column existed; a new database gets it from 03_operations.sql and
-- 09_roles_and_grants.sql. Run as the schema owner, after 2026-12-inventory-connections.sql.
-- Safe to repeat. Engines from 0.1.0-beta.11 on use the column; run this before updating.
SET search_path TO "security_keys", public;

ALTER TABLE "crypto_provider_inventory" ADD COLUMN IF NOT EXISTS "content_sha256" char(64) COLLATE "C" DEFAULT NULL;
DO $$ BEGIN
  IF NOT EXISTS (SELECT 1 FROM pg_constraint WHERE conname = 'uk_cpi_content'
                   AND conrelid = '"security_keys"."crypto_provider_inventory"'::regclass) THEN
    ALTER TABLE "security_keys"."crypto_provider_inventory" ADD CONSTRAINT "uk_cpi_content" UNIQUE ("content_sha256");
  END IF;
END $$;
COMMENT ON COLUMN "security_keys"."crypto_provider_inventory"."content_sha256" IS 'SHA-256 (hex) of the observation without its time: node, service, library version, runtime, backend, provider, version, validation, certificate, algorithms and connections. One row per distinct observation; its time is refreshed at most hourly. NULL for rows written before 0.1.0-beta.11';

GRANT INSERT, UPDATE ("observed_datetime", "observed_datetime_epoch") ON "security_keys"."crypto_provider_inventory" TO pqca_runtime;
