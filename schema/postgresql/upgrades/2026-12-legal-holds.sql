-- Upgrade 2026-12 (seventh): legal hold records. Adds data_subject_legal_holds (one row per hold,
-- with its own identifier) and legal_hold_id to data_subject_erasure_events (the hold an event
-- of hold_placed or hold_released names). For a database created before; a new database gets
-- them from 04_erasure.sql and 09_roles_and_grants.sql. Run as the schema owner. Safe to repeat.
-- The erasure part from 0.1.0-beta.14 on records every hold here; run this before updating.
-- Holds placed before have no record: releasing all holds of the subject releases them.
SET search_path TO "security_keys", public;

ALTER TABLE "data_subject_erasure_events" ADD COLUMN IF NOT EXISTS "legal_hold_id" uuid DEFAULT NULL;
COMMENT ON COLUMN "security_keys"."data_subject_erasure_events"."legal_hold_id" IS 'For hold_placed and hold_released: the hold (data_subject_legal_holds); NULL for a release of keys held with no hold record';
-- Verification looks up each hold's hold_placed and hold_released events by legal_hold_id.
CREATE INDEX IF NOT EXISTS "idx_dsee_legal_hold" ON "security_keys"."data_subject_erasure_events" ("legal_hold_id", "outcome");

-- -----------------------------------------------------------------------------
-- Legal holds (from 0.1.0-beta.14): one row per hold placed through the erasure service, with
-- its own identifier. A subject's keys carry legal_hold while at least one of its holds is open
-- (released_datetime NULL), with the reason of the latest. Releasing a hold fills its released_*
-- columns; rows are never deleted (grants). Replay after a restore of security_subject_keys sets
-- the hold flags again from the open rows. References only; no personal data.
-- -----------------------------------------------------------------------------
CREATE TABLE IF NOT EXISTS "data_subject_legal_holds" (
  "legal_hold_id" uuid NOT NULL,
  "org_id" uuid DEFAULT NULL,
  "data_subject_id" uuid NOT NULL,
  "hold_reason" varchar(200) COLLATE pqca_ci NOT NULL,
  "placed_datetime" timestamp(6) NOT NULL,
  "placed_datetime_epoch" bigint NOT NULL,
  "placed_by_sm_memb_id" uuid NOT NULL,
  "released_datetime" timestamp(6) DEFAULT NULL,
  "released_datetime_epoch" bigint DEFAULT NULL,
  "released_by_sm_memb_id" uuid DEFAULT NULL,
  "release_ref" varchar(200) COLLATE pqca_ci DEFAULT NULL,
  PRIMARY KEY ("legal_hold_id"),
  CONSTRAINT "chk_dslh_ids" CHECK (TRUE AND TRUE AND ("org_id" IS NULL OR TRUE)),
  CONSTRAINT "chk_dslh_release" CHECK (("released_datetime" IS NULL) = ("released_datetime_epoch" IS NULL) AND ("released_datetime" IS NULL) = ("released_by_sm_memb_id" IS NULL))
);
COMMENT ON TABLE "security_keys"."data_subject_legal_holds" IS 'One row per legal hold; released holds stay (no DELETE by grants)';
CREATE INDEX IF NOT EXISTS "idx_dslh_subject" ON "security_keys"."data_subject_legal_holds" ("org_id", "data_subject_id", "released_datetime");
COMMENT ON COLUMN "security_keys"."data_subject_legal_holds"."hold_reason" IS 'Reference of the hold (e.g., a matter number); no personal data';
COMMENT ON COLUMN "security_keys"."data_subject_legal_holds"."released_datetime" IS 'NULL while the hold is open';
COMMENT ON COLUMN "security_keys"."data_subject_legal_holds"."release_ref" IS 'Authorizing reference of the release; no personal data';

GRANT SELECT ON "security_keys"."data_subject_legal_holds" TO pqca_runtime, pqca_provisioning, pqca_policy_admin, pqca_auditor;
-- UPDATE only on the release columns, so who placed a hold, when and why stay as written (a
-- database that ran an earlier draft of this upgrade holds UPDATE on the whole table).
REVOKE UPDATE ON "security_keys"."data_subject_legal_holds" FROM pqca_erasure_operator;
GRANT SELECT, INSERT, UPDATE ("released_datetime", "released_datetime_epoch", "released_by_sm_memb_id", "release_ref") ON "security_keys"."data_subject_legal_holds" TO pqca_erasure_operator;
