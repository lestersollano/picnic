# Picnic backend

Go + Gin API for the Picnic Flutter app. It is built directly on
[database/migrations/001.sql](database/migrations/001.sql) and never alters the
schema at runtime.

## Stack

- Go 1.27, Gin, pgx/v5 (PostgreSQL)
- Opaque session tokens, SHA-256 hashed in `sessions.token_hash`
- bcrypt password hashes
- DeepSeek `deepseek-flash` vision for fridge ingredient detection
- Serper.dev Google Images API for AI-generated recipe photos
- Neon S3-compatible object storage for user images

## Run

```bash
cd backend
cp .env.example .env        # fill in the real values
go run ./cmd/seed           # idempotent demo data
go run ./cmd/seed-community # demo users with AI-generated recipes and posts
go run ./cmd/api            # http://localhost:8080
```

`cmd/seed-community` calls the same DeepSeek recipe generator as
`POST /api/v1/recipes/suggest` for each new account's pantry, saves every
generated recipe under that account, and publishes one as a feed post. It
requires `DEEPSEEK_API_KEY`; Serper is optional and falls back to stock photos.
Re-running it is safe: accounts that already have a post are skipped.

The API verifies that all twelve tables from `001.sql` exist and exits with a
clear message otherwise. It does not run migrations.

Demo accounts created by the seeder:

| Account | Password | Role |
|---|---|---|
| `maya@picnic.app` / `maya_cooks` | `picnic123` | user |
| `admin@picnic.app` / `picnic_admin` | `picnic123` | admin |
| `jules@picnic.app` / `jules.cooks` | `picnic123` | user |
| `amara@picnic.app` / `amara.eats` | `picnic123` | user |
| `ren@picnic.app` / `ren.picnic` | `picnic123` | user |
| `tala@picnic.app` / `tala.bites` | `picnic123` | user |

All demo users use the password `picnic123`. The four community accounts are
created by `cmd/seed-community`; `cmd/seed` only creates Maya and the admin.

## Environment

| Variable | Required | Default | Notes |
|---|---|---|---|
| `DATABASE_URL` | yes | - | Neon direct or pooled URL |
| `PORT` | no | `8080` | HTTP port |
| `APP_ENV` | no | `development` | `production` disables Gin debug mode |
| `SESSION_TTL_HOURS` | no | `720` | 30 days |
| `CORS_ORIGINS` | no | `*` | Comma-separated origins |
| `MAX_UPLOAD_BYTES` | no | `10485760` | Per-image size limit |
| `DEEPSEEK_API_KEY` | for scans | - | Enables fridge detection |
| `DEEPSEEK_BASE_URL` | no | `https://api.deepseek.com` | |
| `DEEPSEEK_MODEL` | no | `deepseek-flash` | Multimodal model |
| `SERPER_API_KEY` | for AI images | - | Serper.dev API key |
| `SERPER_BASE_URL` | no | `https://google.serper.dev` | Serper API base URL |
| `SERPER_COUNTRY` | no | `us` | Google Images `gl` value |
| `SERPER_LANGUAGE` | no | `en` | Google Images `hl` value |
| `AWS_ENDPOINT_URL_S3` | for uploads | - | Neon storage endpoint |
| `AWS_ACCESS_KEY_ID` | for uploads | - | |
| `AWS_SECRET_ACCESS_KEY` | for uploads | - | |
| `AWS_REGION` | no | `ap-southeast-1` | |
| `S3_BUCKET` | for uploads | - | |
| `S3_PRESIGN_TTL_HOURS` | no | `1` | Download URL lifetime |

## Authentication

Register or sign in, then send the returned token on every protected request:

```http
Authorization: Bearer <token>
```

The raw token is never stored. Only its SHA-256 hash is written to
`sessions.token_hash`. Logout sets `sessions.revoked_at`; expired or revoked
sessions return `401 invalid_session`.

```bash
curl -X POST http://localhost:8080/api/v1/auth/login \
  -H 'Content-Type: application/json' \
  -d '{"identifier":"maya@picnic.app","password":"picnic123"}'
```

## Endpoints

### Auth and profile

| Method | Route | Auth |
|---|---|---|
| `POST` | `/api/v1/auth/register` | public |
| `POST` | `/api/v1/auth/login` | public |
| `POST` | `/api/v1/auth/logout` | bearer |
| `GET` | `/api/v1/auth/me` | bearer |
| `PATCH` | `/api/v1/users/me` | bearer |
| `POST` | `/api/v1/users/me/onboarding` | bearer |

