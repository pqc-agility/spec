-- Upgrade 2026-12 (fourth): the erasure event outcome hold_placed, recorded when a legal hold is
-- placed, so that replay_erasure_events re-applies holds after a restore of security_subject_keys.
-- For a database created before; a new database gets it from 04_erasure.sql. Run as the schema
-- owner. Safe to repeat. Run it before updating the services that place legal holds.
USE `security_keys`;

ALTER TABLE `data_subject_erasure_events`
  MODIFY `outcome` enum('executed','deferred_legal_hold','hold_released','requested','deferred_retention','retention_set','retention_released','trigger_recorded','cancelled','reinstated','hold_placed','replayed') CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
  MODIFY `request_ref` varchar(200) NOT NULL COMMENT 'Authorizing request reference (for hold_placed, the hold reason; for replayed, the replay with its since time); no personal data';
