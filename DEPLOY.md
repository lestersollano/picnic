# Deploy the Picnic backend to Render

This guide deploys the Go/Gin API in [`backend/`](backend) to **Render** and
connects it to the existing Postgres, DeepSeek, Serper and S3 configuration.
The Flutter app in the repository root is **not** deployed here.

The repository now includes a Render Blueprint at [`render.yaml`](render.yaml),
so Render can create the service with the correct root directory, build command,
start command and health check.

| Setting | Value |
|---|---|
| Render service type | Web Service |
| Runtime | Go (native) |
| Repository | `lestersollano/picnic` |
| Branch | `main` |
| Root Directory | `backend` |
| Build Command | `go build -tags netgo -ldflags '-s -w' -o app ./cmd/api` |
| Start Command | `./app` |
| Health Check Path | `/healthz` |
| Suggested region | Singapore (match your Neon region) |
| Suggested plan | Free (see [Free-plan caveats](#free-plan-caveats)) |

---

## 1. Prepare the production database

The API **does not run migrations**. On startup it checks that the twelve core
tables exist and exits with an error if they do not. Migrations `002` and `003`
must also be applied, because the code reads their new columns.

### 1.1 Get the connection string

Create (or reuse) a Postgres database. Neon is recommended because the backend
is already written for it. Use the **direct** connection string, not the
`-pooler` host:

```text
postgresql://USER:PASSWORD@ep-xxxx.us-east-1.aws.neon.tech/DBNAME?sslmode=require
```

> Use the direct URL for this long-running service. The API opens a small pgx
> pool (maximum 8 connections). If you only have the pooled URL, it also works
> as `DATABASE_URL`, but the direct URL is simpler and avoids pooler limits.

### 1.2 Apply the five migrations, in order

From the repository root:

```bash
export DATABASE_URL='postgresql://USER:PASSWORD@HOST/DBNAME?sslmode=require'

psql "$DATABASE_URL" -v ON_ERROR_STOP=1 -f backend/database/migrations/001.sql
psql "$DATABASE_URL" -v ON_ERROR_STOP=1 -f backend/database/migrations/002_posts_is_removed_by_admin.sql
psql "$DATABASE_URL" -v ON_ERROR_STOP=1 -f backend/database/migrations/003_users_is_done_onboarding.sql
psql "$DATABASE_URL" -v ON_ERROR_STOP=1 -f backend/database/migrations/004_user_photos_created_at.sql
psql "$DATABASE_URL" -v ON_ERROR_STOP=1 -f backend/database/migrations/005_fridge_scan_current.sql
```

If you do not have `psql`, open the **SQL Editor** in the Neon dashboard and run
the contents of each file separately, in this order:

1. [`001.sql`](backend/database/migrations/001.sql) — all core tables and enums
2. [`002_posts_is_removed_by_admin.sql`](backend/database/migrations/002_posts_is_removed_by_admin.sql)
3. [`003_users_is_done_onboarding.sql`](backend/database/migrations/003_users_is_done_onboarding.sql)
4. [`004_user_photos_created_at.sql`](backend/database/migrations/004_user_photos_created_at.sql)
5. [`005_fridge_scan_current.sql`](backend/database/migrations/005_fridge_scan_current.sql)

`001`–`003` are **not idempotent**; do not re-run them against a database that
already has the schema. `004` and `005` use `IF NOT EXISTS`, so they are safe to
re-run if a previous attempt stopped partway through (for example after one
column was already added).

### 1.3 Verify the schema

```bash
psql "$DATABASE_URL" -c "\dt"
psql "$DATABASE_URL" -c "\d posts" | grep is_removed_by_admin
psql "$DATABASE_URL" -c "\d users" | grep is_done_onboarding
```

You should see these twelve tables (plus anything else you added):

`users`, `sessions`, `items`, `user_items`, `user_photos`, `recipes`,
`recipe_steps`, `recipe_ingredients`, `posts`, `post_images`, `post_likes`,
`post_reports`.

### 1.4 Optional: seed demo data

Only do this if you want the demo accounts in production. The seeder is
idempotent, but it creates known demo users, so skip it for a real launch.

```bash
cd backend

# Maya + the admin account
DATABASE_URL="$DATABASE_URL" go run ./cmd/seed

# Community accounts. Needs a real DEEPSEEK_API_KEY.
DATABASE_URL="$DATABASE_URL" DEEPSEEK_API_KEY='...' go run ./cmd/seed-community

cd ..
```

> `backend/.env` is loaded by the app but is not committed to Git. Exporting
> `DATABASE_URL` explicitly makes the command use the production database even
> when a local `.env` exists.

---

## 2. Commit and push the deployment configuration

```bash
git add render.yaml DEPLOY.md
git commit -m "Add Render deployment configuration"
git push origin main
```

Confirm that `backend/.env` is not part of the commit. It is already ignored by
[`backend/.gitignore`](backend/.gitignore).

---

## 3. Create the Render service

### Option A — Blueprint (recommended)

1. Sign in to [Render](https://dashboard.render.com).
2. Click **New +** → **Blueprint**.
3. Connect the GitHub account that owns `lestersollano/picnic` and select the
   repository.
4. Select branch `main` and apply the Blueprint.
5. Render reads [`render.yaml`](render.yaml) and asks for the values marked
   `sync: false`: `DATABASE_URL`, `DEEPSEEK_API_KEY` and `SERPER_API_KEY`.
   Paste the production values from your local `backend/.env`.
6. Confirm the plan and click **Apply** / **Create**.

The Blueprint intentionally does not include the S3 variables, because the
current local `backend/.env` does not have an S3 endpoint or bucket yet. Add
them under **Environment** after the service exists if you need uploads
(see [step 4](#4-environment-variables)).

Render creates one web service named `picnic-api`. If that name is already
taken in your workspace, change `name:` in `render.yaml` before applying, or
rename the service in the dashboard.

### Option B — Manual Web Service

Use this if you prefer not to apply the Blueprint:

1. Click **New +** → **Web Service**.
2. Connect the `lestersollano/picnic` repository.
3. Fill in:

   | Field | Value |
   |---|---|
   | Name | `picnic-api` |
   | Language / Runtime | Go |
   | Branch | `main` |
   | Root Directory | `backend` |
   | Build Command | `go build -tags netgo -ldflags '-s -w' -o app ./cmd/api` |
   | Start Command | `./app` |
   | Health Check Path | `/healthz` |
   | Region | Singapore (or nearest to Neon) |
   | Instance Type | Free |

4. Add the environment variables from [step 4](#4-environment-variables).
5. Click **Create Web Service**.

> The Root Directory is the important part. The repository root is a Flutter
> app, so without `backend` Render cannot find `go.mod`.

---

## 4. Environment variables

Add these under **Environment** in the Render dashboard. Do **not** set `PORT`:
Render injects it (default `10000`) and the API reads it through
[`config.go`](backend/internal/config/config.go).

### Required

| Variable | Example / value | Notes |
|---|---|---|
| `DATABASE_URL` | `postgresql://...?sslmode=require` | Neon direct URL. Required; the app exits without it. |
| `APP_ENV` | `production` | Disables Gin debug output. |

### Strongly recommended

| Variable | Value | Notes |
|---|---|---|
| `CORS_ORIGINS` | `*` | Native Flutter apps do not need CORS. If you also deploy Flutter Web, set the exact origin instead. |
| `SESSION_TTL_HOURS` | `720` | 30-day login sessions. |
| `MAX_UPLOAD_BYTES` | `10485760` | 10 MB image limit. |

### AI features

| Variable | Value | Notes |
|---|---|---|
| `DEEPSEEK_API_KEY` | your key | Required for fridge scans and `/recipes/suggest`. Without it the API still runs but those features are unavailable. |
| `DEEPSEEK_BASE_URL` | `https://api.deepseek.com` | Default. |
| `DEEPSEEK_MODEL` | `deepseek-flash` | Default. |

### Recipe images (optional)

| Variable | Value |
|---|---|
| `SERPER_API_KEY` | your Serper.dev key |
| `SERPER_BASE_URL` | `https://google.serper.dev` |
| `SERPER_COUNTRY` | `us` |
| `SERPER_LANGUAGE` | `en` |

Without Serper the app falls back to stock photos.

### Uploads / S3 (optional, required for image upload)

| Variable | Value |
|---|---|
| `AWS_ENDPOINT_URL_S3` | Neon S3 endpoint, with `https://` |
| `AWS_ACCESS_KEY_ID` | S3 access key |
| `AWS_SECRET_ACCESS_KEY` | S3 secret key |
| `AWS_REGION` | `ap-southeast-1` (or your bucket region) |
| `S3_BUCKET` | bucket name |
| `S3_PRESIGN_TTL_HOURS` | `1` |

> **Current local config check:** `backend/.env` sets the AWS access key,
> secret and region, but **not `AWS_ENDPOINT_URL_S3` or `S3_BUCKET`**. With those
> two missing, `StorageConfigured()` is false, `/healthz` reports
> `"storage": false`, and `POST /api/v1/uploads` returns
> `503 storage_unavailable`. Add the endpoint and bucket before expecting
> uploads to work.

[`render.yaml`](render.yaml) intentionally omits these S3 variables, so add them
manually under **Environment** after the service is created. Render only accepts
`sync: false` values during initial Blueprint creation.

Secrets are entered in the Render dashboard only. Never commit `backend/.env`.

---

## 5. Deploy and verify

Render builds and starts the service automatically after creation. Watch
**Logs** in the dashboard. On success you should see lines similar to:

```text
starting picnic api (env=production port=10000 ...)
listening on http://localhost:10000
```

The first build usually takes a few minutes. When the deploy shows **Live**,
verify from your machine:

```bash
export API_URL='https://picnic-api.onrender.com'   # use your real Render URL

curl -i "$API_URL/healthz"
```

Expected response:

```json
{
  "status": "ok",
  "deepseek": true,
  "serper": true,
  "storage": false
}
```

`storage` stays `false` until all four S3 settings are present. The other
booleans reflect whether the corresponding API key is set.

Test a real database-backed request:

```bash
# If you ran the seeder:
curl -X POST "$API_URL/api/v1/auth/login" \
  -H 'Content-Type: application/json' \
  -d '{"identifier":"maya@picnic.app","password":"picnic123"}'
```

A `200` with a `token` means the API reached Postgres successfully. A `500`
usually means a migration is missing; check the Render logs and step 1.3.

---

## 6. Point the Flutter app at Render

The app reads its API URL from `API_BASE_URL` at build time; see
[`lib/services/api_client.dart`](lib/services/api_client.dart). Rebuild/run with:

```bash
flutter run --dart-define=API_BASE_URL=https://picnic-api.onrender.com

# Release builds
flutter build apk --dart-define=API_BASE_URL=https://picnic-api.onrender.com
flutter build appbundle --dart-define=API_BASE_URL=https://picnic-api.onrender.com
```

Use **HTTPS**, no trailing slash. A plain HTTP URL will be blocked by Android
network security and iOS App Transport Security in release builds.

If you deploy the Flutter web build, set `CORS_ORIGINS` to that site's origin
(for example `https://picnic-app.onrender.com`) instead of `*`.

---

## 7. Updating the deployment

| Change | What to do |
|---|---|
| Go code | Push to `main`. Render auto-deploys (`autoDeployTrigger: commit`). |
| Environment variable | Edit it in **Environment**; Render restarts/redeploys the service. |
| New migration | Apply it manually with `psql` (or the Neon SQL Editor), then redeploy. |
| Force a deploy | **Manual Deploy** → **Deploy latest commit**. |

Do not add a `preDeployCommand` migration step to `render.yaml` while on the
Free plan: pre-deploy commands are only available on paid web services.

---

## 8. Troubleshooting

| Symptom | Cause / fix |
|---|---|
| Build: `go.mod requires go >= 1.27.4` | Render's native Go runtime tracks the latest stable Go and cannot be pinned. Retry the deploy after Render updates, or switch the service to a Docker image based on `golang:1.27.4`. |
| Start: `DATABASE_URL (or DATABASE_URL_POOLED) is required` | The env var was added to the wrong service or was left blank. Set it on `picnic-api` and redeploy. |
| Start: `database is missing N of 12 tables` | Run `001.sql` against the production database. |
| `500` on posts/onboarding after a successful start | `002` or `003` was not applied. Run both. |
| Health check fails / 502 | Make sure `PORT` is not set manually, the start command is `./app`, and the service is listening on `0.0.0.0` (the code uses `":" + PORT`, which does). |
| Database connection timeout | Use the direct Neon URL, include `sslmode=require`, and put the Render service in the same region as Neon. Neon's free compute can take a moment to wake. |
| `503 storage_unavailable` | Set `AWS_ENDPOINT_URL_S3` and `S3_BUCKET` in addition to the keys; redeploy. |
| AI recipes return `aiGenerated: false` | `DEEPSEEK_API_KEY` is missing/invalid, or DeepSeek is unavailable. Check `/healthz` and logs. |
| Recipe images are stock photos | `SERPER_API_KEY` is missing or the image lookup failed. This is a normal fallback. |
| App works, then sleeps | Free web services spin down after 15 minutes without traffic. The next request cold-starts in about a minute. |

Render logs are the first place to look: **Dashboard → picnic-api → Logs**.

---

## Free-plan caveats

The Free plan is fine for a demo, but not for production:

- The service **spins down after 15 minutes** of inactivity and cold-starts in
  about a minute.
- The filesystem is **ephemeral**. The API already stores images in S3, not on
  disk, which is the correct design here.
- Free services are limited to **one instance** and 750 instance hours per month.
- **Render Free Postgres expires 30 days after creation.** This guide uses Neon,
  so this does not apply unless you created a Render database instead.
- No shell access or one-off jobs on Free. Run migrations from your machine.

For an always-on API, upgrade the service to a paid instance and optionally add
a paid Render Postgres.

---

## Deployment checklist

- [ ] Production Postgres exists and `DATABASE_URL` is copied
- [ ] `001.sql`, `002` and `003` applied in order
- [ ] Twelve tables and both new columns verified
- [ ] `render.yaml` and `DEPLOY.md` pushed to `main`
- [ ] Render Blueprint or Web Service created with Root Directory `backend`
- [ ] `DATABASE_URL` and `APP_ENV=production` set
- [ ] DeepSeek/Serper/S3 variables set as needed
- [ ] Deploy is **Live**
- [ ] `GET /healthz` returns `200` with `"status": "ok"`
- [ ] Login against the deployed API returns a token
- [ ] Flutter rebuilt with `--dart-define=API_BASE_URL=https://...`
