# picnic

**Fridge to Recipes** — a Flutter app backed by a Go/Gin API. Photograph your
fridge, review the ingredients DeepSeek spots, and get fresh recipes you can cook
right now or with a quick shopping trip. Cook something good, share it with the
community, and see what everyone else is making.

Picnic is a mobile-first Flutter app with Android, iOS, web, macOS, Linux and
Windows targets. The signed-in experience is backed entirely by the API in
[`backend/`](backend/) — there is no mock data in the app.

## What you can do

- **Scan your fridge.** Add photos from the camera or gallery, and let DeepSeek
  vision name the ingredients it can see.
- **Fix the list before cooking.** Rename an item inline, add something the
  model missed, or swipe a wrong ingredient away.
- **Get ideas for tonight.** Picnic AI researches the web and writes four fresh
  recipes — two you can make immediately and two that are one small shop away.
  Pull a recipe strip past its end to ask for one more.
- **Keep a recipe library.** Search every recipe you can see, filter to your
  own, the ones you liked, or other cooks' recipes, and read the nutrition
  summary, ingredient and step details.
- **Share what you cooked.** Pick a recipe, add a caption and up to six photos,
  and publish it to the community feed.
- **Stay in touch with the table.** Like, report or delete posts, and manage
  your profile and avatar.
- **Moderate when you are an admin.** Review reports, keep or remove reported
  posts, and promote or demote accounts.

## A tour of the app

### First launch, sign-in and the welcome tour

The app opens on a splash screen while it restores a saved session token from
`shared_preferences`. If the token still works, the app goes straight to the
feed. A missing or revoked token drops back to sign-in, where an account can be
created or a username/email and password entered.

New accounts see a three-page, skippable welcome tour before the feed. It is
purely descriptive — there is no setup checklist — and the fact that it was seen
is stored with `POST /api/v1/users/me/onboarding`. The same tour is available
later from **Account → How Picnic works**, and from the login screen via
**Take a peek inside**.

### The community feed

The first nav destination is the feed, backed by `GET /api/v1/feed`. It shows
who cooked what, the recipe summary, photo carousel, caption, likes and relative
time. Pull down to refresh. The header has two actions:

- **+** opens the post composer.
- The camera opens the fridge photo picker.

Likes update optimistically and roll back if the API rejects the change. Your
own posts can be deleted; other people's posts can be reported with a short
reason from the bottom sheet. A post hidden by an admin is labelled for its
author and can no longer be liked.

### Fridge → ingredients → recipes

This is the main Picnic loop:

1. **Snap the fridge.** Choose photos from the gallery, or take them one at a
   time with the camera. Images are resized to a 1024 px maximum side at quality
   80 before upload. Selected photos can be removed before continuing.
2. **Wait.** The dedicated scan loading page plays the mascot animation while
   `POST /api/v1/fridge/scan` sends the photos as multipart form data. The
   backend accepts one to six photos per scan.
3. **Review the ingredients.** Detection returns item names and a confidence
   value. The review grid lets you tap a name to edit it, add a missing item,
   or swipe a card to deselect/reselect it. Edits can be cancelled or undone.
   A name with no letters is rejected and the old name is restored.
4. **Ask for recipes.** **Find recipes** sends the active item names to
   `POST /api/v1/recipes/suggest` with a generous 175-second timeout because
   the request includes a web research pass and recipe writing.

The **Fridge** nav destination (the pantry page) shows the photos and items from
the latest recipe run, with an **Update fridge** shortcut. This is deliberately
not every photo ever taken: a new scan only becomes the "current" fridge after
the AI recipe step promotes it, so browsing the pantry is always consistent with
the recipes that were generated from it.

### AI recipes

The results page has two horizontal strips:

- **Ready to make** — dishes built from ingredients already selected.
- **Missing a few ingredients** — dishes that need a small shopping list.

Each card carries the dish photo, cook time and nutrition summary. Opening one
shows calories, protein and fat, ingredients split into available and missing,
and numbered steps. If the model or web search fails, the page shows a warning
instead of pretending the recipes are fresh.

Dragging a strip left past roughly 30% of a card's width asks
`POST /api/v1/recipes/suggest/more` for one extra recipe in that section; a
short pull springs back. The new card animates into place and the strip scrolls
to it. A failed extra request leaves a retry card in the strip rather than a
disappearing toast. Empty sections offer a tap-to-write fallback.

