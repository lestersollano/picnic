-- 005_fridge_scan_current.sql
-- Groups fridge photos by the scan that produced them and tracks which scan is
-- currently on the pantry page. The current scan only moves forward when the
-- user runs the AI recipe step, so simply taking new photos does not replace
-- the pantry's current images.

BEGIN;

ALTER TABLE user_photos
    ADD COLUMN IF NOT EXISTS scan_id uuid;

ALTER TABLE users
    ADD COLUMN IF NOT EXISTS current_fridge_scan_id uuid;

CREATE INDEX IF NOT EXISTS user_photos_user_id_scan_id_idx
    ON user_photos (user_id, scan_id);

COMMENT ON COLUMN user_photos.scan_id IS
    'The fridge scan that uploaded this photo.';

COMMENT ON COLUMN users.current_fridge_scan_id IS
    'The scan whose photos are shown on the pantry page.';

COMMIT;
