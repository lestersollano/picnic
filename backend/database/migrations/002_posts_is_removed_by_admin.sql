-- 002_posts_is_removed_by_admin.sql
-- Marks posts an admin has removed from public view without deleting the row
-- or its existing reports.

BEGIN;

ALTER TABLE posts
    ADD COLUMN is_removed_by_admin boolean NOT NULL DEFAULT false;

COMMENT ON COLUMN posts.is_removed_by_admin IS
    'True when an admin removed the post from public feeds.';

COMMIT;
