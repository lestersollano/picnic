# picnic

**Fridge to Recipes** — a Flutter prototype that turns photos of your fridge into
recipe suggestions. Pick or shoot a few fridge photos, review the detected
ingredients, and get recipes you can make now plus ones that are missing a thing
or two.

Everything runs locally on mock data: there is no backend or API key, and the
account page is a local mock with no sign-in.

## The flow

1. **Take a snap of your fridge** — add photos from the gallery or camera
   (`image_picker`, resized to 1024 px at quality 80), remove any you don't want.
2. **Review your items** — detected ingredients are listed with a "Check" badge
   for low-confidence ones. Tap a whole card to rename an item, remove items you
   didn't mean to include, and undo a removal.
3. **Your recipes** — results are split into *Ready to make* and *Missing a few
   ingredients*; open any card for the full recipe (stats, ingredients with
   what's missing highlighted, and collapsible step-by-step instructions).
4. **Your account** — the profile icon in the island nav bar opens a mock
   account page: identity, kitchen stats, saved recipes, dietary and unit
   preferences, notifications, and sign out.

Detection and recipe generation live in `lib/services/fridge_service.dart` and
simulate a short network delay before returning content from
`lib/data/fake_recipes.dart`. Swap those two functions for real calls when you
wire up a backend.

## Project layout

```
lib/
├── main.dart                     # runApp + FridgeApp (theme wiring)
├── theme/app_theme.dart          # colors, kRadius, buildAppTheme()
├── models/
│   ├── food_item.dart            # FoodItem (name, confidence, isDeleted)
│   └── recipe.dart               # Recipe, RecipeResult
├── data/fake_recipes.dart        # placeholder recipe data
├── services/fridge_service.dart  # detectFridgeItems(), generateRecipes()
├── widgets/                      # shared UI: buttons, titles, cards, app bar, dialog
└── screens/
    ├── fridge_snap_screen.dart
    ├── review_items_screen.dart
    ├── recipes_screen.dart
    ├── recipe_detail_screen.dart
    ├── account_screen.dart
    └── loading/                 # one page per waiting state
        ├── fridge_scan_loading_screen.dart
        └── recipes_loading_screen.dart
```

The design takes its palette from the fridge mascot in
`assets/images/mascot.png`: a white canvas on every screen, cream (`#FDF5ED`) for
soft surfaces, periwinkle blue (`#3F6FB4` and `#A9C7EF`) for actions and tinted
chips, navy (`#2A3550`) ink, and blush (`#FCB2A8`) for missing ingredients.
Adjust the palette and corner radius once in `lib/theme/app_theme.dart` and it
propagates everywhere.

## Running

```bash
flutter pub get
flutter run            # pick a device/simulator
flutter analyze lib    # static checks
```

The camera path needs a real device or a simulator with a camera source; the
gallery path works anywhere.

## Known issues

- Recipe and ingredient results are hard-coded; the same photos always produce the
  same output.

## App icon

Platform launcher icons are generated from `assets/images/Picnic1.png` (the
fridge mascot on a picnic-checkered background) using the
`flutter_launcher_icons` dev dependency and its config at the bottom of
`pubspec.yaml`. After changing the artwork, regenerate Android, iOS, web, macOS,
and Windows icons with:

```bash
dart run flutter_launcher_icons
```

The logo is launcher-only and is intentionally not shown in the UI.
