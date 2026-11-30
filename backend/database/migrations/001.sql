-- 001_init_schema.sql
-- Initial schema. Requires PostgreSQL 13+ (gen_random_uuid() is built in).

BEGIN;

-- ---------------------------------------------------------------------------
-- Enum types
-- ---------------------------------------------------------------------------
CREATE TYPE user_role         AS ENUM ('user', 'admin');
CREATE TYPE recipe_difficulty AS ENUM ('easy', 'medium', 'hard');
CREATE TYPE report_status     AS ENUM ('resolved', 'pending');

-- ---------------------------------------------------------------------------
-- Tables
-- ---------------------------------------------------------------------------
CREATE TABLE users (
    id            uuid        NOT NULL DEFAULT gen_random_uuid(),
    username      text        NOT NULL,
    email         text        NOT NULL,
    password_hash text        NOT NULL,
    display_name  text        NOT NULL,
    avatar_url    text,
    role          user_role   NOT NULL DEFAULT 'user',
    created_at    timestamptz NOT NULL DEFAULT now(),
    updated_at    timestamptz NOT NULL DEFAULT now(),
    CONSTRAINT users_pkey PRIMARY KEY (id),
    CONSTRAINT users_username_key UNIQUE (username),
    CONSTRAINT users_email_key UNIQUE (email)
);

CREATE TABLE sessions (
    id           uuid        NOT NULL DEFAULT gen_random_uuid(),
    user_id      uuid        NOT NULL,
    token_hash   text        NOT NULL,
    created_at   timestamptz NOT NULL DEFAULT now(),
    last_used_at timestamptz NOT NULL DEFAULT now(),
    expires_at   timestamptz NOT NULL,
    revoked_at   timestamptz,
    CONSTRAINT sessions_pkey PRIMARY KEY (id),
    CONSTRAINT sessions_token_hash_key UNIQUE (token_hash),
    CONSTRAINT sessions_user_id_fkey FOREIGN KEY (user_id)
        REFERENCES users (id) ON DELETE CASCADE
);

CREATE TABLE items (
    id   uuid NOT NULL DEFAULT gen_random_uuid(),
    name text NOT NULL,
    CONSTRAINT items_pkey PRIMARY KEY (id)
);

CREATE TABLE user_items (
    id      uuid NOT NULL DEFAULT gen_random_uuid(),
    user_id uuid NOT NULL,
    item_id uuid NOT NULL,
    CONSTRAINT user_items_pkey PRIMARY KEY (id),
    CONSTRAINT user_items_user_id_fkey FOREIGN KEY (user_id)
        REFERENCES users (id) ON DELETE CASCADE,
    CONSTRAINT user_items_item_id_fkey FOREIGN KEY (item_id)
        REFERENCES items (id) ON DELETE CASCADE
);

CREATE TABLE user_photos (
    id        uuid NOT NULL DEFAULT gen_random_uuid(),
    user_id   uuid NOT NULL,
    image_url text NOT NULL,
    CONSTRAINT user_photos_pkey PRIMARY KEY (id),
    CONSTRAINT user_photos_user_id_fkey FOREIGN KEY (user_id)
        REFERENCES users (id) ON DELETE CASCADE
);

CREATE TABLE recipes (
    id                     uuid              NOT NULL DEFAULT gen_random_uuid(),
    title                  text              NOT NULL,
    image_url              text              NOT NULL,
    kcal                   integer           NOT NULL,
    grams_protein          integer           NOT NULL,
    grams_fat              integer           NOT NULL,
    description            text              NOT NULL,
    difficulty             recipe_difficulty NOT NULL,
    owner_id               uuid              NOT NULL,
    serving                integer           NOT NULL,
    estimated_time_minutes integer           NOT NULL,
    created_at             timestamptz       NOT NULL,
    CONSTRAINT recipes_pkey PRIMARY KEY (id),
    CONSTRAINT recipes_owner_id_fkey FOREIGN KEY (owner_id)
        REFERENCES users (id) ON DELETE CASCADE
);

CREATE TABLE recipe_steps (
    id          uuid    NOT NULL DEFAULT gen_random_uuid(),
    instruction text    NOT NULL,
    sequence    integer NOT NULL,
    recipe_id   uuid    NOT NULL,
    CONSTRAINT recipe_steps_pkey PRIMARY KEY (id),
    CONSTRAINT recipe_steps_recipe_id_fkey FOREIGN KEY (recipe_id)
        REFERENCES recipes (id) ON DELETE CASCADE
);

