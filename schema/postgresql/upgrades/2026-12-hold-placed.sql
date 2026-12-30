-- Upgrade 2026-12 (fourth): the erasure event outcome hold_placed, recorded when a legal hold is
-- placed, so that replay_erasure_events re-applies holds after a restore of security_subject_keys.
-- For a database created before; a new database gets it from 04_erasure.sql. Run as the schema
-- owner. Safe to repeat. Run it before updating the services that place legal holds.
SET search_path TO "security_keys", public;

ALTER TABLE "data_subject_erasure_events"
  DROP CONSTRAINT IF EXISTS "data_subject_erasure_events_outcome_check";
ALTER TABLE "data_subject_erasure_events"
  ADD CONSTRAINT "data_subject_erasure_events_outcome_check" CHECK ("outcome" IN ('executed','deferred_legal_hold','hold_released','requested','deferred_retention','retention_set','retention_released','trigger_recorded','cancelled','reinstated','hold_placed','replayed'));
COMMENT ON COLUMN "security_keys"."data_subject_erasure_events"."request_ref" IS 'Authorizing request reference (for hold_placed, the hold reason; for replayed, the replay with its since time); no personal data';
