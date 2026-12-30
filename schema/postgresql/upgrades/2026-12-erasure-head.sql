-- Upgrade 2026-12 (third): data_subject_erasure_head, the erasure counter read by the key change
-- check before each operation. For a database created before this table existed; a new database
-- gets it from 04_erasure.sql and 09_roles_and_grants.sql. Run as the schema owner. Safe to repeat.
-- Engines from 0.1.0-beta.13 on read it when the key change check is on (the default); run this
-- before updating. From 0.1.0-beta.14 the library creates its one row at the first deletion of
-- subject keys; 0.1.0-beta.13 engines need that row, so update them to 0.1.0-beta.14 too.
SET search_path TO "security_keys", public;

CREATE TABLE IF NOT EXISTS "data_subject_erasure_head" (
  "head_name" varchar(64) COLLATE "C" NOT NULL,
  "erasure_count" bigint NOT NULL DEFAULT 0,
  "updated_datetime" timestamp(6) NOT NULL,
  PRIMARY KEY ("head_name"),
  CONSTRAINT "chk_dseh_count" CHECK ("erasure_count" >= 0)
);
COMMENT ON TABLE "security_keys"."data_subject_erasure_head" IS 'One row; UPDATE only, in the transaction that deletes subject keys';
COMMENT ON COLUMN "security_keys"."data_subject_erasure_head"."head_name" IS 'data_subject_keys';
COMMENT ON COLUMN "security_keys"."data_subject_erasure_head"."erasure_count" IS 'Deletions of subject keys so far';

GRANT SELECT ON "security_keys"."data_subject_erasure_head" TO pqca_runtime, pqca_provisioning, pqca_policy_admin, pqca_auditor;
GRANT SELECT, UPDATE ON "security_keys"."data_subject_erasure_head" TO pqca_erasure_operator;