Register body: `username`, `email`, `password`, `displayName`, optional
`avatarUrl`. Login accepts `identifier` (email or username) or `email`.
`PATCH /users/me` accepts `displayName`, `username`, `avatarUrl`, and
`clearAvatar`. The account payload includes `isDoneOnboarding`; calling
`POST /users/me/onboarding` marks the welcome tour as seen and returns the
updated user.

### Feed and posts

| Method | Route | Auth |
|---|---|---|
| `GET` | `/api/v1/feed?limit=20&offset=0` | optional |
| `POST` | `/api/v1/posts` | bearer |
| `GET` | `/api/v1/posts/:id` | optional |
| `DELETE` | `/api/v1/posts/:id` | owner/admin |
| `POST` | `/api/v1/posts/:id/like` | bearer |
| `DELETE` | `/api/v1/posts/:id/like` | bearer |
| `POST` | `/api/v1/posts/:id/report` | bearer |

Create a post with:

```json
{
  "recipeId": "<uuid>",
  "caption": "Sunday market haul",
  "imageKeys": ["s3://uploads/users/<uuid>/uploads/<uuid>.jpg"]
}
```

`imageKeys` come from `POST /api/v1/uploads`. `imageUrls` is also accepted for
seeded/external HTTP(S) images. Up to six images per post.

The feed response contains author summaries, a recipe summary, resolved image
URLs, `likeCount`, `likedByMe`, `isMine`, and `isRemovedByAdmin`. S3 references
are converted to short-lived presigned URLs on every response.

Posts an admin removed are hidden from the feed for everyone except their
author. `GET /posts/:id` likewise returns `404` to other users while the author
(and admins) can still load the post.

### Recipes and pantry

| Method | Route | Auth |
|---|---|---|
| `GET` | `/api/v1/recipes?q=&limit=20&offset=0` | optional bearer |
| `GET` | `/api/v1/recipes/:id` | optional bearer |
| `POST` | `/api/v1/recipes` | bearer |
| `DELETE` | `/api/v1/recipes/:id` | bearer (owner) |
| `POST` | `/api/v1/recipes/suggest` | bearer |
| `POST` | `/api/v1/recipes/suggest/more` | bearer |
| `GET` | `/api/v1/me/items` | bearer |
| `PUT` | `/api/v1/me/items` | bearer |

Suggest body:

```json
{ "items": ["eggs", "spinach", "cheddar cheese"], "savePantry": true }
```

The endpoint now does two things:

1. Asks `deepseek-flash` for fresh recipes with the `deepseek_web_search`
   server tool enabled: two ready-to-make recipes and two that are missing a few
   ingredients. It then looks up a dish photo through the Serper.dev Google
   Images API and saves both to `recipes` owned by the signed-in user. These are
   private until the user posts about one. If Serper is not configured, returns
   no usable image, or the returned URL cannot be loaded, a stable stock photo
   is used instead.
2. Returns the accessible recipes that already exist, so the Flutter results
   page can show an **Existing recipes** section.

Response:

```json
{
  "generatedReadyToMake": [],
  "generatedNeedToBuy": [],
  "existingRecipes": [],
  "sources": [{ "title": "...", "url": "https://..." }],
  "aiGenerated": true,
  "webSearchUsed": true,
  "warning": "",
  "pantry": []
}
```

Each generated suggestion includes `ingredientsUsed` and
`ingredientsMissing`. `readyToMake` and `needToBuy` are kept as aliases of the
generated lists. `savePantry` defaults to `true`. If the model or web search is
unavailable, `aiGenerated` is false, `warning` explains why, and
`existingRecipes` is still returned. The generator also retries the
missing-ingredient group with an explicit list of ingredients outside the
pantry, so that section is not left empty when a balanced prompt returns only
ready recipes. If a section is still empty, the endpoint fills it from the
library (up to two recipes) instead of returning a blank strip.

`POST /api/v1/recipes/suggest/more` writes one extra recipe when the user
overscrolls past the end of a results strip. Body:

```json
{ "items": ["eggs", "spinach"], "section": "ready" }
```

`section` is `ready` or `missing`. The response uses the same
`readyToMake`/`needToBuy` arrays so the app can merge by the recipe's actual
pantry coverage.