CREATE TABLE recipe_ingredients (
    id        uuid NOT NULL DEFAULT gen_random_uuid(),
    item_id   uuid NOT NULL,
    recipe_id uuid NOT NULL,
    CONSTRAINT recipe_ingredients_pkey PRIMARY KEY (id),
    CONSTRAINT recipe_ingredients_item_id_fkey FOREIGN KEY (item_id)
        REFERENCES items (id) ON DELETE CASCADE,
    CONSTRAINT recipe_ingredients_recipe_id_fkey FOREIGN KEY (recipe_id)
        REFERENCES recipes (id) ON DELETE CASCADE
);

CREATE TABLE posts (
    id         uuid        NOT NULL DEFAULT gen_random_uuid(),
    author_id  uuid        NOT NULL,
    recipe_id  uuid        NOT NULL,
    caption    text,
    created_at timestamptz NOT NULL DEFAULT now(),
    updated_at timestamptz NOT NULL DEFAULT now(),
    CONSTRAINT posts_pkey PRIMARY KEY (id),
    CONSTRAINT posts_author_id_fkey FOREIGN KEY (author_id)
        REFERENCES users (id) ON DELETE CASCADE,
    CONSTRAINT posts_recipe_id_fkey FOREIGN KEY (recipe_id)
        REFERENCES recipes (id) ON DELETE CASCADE
);

CREATE TABLE post_images (
    id        uuid    NOT NULL DEFAULT gen_random_uuid(),
    image_url text    NOT NULL,
    post_id   uuid    NOT NULL,
    sequence  integer NOT NULL,
    CONSTRAINT post_images_pkey PRIMARY KEY (id),
    CONSTRAINT post_images_post_id_fkey FOREIGN KEY (post_id)
        REFERENCES posts (id) ON DELETE CASCADE
);

CREATE TABLE post_likes (
    id         uuid        NOT NULL DEFAULT gen_random_uuid(),
    user_id    uuid        NOT NULL,
    post_id    uuid        NOT NULL,
    created_at timestamptz NOT NULL DEFAULT now(),
    CONSTRAINT post_likes_pkey PRIMARY KEY (id),
    CONSTRAINT post_likes_user_id_fkey FOREIGN KEY (user_id)
        REFERENCES users (id) ON DELETE CASCADE,
    CONSTRAINT post_likes_post_id_fkey FOREIGN KEY (post_id)
        REFERENCES posts (id) ON DELETE CASCADE
);

CREATE TABLE post_reports (
    id          uuid          NOT NULL DEFAULT gen_random_uuid(),
    post_id     uuid          NOT NULL,
    reason      text          NOT NULL,
    reporter_id uuid          NOT NULL,
    created_at  timestamptz   NOT NULL,
    updated_at  timestamptz   NOT NULL,
    status      report_status NOT NULL DEFAULT 'pending',
    CONSTRAINT post_reports_pkey PRIMARY KEY (id),
    -- NOTE: the source diagram shows post_id -> users.id; posts.id is used here
    -- because post_id identifies the reported post.
    CONSTRAINT post_reports_post_id_fkey FOREIGN KEY (post_id)
        REFERENCES posts (id) ON DELETE CASCADE,
    CONSTRAINT post_reports_reporter_id_fkey FOREIGN KEY (reporter_id)
        REFERENCES users (id) ON DELETE CASCADE
);

-- ---------------------------------------------------------------------------
-- Indexes on foreign keys (PostgreSQL does not create these automatically)
-- ---------------------------------------------------------------------------
CREATE INDEX sessions_user_id_idx          ON sessions (user_id);
CREATE INDEX user_items_user_id_idx        ON user_items (user_id);
CREATE INDEX user_items_item_id_idx        ON user_items (item_id);
CREATE INDEX user_photos_user_id_idx       ON user_photos (user_id);
CREATE INDEX recipes_owner_id_idx          ON recipes (owner_id);
CREATE INDEX recipe_steps_recipe_id_idx    ON recipe_steps (recipe_id);
CREATE INDEX recipe_ingredients_item_id_idx   ON recipe_ingredients (item_id);
CREATE INDEX recipe_ingredients_recipe_id_idx ON recipe_ingredients (recipe_id);
CREATE INDEX posts_author_id_idx           ON posts (author_id);
CREATE INDEX posts_recipe_id_idx           ON posts (recipe_id);
CREATE INDEX post_images_post_id_idx       ON post_images (post_id);
CREATE INDEX post_likes_user_id_idx        ON post_likes (user_id);
CREATE INDEX post_likes_post_id_idx        ON post_likes (post_id);
CREATE INDEX post_reports_post_id_idx      ON post_reports (post_id);
CREATE INDEX post_reports_reporter_id_idx  ON post_reports (reporter_id);

COMMIT;