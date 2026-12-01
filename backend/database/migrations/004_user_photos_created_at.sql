-- 004_user_photos_created_at.sql
-- Fridge photos need a timestamp so GET /api/v1/me/fridge can return the
-- most recent photos instead of every picture ever uploaded.

BEGIN;

ALTER TABLE user_photos
    ADD COLUMN IF NOT EXISTS created_at timestamptz NOT NULL DEFAULT now();

COMMENT ON COLUMN user_photos.created_at IS
    'When the fridge photo was stored; newest rows are shown first.';

CREATE INDEX IF NOT EXISTS user_photos_user_id_created_at_idx
    ON user_photos (user_id, created_at DESC);

COMMIT;
