-- Upgrade 2026-12 (fifth): the erasure event hash chain (ERASURE_EVENT:v1). Adds prev_row_hash
-- and row_hash to data_subject_erasure_events, and data_subject_erasure_chain_head. For a database
-- created before these existed; a new database gets them from 04_erasure.sql and
-- 09_roles_and_grants.sql. Run as the schema owner, in any order with the other upgrades. Safe to repeat.
-- The erasure part from 0.1.0-beta.14 on appends to the chain; run this before updating. Events
-- written before it stay outside the chain: verification counts them and does not check them.
SET search_path TO "security_keys", public;

ALTER TABLE "data_subject_erasure_events" ADD COLUMN IF NOT EXISTS "prev_row_hash" char(64) COLLATE "C" DEFAULT NULL;
ALTER TABLE "data_subject_erasure_events" ADD COLUMN IF NOT EXISTS "row_hash" char(64) COLLATE "C" DEFAULT NULL;
DO $$ BEGIN
  IF NOT EXISTS (SELECT 1 FROM pg_constraint WHERE conname = 'uk_dsee_prev'
                   AND conrelid = '"security_keys"."data_subject_erasure_events"'::regclass) THEN
    ALTER TABLE "security_keys"."data_subject_erasure_events" ADD CONSTRAINT "uk_dsee_prev" UNIQUE ("prev_row_hash");
  END IF;
  IF NOT EXISTS (SELECT 1 FROM pg_constraint WHERE conname = 'chk_dsee_chain'
                   AND conrelid = '"security_keys"."data_subject_erasure_events"'::regclass) THEN
    ALTER TABLE "security_keys"."data_subject_erasure_events"
      ADD CONSTRAINT "chk_dsee_chain" CHECK (("prev_row_hash" IS NULL) = ("row_hash" IS NULL));
  END IF;
END $$;
COMMENT ON TABLE "security_keys"."data_subject_erasure_events" IS 'Append-only (grants), hash-chained (ERASURE_EVENT:v1); replayed in event-time order after any restore of security_subject_keys';
COMMENT ON COLUMN "security_keys"."data_subject_erasure_events"."prev_row_hash" IS 'ERASURE_EVENT:v1 chain: row_hash of the previous event (64 zeros for the first); NULL only for events written before 0.1.0-beta.14';
COMMENT ON COLUMN "security_keys"."data_subject_erasure_events"."row_hash" IS 'SHA-256(prev_row_hash || ERASURE_EVENT:v1 canonical encoding of the event)';

CREATE TABLE IF NOT EXISTS "data_subject_erasure_chain_head" (
  "data_subject_erasure_chain_head_id" uuid NOT NULL,
  "chain_name" varchar(64) COLLATE "C" NOT NULL,
  "last_erasure_event_id" uuid DEFAULT NULL,
  "last_row_hash" char(64) COLLATE "C" NOT NULL,
  "updated_datetime" timestamp(6) NOT NULL,
  "unchained_event_count" bigint NOT NULL DEFAULT 0,
  "unchained_until_epoch" bigint NOT NULL DEFAULT 0,
  PRIMARY KEY ("data_subject_erasure_chain_head_id"),
  CONSTRAINT "uk_dsech_name" UNIQUE ("chain_name"),
  CONSTRAINT "chk_dsech_id" CHECK (TRUE)
);
COMMENT ON TABLE "security_keys"."data_subject_erasure_chain_head" IS 'One row, created by the library at the first erasure event (no row: the chain is empty); locked with SELECT ... FOR UPDATE while appending';
COMMENT ON COLUMN "security_keys"."data_subject_erasure_chain_head"."data_subject_erasure_chain_head_id" IS 'Surrogate key; the library finds the row by chain_name';
COMMENT ON COLUMN "security_keys"."data_subject_erasure_chain_head"."chain_name" IS 'data_subject_erasure_events';
-- A chain head created before these two columns existed (development databases only).
ALTER TABLE "data_subject_erasure_chain_head" ADD COLUMN IF NOT EXISTS "unchained_event_count" bigint NOT NULL DEFAULT 0;
ALTER TABLE "data_subject_erasure_chain_head" ADD COLUMN IF NOT EXISTS "unchained_until_epoch" bigint NOT NULL DEFAULT 0;
COMMENT ON COLUMN "security_keys"."data_subject_erasure_chain_head"."unchained_event_count" IS 'Events without hashes (written before the chain began) when the library created this row; verification requires the same count';
COMMENT ON COLUMN "security_keys"."data_subject_erasure_chain_head"."unchained_until_epoch" IS 'Newest event_datetime_epoch among those events (0: none); verification refuses an unchained event dated later';

GRANT SELECT ON "security_keys"."data_subject_erasure_chain_head" TO pqca_runtime, pqca_provisioning, pqca_policy_admin, pqca_auditor;
-- UPDATE only on the columns the library changes, so the record of where the chain began stays as
-- written (a database that ran an earlier draft of this upgrade holds UPDATE on the whole table).
REVOKE UPDATE ON "security_keys"."data_subject_erasure_chain_head" FROM pqca_erasure_operator;
GRANT SELECT, INSERT, UPDATE ("last_erasure_event_id", "last_row_hash", "updated_datetime") ON "security_keys"."data_subject_erasure_chain_head" TO pqca_erasure_operator;
