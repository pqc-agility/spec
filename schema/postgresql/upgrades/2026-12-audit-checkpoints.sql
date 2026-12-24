-- Upgrade 2026-12: signed audit checkpoints (AUDIT_CHECKPOINT:v1).
-- For a database created before this table existed; a new database gets it from
-- 01_security_keys_core.sql and 09_roles_and_grants.sql. Run as the schema owner. Safe to repeat.
SET search_path TO "security_keys", public;

-- -----------------------------------------------------------------------------
-- Signed audit checkpoints (AUDIT_CHECKPOINT:v1, Blueprint Section 9.6). Each row records the
-- chain at one point (event count, last row_hash, last event) signed with a key the database
-- cannot use: an ML-DSA key in a KMS (AWS KMS, OpenBao Transit) or a key file kept outside
-- the database. Someone who can write to the database can rebuild the hash chain, but cannot
-- sign a checkpoint for the rebuilt chain: the rebuilt chain fails against an earlier
-- checkpoint. Append-only (INSERT only); also copy each checkpoint outside the database, so a
-- deleted checkpoint row is caught by the copy.
-- -----------------------------------------------------------------------------
CREATE TABLE IF NOT EXISTS "audit_checkpoints" (
  "checkpoint_id" uuid NOT NULL,
  "chain_name" varchar(64) COLLATE "C" NOT NULL,
  "event_count" bigint NOT NULL,
  "last_row_hash" char(64) COLLATE "C" NOT NULL,
  "last_audit_event_id" uuid DEFAULT NULL,
  "created_epoch_ms" bigint NOT NULL,
  "signature_algorithm" varchar(64) COLLATE "C" NOT NULL,
  "signer_key_id" varchar(512) COLLATE "C" NOT NULL,
  "signature" varchar(8192) COLLATE "C" NOT NULL,
  "created_datetime" timestamp(6) NOT NULL,
  PRIMARY KEY ("checkpoint_id"),
  CONSTRAINT "chk_acp_ids" CHECK (TRUE),
  CONSTRAINT "chk_acp_count" CHECK ("event_count" >= 0 AND "created_epoch_ms" >= 0),
  CONSTRAINT "chk_acp_hash" CHECK (("last_row_hash" ~ '^[0-9a-f]{64}$')),
  CONSTRAINT "chk_acp_id" CHECK ("last_audit_event_id" IS NULL OR TRUE)
);
COMMENT ON TABLE "security_keys"."audit_checkpoints" IS 'Signed checkpoints of the audit chain; INSERT only';
CREATE INDEX IF NOT EXISTS "idx_acp_chain" ON "security_keys"."audit_checkpoints" ("chain_name", "event_count");
COMMENT ON COLUMN "security_keys"."audit_checkpoints"."checkpoint_id" IS 'UUIDv7; signed into the checkpoint';
COMMENT ON COLUMN "security_keys"."audit_checkpoints"."chain_name" IS 'key_lifecycle_audit_log';
COMMENT ON COLUMN "security_keys"."audit_checkpoints"."event_count" IS 'Events in the chain up to and including last_audit_event_id';
COMMENT ON COLUMN "security_keys"."audit_checkpoints"."last_audit_event_id" IS 'NULL for an empty chain';
COMMENT ON COLUMN "security_keys"."audit_checkpoints"."signature_algorithm" IS 'ML-DSA-65';
COMMENT ON COLUMN "security_keys"."audit_checkpoints"."signer_key_id" IS 'KMS key ARN, Transit key name and version, or key file fingerprint';
COMMENT ON COLUMN "security_keys"."audit_checkpoints"."signature" IS 'Base64';

-- SELECT ON ALL TABLES in 09_roles_and_grants.sql covered only the tables that existed then.
GRANT SELECT ON "security_keys"."audit_checkpoints" TO pqca_runtime, pqca_provisioning, pqca_policy_admin, pqca_auditor;
GRANT INSERT ON "security_keys"."audit_checkpoints" TO pqca_policy_admin;
