-- 003_users_is_done_onboarding.sql
-- Tracks whether a user has completed the in-app onboarding flow. Existing
-- accounts default to false so they are asked to finish it after the next login.

BEGIN;

ALTER TABLE users
    ADD COLUMN is_done_onboarding boolean NOT NULL DEFAULT false;

COMMENT ON COLUMN users.is_done_onboarding IS
    'True once the user has completed onboarding.';

COMMIT;
