-- Upgrade 2026-12 (sixth): surrogate primary keys on the head tables audit_chain_head and
-- data_subject_erasure_head (a UUID identifier; the name the library finds the row by stays
-- unique), and INSERT for the roles that write them: from 0.1.0-beta.14 the library creates a
-- head row itself, with its own UUIDv7, when it first needs one. A row that already exists gets
-- its identifier here, once (a UUIDv7 formed in SQL). For a database created before; a new
-- database gets the tables from 01_security_keys_core.sql and 04_erasure.sql, with no rows.
-- Run as the schema owner, after 2026-12-erasure-head.sql. Safe to repeat.
SET search_path TO "security_keys", public;

-- audit_chain_head
ALTER TABLE "audit_chain_head" ADD COLUMN IF NOT EXISTS "audit_chain_head_id" uuid;
UPDATE "audit_chain_head" SET "audit_chain_head_id" = uuidv7() WHERE "chain_name" = 'key_lifecycle_audit_log' AND "audit_chain_head_id" IS NULL;
ALTER TABLE "audit_chain_head" ALTER COLUMN "audit_chain_head_id" SET NOT NULL;
DO $$ BEGIN
  IF NOT EXISTS (SELECT 1 FROM pg_constraint WHERE conname = 'uk_ach_name'
                   AND conrelid = '"security_keys"."audit_chain_head"'::regclass) THEN
    ALTER TABLE "security_keys"."audit_chain_head" DROP CONSTRAINT "audit_chain_head_pkey";
    ALTER TABLE "security_keys"."audit_chain_head" ADD PRIMARY KEY ("audit_chain_head_id");
    ALTER TABLE "security_keys"."audit_chain_head" ADD CONSTRAINT "uk_ach_name" UNIQUE ("chain_name");
    ALTER TABLE "security_keys"."audit_chain_head" ADD CONSTRAINT "chk_ach_id" CHECK (TRUE);
  END IF;
END $$;
COMMENT ON COLUMN "security_keys"."audit_chain_head"."audit_chain_head_id" IS 'Surrogate key; the library finds the row by chain_name';

-- data_subject_erasure_head
ALTER TABLE "data_subject_erasure_head" ADD COLUMN IF NOT EXISTS "data_subject_erasure_head_id" uuid;
UPDATE "data_subject_erasure_head" SET "data_subject_erasure_head_id" = uuidv7() WHERE "head_name" = 'data_subject_keys' AND "data_subject_erasure_head_id" IS NULL;
ALTER TABLE "data_subject_erasure_head" ALTER COLUMN "data_subject_erasure_head_id" SET NOT NULL;
DO $$ BEGIN
  IF NOT EXISTS (SELECT 1 FROM pg_constraint WHERE conname = 'uk_dseh_name'
                   AND conrelid = '"security_keys"."data_subject_erasure_head"'::regclass) THEN
    ALTER TABLE "security_keys"."data_subject_erasure_head" DROP CONSTRAINT "data_subject_erasure_head_pkey";
    ALTER TABLE "security_keys"."data_subject_erasure_head" ADD PRIMARY KEY ("data_subject_erasure_head_id");
    ALTER TABLE "security_keys"."data_subject_erasure_head" ADD CONSTRAINT "uk_dseh_name" UNIQUE ("head_name");
    ALTER TABLE "security_keys"."data_subject_erasure_head" ADD CONSTRAINT "chk_dseh_id" CHECK (TRUE);
  END IF;
END $$;
COMMENT ON COLUMN "security_keys"."data_subject_erasure_head"."data_subject_erasure_head_id" IS 'Surrogate key; the library finds the row by head_name';

GRANT INSERT, UPDATE ON "security_keys"."audit_chain_head" TO pqca_provisioning;
GRANT INSERT, UPDATE ON "security_keys"."audit_chain_head" TO pqca_policy_admin;
GRANT SELECT, INSERT, UPDATE ON "security_keys"."data_subject_erasure_head" TO pqca_erasure_operator;
