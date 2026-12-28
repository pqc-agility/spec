-- Upgrade 2026-12: crypto_provider_inventory.connections_json, the TLS each node's outbound
-- connections accept (CBOM protocol entries). For a database created before this column
-- existed; a new database gets it from 03_operations.sql. Run as the schema owner. Safe to repeat.
-- Engines from 0.1.0-beta.10 on write this column when they start, so run this before updating.
SET search_path TO "security_keys", public;

ALTER TABLE "crypto_provider_inventory" ADD COLUMN IF NOT EXISTS "connections_json" jsonb DEFAULT NULL;
COMMENT ON COLUMN "security_keys"."crypto_provider_inventory"."connections_json" IS 'Outbound connections of the node and the TLS each accepts: [{connection, env_prefix, tls: [{version, cipher_suites, key_exchange_groups}]}]; NULL when not recorded (engines before 0.1.0-beta.10)';