Generated recipes are private until their owner posts about one. See
[Recipe visibility](#recipe-visibility).

### Recipe library and detail

The **Recipes** destination lists the recipes visible to the signed-in user,
newest first, with a search field (debounced by 350 ms) and optional **Your Recipes**,
**Liked** (recipes whose post you liked) and **Others'** filters. Owners can
delete a recipe from its row menu after confirmation; deleting it also removes
any posts that share it.

Recipe detail is shared by the library, the feed and the results page. It loads
a full recipe by id when opened from a post, so the page always shows current
data. Unlike a feed card, it includes the complete ingredient list, missing items
and step-by-step instructions.

### Sharing a dish

The composer (**+** in the feed header) loads the recipes visible to you and
asks for:

- one recipe,
- an optional caption (up to 2200 characters),
- up to six optional photos.

Publishing uploads each photo to `POST /api/v1/uploads`, collects the returned
object keys, then calls `POST /api/v1/posts` with the recipe id, caption and
image keys. Upload progress is shown inline and the composer closes with a
refresh of the feed on success. A failed upload or publish leaves the draft in
place with the error visible.

### Account and admin tools

**Account** is the profile destination. It shows the avatar, display name,
username, email and a badge for admins. Display name, username and avatar are
editable through a bottom sheet; email is read-only. The same page links to the
recipe library, fridge scanner and welcome tour. **Sign out** asks for
confirmation, revokes the server session and clears the local token.

The page also lists every post the account has published, with the same like,
open-recipe and delete actions as the feed.

Admins additionally get:

- **Reports** — a queue grouped by reported post, with Pending, Resolved and All
  filters. Keeping a post resolves all reports against it and leaves it visible;
  removing it resolves the reports and hides it from public feeds without
  deleting the underlying data. The Account row shows the pending count.
- **Roles** — every account, admins first, with search by name, username or
  email. Any other account can be promoted or demoted after confirmation. Your
  own row is protected so you cannot remove your own admin access.

## How the app is put together

| Layer | Responsibility |
|---|---|
| `lib/main.dart` | App shell, theme wiring, splash → login → tour → home auth gate |
| `lib/app_scope.dart` | `InheritedWidget` that hands the API and auth controller to screens |
| `lib/services/picnic_api.dart` | The API contract the UI and tests depend on |
| `lib/services/api_client.dart` | HTTP transport, bearer token, multipart uploads and error decoding |
| `lib/services/auth_controller.dart` | `ChangeNotifier` for sign-in, profile updates, onboarding and logout |
| `lib/services/session_store.dart` | Token persistence boundary (SharedPreferences in production) |
| `lib/models/` | Plain Dart models for users, posts, pantry items, recipes and reports |
| `lib/screens/` | One page per destination or flow step, each owning its own async state |
| `lib/widgets/`, `lib/theme/` | Shared visual language: cards, nav bar, images, toasts and transitions |

A few conventions are worth knowing before changing the app:

- **Auth gate.** `AuthController.initialize()` reads the saved token, calls
  `GET /api/v1/auth/me`, and clears the token if it is no longer valid. While
  that runs, the splash screen is shown. After it finishes the root widget picks
  login, onboarding or home.
- **Dependency injection is explicit.** Screens read `AppScope.of(context).api`;
  production creates `ApiClient(baseUrl: ApiConfig.baseUrl)` and
  `SharedPreferencesSessionStore` in `FridgeApp`. Tests inject a `FakeApi` and an
  `AuthController` through `FridgeApp(api: ..., auth: ...)`.
- **Screen-local state.** There is no global data store beyond authentication.
  Data screens call the API from `didChangeDependencies` (guarded against
  repeats), hold results in `setState`, and render their own loading, empty and
  error states.
- **Navigation.** The island nav bar floats over each top-level screen and is
  shared through `kAppNavItems`. Destination screens return to the root and push
  the requested page so the nav never stacks duplicates.
- **Transport.** All JSON requests accept `application/json`; protected calls
  send `Authorization: Bearer <token>`. Default timeout is 30 seconds, with
  150 seconds for fridge scans and 175 seconds for AI recipe generation. Errors
  are decoded from `{ "error": { "message", "code" } }` into `ApiException`.

### Design and assets

The palette is sampled from the fridge mascot: white surfaces, navy ink, blue
actions and blush alerts, with odd sunny yellow accents. Everything is
light-only. The typeface is Nunito (bundled, SIL Open Font License); page
transitions are a shared fade-through, and the status/navigation bars use dark
icons over the white canvas.

`AppBackground` paints one of the pastel photos in `assets/images/` behind each
screen, chosen at random but never the same image twice in a row. It holds a
soft gradient until the image decodes, then fades in. New `background_*.jpeg`
files must be added to both `pubspec.yaml` and
`lib/widgets/app_background.dart`.

The two loading pages use short looping clips (`mascot_snap_photo.mp4` and
`writing.mp4`) beside the loading copy, so they still read clearly on platforms
where the video cannot play.

## Stack

- Flutter (Dart SDK `^3.13.5`) with `http`, `image_picker`,
  `shared_preferences`, `video_player` and `flutter_lucide`
- Go 1.27 + Gin API in [`backend/`](backend/)
- PostgreSQL (Neon) via pgx
- Opaque bearer session tokens, stored as SHA-256 hashes
- DeepSeek `deepseek-flash` for fridge vision and recipe generation
- Serper.dev Google Images API for AI-generated recipe photos
- Neon S3-compatible object storage for uploaded photos

The database follows the SQL migrations in
[`backend/database/migrations/`](backend/database/migrations/). `001.sql` is
the base schema; `002` adds the admin-removal flag, `003` tracks the onboarding
tour, `004` timestamps uploaded photos, and `005` tracks the current fridge
scan. The API verifies the schema and never creates or alters tables at runtime.

## Running it

### Prerequisites

- Flutter SDK with a working Android/iOS toolchain (or Chrome/desktop)
- Go 1.27+
- A PostgreSQL database with all five migrations applied
- A DeepSeek API key for fridge scans and AI recipes
- Optional: Serper API key and Neon S3 credentials for the full photo experience

### 1. Backend

```bash
cd backend
cp .env.example .env         # fill in DATABASE_URL, DEEPSEEK_API_KEY, S3 settings
go run ./cmd/seed            # idempotent demo users, recipes and posts
go run ./cmd/seed-community  # demo users with AI-generated recipes and posts
go run ./cmd/api             # http://localhost:8080
```

`cmd/seed` creates Maya and the admin account. `cmd/seed-community` runs the
app's own DeepSeek recipe generator against each new account's fridge items,
saves the results, and publishes one post per account. It needs a real
`DEEPSEEK_API_KEY` (and uses Serper for dish photos when configured) and skips
accounts that already have a post.

Every environment variable and endpoint is documented in
[`backend/README.md`](backend/README.md). For a production deployment, see
[`DEPLOY.md`](DEPLOY.md). Only `DATABASE_URL` is required to boot the API;
`DEEPSEEK_API_KEY` and the S3 settings in `backend/.env` are needed for fridge
scans, AI recipes and photo uploads.

Demo sign-in (all use password `picnic123`):

| Account | Username | Role |
|---|---|---|
| `maya@picnic.app` | `maya_cooks` | user |
| `admin@picnic.app` | `picnic_admin` | admin |
| `jules@picnic.app` | `jules.cooks` | user |
| `amara@picnic.app` | `amara.eats` | user |
| `ren@picnic.app` | `ren.picnic` | user |
| `tala@picnic.app` | `tala.bites` | user |

Only Maya and the admin come from `cmd/seed`; the four community accounts come
from `cmd/seed-community`.

### 2. Flutter app

```bash
flutter pub get
flutter run -d emulator-5554
```

The compile-time API host defaults to `http://10.0.2.2:8080`, which is how the
Android emulator reaches the host machine. Override it for a physical device,
the iOS simulator, desktop, web or a deployed backend:

```bash
# Physical device on the same network
flutter run --dart-define=API_BASE_URL=http://192.168.1.10:8080

# iOS simulator / desktop / web against a local API
flutter run --dart-define=API_BASE_URL=http://localhost:8080

# Release build (use HTTPS)
flutter build appbundle --dart-define=API_BASE_URL=https://api.example.com
```

| Setting | Where | Default | Notes |
|---|---|---|---|
| `API_BASE_URL` | `--dart-define` | `http://10.0.2.2:8080` | Compiled into the app; rebuild after changing it |

The Android debug and profile manifests allow cleartext HTTP for local
development. Release builds should always point at an HTTPS endpoint. For web,
the backend's `CORS_ORIGINS` must include the page origin if you do not leave it
at the development default.

## Tests and checks

```bash
flutter test                 # widget and unit tests run against an in-memory FakeApi
flutter analyze
cd backend && go test ./... && go vet ./...
```

The Flutter suite covers the auth gate and login/registration, the feed and its
post actions, onboarding, fridge scanning and loading handoff, ingredient review
editing/swiping, AI result strips and extra-recipe retries, the recipe library,
profile editing, admin reports/roles, the island nav bar, image reveal and page
transitions. `test/fakes.dart` is the starting point for new widget tests.

## Project layout

```text
lib/
├── main.dart                       # app shell, auth gate, session restore
├── app_scope.dart                  # provides the API and auth controller
├── models/
│   ├── app_user.dart               # user + auth session
│   ├── feed_post.dart              # feed author, recipe summary, images
│   ├── food_item.dart              # detected/reviewed ingredient
│   ├── fridge_state.dart           # current scan photos + saved items
│   ├── post_report.dart            # admin report queue model
│   └── recipe.dart                 # UI recipe + suggestion result
├── services/
│   ├── picnic_api.dart             # API interface used by the UI/tests
│   ├── api_client.dart             # http client + multipart uploads
│   ├── auth_controller.dart        # login state and profile updates
│   └── session_store.dart          # shared_preferences token persistence
├── screens/
│   ├── splash_screen.dart
│   ├── login_screen.dart
│   ├── register_screen.dart
│   ├── onboarding_screen.dart      # skippable three-page welcome tour
│   ├── home_screen.dart            # API feed, likes, reports, compose entry
│   ├── create_post_screen.dart     # recipe picker, caption, photos, publish
│   ├── pantry_screen.dart          # current photos, saved items, update entry
│   ├── fridge_snap_screen.dart     # camera/gallery photo picker
│   ├── review_items_screen.dart    # inline ingredient editor
│   ├── recipes_screen.dart         # AI results and extra-recipe strips
│   ├── recipe_library_screen.dart  # searchable API recipe list
│   ├── recipe_detail_screen.dart
│   ├── account_screen.dart
│   ├── reports_screen.dart         # admin report moderation queue
│   ├── roles_screen.dart           # admin account and role manager
│   └── loading/                    # scan and suggestion waiting pages
├── widgets/                        # shared UI, remote images, avatars
├── theme/                          # palette, typography, page transitions
└── utils/                          # food emoji lookup and relative time

backend/
├── cmd/api/                        # API entrypoint
├── cmd/seed/                       # idempotent demo seeder
├── cmd/seed-community/             # AI-generated demo content
├── internal/                       # auth, handlers, store, services, S3
└── database/migrations/            # schema, admin flag, onboarding, scans
```

## Data model and boundaries

The backend keeps the schema authoritative: recipes, posts, likes, reports,
pantry items, sessions and uploaded photo records all live in the existing
tables. `001.sql` has no tables for follows, saved recipes, scan history or
profile preferences, so the Flutter account UI does not pretend they exist.
Bio, location, dietary preferences, units and notifications are intentionally
absent.

### Recipe visibility

Recipes are private by default. A recipe is visible to another user only after
its owner posts about it; a post is the share action. Owners always see their
own recipes, including AI-generated ones, in the library and composer. The API
enforces this on list, detail and post-creation endpoints, not just in the UI.
Anonymous callers see only recipes that have been posted.

### Images and storage

User uploads and fridge photos go to Neon S3-compatible storage. The API returns
short-lived presigned URLs on every feed, fridge or post response, so the app
never holds a permanent object URL. Seeded recipe and feed photos are external
URLs. AI dish photos are fetched through Serper.dev; if Serper is not configured,
returns no usable result, or the returned URL cannot load, a category stock photo
is used.

### Fridge state

Fridge photos are grouped by scan. New photos do not immediately replace the
current pantry images; `POST /api/v1/recipes/suggest` with `savePantry: true`
promotes the latest scan and saves the reviewed items. That keeps the **Fridge**
page aligned with the recipe run that used those photos.

## Known limitations and gotchas

- Fridge detection and AI recipe generation need network access to DeepSeek and
  a configured API key. Without it, scanning and suggestions fail with an inline
  error rather than falling back to fake content.
- The fridge scan endpoint accepts at most six photos per request; the post
  composer accepts up to six images per post. The fridge picker currently lets
  you queue more than six, so keep each scan to six or fewer.
- The home feed loads the newest 20 posts. Refreshing fetches that window again;
  there is no infinite scroll. Profile pages page through an account's full post
  history.
- Recipe privacy is derived from `recipes.owner_id` plus the existence of a post.
  There is no separate visibility column in `001.sql`.
- The app is light-only and uses pastel background artwork; dark mode is not
  implemented.
- Release builds must set `API_BASE_URL` to an HTTPS backend. The default
  `10.0.2.2` host only works from the Android emulator.
- The camera path needs a device or simulator with a camera source; the gallery
  path works everywhere `image_picker` is supported.

## More documentation

- [`backend/README.md`](backend/README.md) — environment variables, full endpoint
  reference, request/response shapes, auth and schema notes.
- [`DEPLOY.md`](DEPLOY.md) — deploying the API to Render, applying migrations,
  environment setup and smoke tests.
- [`backend/database/migrations/`](backend/database/migrations/) — the SQL
  schema that defines what the app can show.

## App icon

The in-app brand logo is `assets/images/full_size.png`, shown through
[`lib/widgets/app_logo.dart`](lib/widgets/app_logo.dart) on the splash, login and
feed screens. Android's launcher icon uses the same artwork; every other
platform is generated from `assets/images/mascot_3d_2.png` with the
`flutter_launcher_icons` dev dependency. Regenerate the platform icons with:

```bash
dart run flutter_launcher_icons
```
