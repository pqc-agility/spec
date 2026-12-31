-- Upgrade 2027-01: signed checkpoints of the erasure event chain (AUDIT_CHECKPOINT:v1).
-- For a database created before this table existed; a new database gets it from 04_erasure.sql
-- and 09_roles_and_grants.sql. Run as the schema owner. Safe to repeat. Needed before the erasure
-- part of 0.1.0-beta.15 writes checkpoints; verification without checkpoints works without it.
SET search_path TO "security_keys", public;

-- -----------------------------------------------------------------------------
-- Signed checkpoints of the erasure event chain (AUDIT_CHECKPOINT:v1 with chain_name
-- data_subject_erasure_events, as for the audit chain). Each row records the chain at one point,
-- signed with a key the database cannot use, so a rebuilt or shortened chain fails against an
-- earlier checkpoint. Written by the erasure operator; append-only (INSERT only). Also copy each
-- checkpoint outside the database, so a deleted row is caught by the copy.
-- -----------------------------------------------------------------------------
CREATE TABLE IF NOT EXISTS "data_subject_erasure_checkpoints" (
  "checkpoint_id" uuid NOT NULL,
  "chain_name" varchar(64) COLLATE "C" NOT NULL,
  "event_count" bigint NOT NULL,
  "last_row_hash" char(64) COLLATE "C" NOT NULL,
  "last_erasure_event_id" uuid DEFAULT NULL,
  "created_epoch_ms" bigint NOT NULL,
  "signature_algorithm" varchar(64) COLLATE "C" NOT NULL,
  "signer_key_id" varchar(512) COLLATE "C" NOT NULL,
  "signature" varchar(8192) COLLATE "C" NOT NULL,
  "created_datetime" timestamp(6) NOT NULL,
  PRIMARY KEY ("checkpoint_id"),
  CONSTRAINT "chk_dsecp_ids" CHECK (TRUE),
  CONSTRAINT "chk_dsecp_count" CHECK ("event_count" >= 0 AND "created_epoch_ms" >= 0),
  CONSTRAINT "chk_dsecp_hash" CHECK (("last_row_hash" ~ '^[0-9a-f]{64}$')),
  CONSTRAINT "chk_dsecp_id" CHECK ("last_erasure_event_id" IS NULL OR TRUE)
);
COMMENT ON TABLE "security_keys"."data_subject_erasure_checkpoints" IS 'Signed checkpoints of the erasure event chain (AUDIT_CHECKPOINT:v1); INSERT only';
CREATE INDEX IF NOT EXISTS "idx_dsecp_chain" ON "security_keys"."data_subject_erasure_checkpoints" ("chain_name", "event_count");
COMMENT ON COLUMN "security_keys"."data_subject_erasure_checkpoints"."checkpoint_id" IS 'UUIDv7; signed into the checkpoint';
COMMENT ON COLUMN "security_keys"."data_subject_erasure_checkpoints"."chain_name" IS 'data_subject_erasure_events';
COMMENT ON COLUMN "security_keys"."data_subject_erasure_checkpoints"."event_count" IS 'Chained events up to and including last_erasure_event_id';
COMMENT ON COLUMN "security_keys"."data_subject_erasure_checkpoints"."last_erasure_event_id" IS 'NULL for an empty chain; signed as last_audit_event_id';
COMMENT ON COLUMN "security_keys"."data_subject_erasure_checkpoints"."signature_algorithm" IS 'ML-DSA-65';
COMMENT ON COLUMN "security_keys"."data_subject_erasure_checkpoints"."signer_key_id" IS 'KMS key ARN, Transit key name and version, or key file fingerprint';
COMMENT ON COLUMN "security_keys"."data_subject_erasure_checkpoints"."signature" IS 'Base64';

GRANT SELECT ON "security_keys"."data_subject_erasure_checkpoints" TO pqca_runtime, pqca_provisioning, pqca_policy_admin, pqca_auditor;
GRANT SELECT, INSERT ON "security_keys"."data_subject_erasure_checkpoints" TO pqca_erasure_operator;