### Recipe visibility

A recipe is readable when:

- the viewer owns it, **or**
- at least one post references it.

Posting is the explicit share action. Private recipes owned by another user
return `404` from detail, list and post-creation endpoints. Anonymous callers
see only recipes that have been posted.

The AI generator also treats salt, pepper, water and cooking oil as staples,
and understands quantified ingredient strings such as `"100 g fresh spinach"`
when comparing a generated recipe with the pantry.

Every AI-written item name is passed through
[`internal/foodname`](internal/foodname/foodname.go) before it is saved or
shown. The normalizer keeps only the generic ingredient, so model output such
as `"spoiled milk"`, `"3 spoons olive oil"`, `"bottled water"` or
`"2 medium tomatoes, diced"` becomes `milk`, `olive oil`, `water` and
`tomatoes`. Both AI prompts also state the rule and include good/bad examples.

### Images and fridge detection

| Method | Route | Auth |
|---|---|---|
| `POST` | `/api/v1/uploads` | bearer |
| `POST` | `/api/v1/fridge/scan` | bearer |
| `GET` | `/api/v1/me/fridge` | bearer |

Upload one multipart image in the `file` field:

```bash
curl -X POST http://localhost:8080/api/v1/uploads \
  -H "Authorization: Bearer $TOKEN" \
  -F "file=@fridge.jpg"
```

Response: `{ "key": "s3://...", "url": "https://...", "imageUrl": "..." }`.

Scan one to six multipart images in repeated `photos` fields:

```bash
curl -X POST http://localhost:8080/api/v1/fridge/scan \
  -H "Authorization: Bearer $TOKEN" \
  -F "photos=@shelf.jpg" \
  -F "photos=@drawer.jpg"
```

Response:

```json
{
  "items": [{ "name": "eggs", "confidence": "high" }],
  "photos": [{ "id": "...", "imageUrl": "https://...", "sequence": 0 }]
}
```

The detector receives the current item catalog as preferred vocabulary so
names line up with recipe ingredients; the catalog is normalized first, so old
descriptive rows cannot steer new scans. Photos are stored in `user_photos`.

`GET /api/v1/me/fridge` returns the current fridge overview used by the
Flutter **Pantry** tab: the saved pantry items and the photos from the scan the
user last ran the AI recipe step on, in capture order.

```json
{
  "items": [{ "id": "...", "name": "eggs" }],
  "photos": [{ "id": "...", "imageUrl": "https://...", "sequence": 0 }]
}
```

Photos are grouped by scan (`user_photos.scan_id`) and the current scan is
tracked on `users.current_fridge_scan_id`. Taking new photos does not change the
current images; `POST /api/v1/recipes/suggest` with `savePantry` promotes the
latest scan, so the pantry page switches images only after those AI recipe steps
run. Apply migrations `004_user_photos_created_at.sql` and
`005_fridge_scan_current.sql`.

### Admin

| Method | Route | Auth |
|---|---|---|
| `GET` | `/api/v1/admin/users` | admin |
| `PATCH` | `/api/v1/admin/users/:id/role` | admin |
| `GET` | `/api/v1/admin/reports?status=pending` | admin |
| `PATCH` | `/api/v1/admin/reports/:id` | admin |
| `PATCH` | `/api/v1/admin/posts/:id` | admin |

`GET /admin/users` returns every account, admins first. Change a role with:

```json
{ "role": "admin" }
```

`role` must be `admin` or `user`. An admin cannot change their own role, so
the signed-in moderator cannot lock themselves out by accident.

Report status values: `pending`, `resolved`.

Moderate a whole reported post with:

```json
{ "action": "keep" }
```

`keep` resolves every report on the post. `remove` resolves the reports and sets
`posts.is_removed_by_admin`, hiding the post from public feeds without deleting
it. Both return `{ "post": {...}, "resolvedCount": n }`.

## Schema boundaries

`001.sql` has no follow, saved-recipe, profile-preference, or scan-history
tables. The API intentionally does not pretend otherwise. The Flutter account
screen shows only display name, username, email and avatar; the unsupported
sections were removed rather than faked.

## Tests

```bash
go test ./...
go vet ./...
```

The live smoke checks used during development covered registration, login,
logout, feed loading, likes, recipes, suggestions, S3 upload/download, DeepSeek
vision detection, post creation/deletion, and admin reports.
