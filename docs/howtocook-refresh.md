# HowToCook catalogue and supervisor feedback refresh

The recipe catalogue now queries `dataset_source = 'howtocook'`. It contains
307 Chinese-language recipes from the vegetable, meat, aquatic, staple, soup
and breakfast categories. Original records remain available to existing likes,
saves and cooking history; no previous recipe or user record is deleted.

Source: https://github.com/Anduin2017/HowToCook

Pinned revision: `2b19c9e9ee926fd925a68207a57582a338813f9c` (Unlicense).
See `data/howtocook/LICENSE` and `provenance.json`.

## Data fidelity

- All imported recipes have ingredients/tools and cooking instructions.
- Original Markdown includes quantities, formulas, optional notes and context.
- 51 recipes have an explicitly stated total time detected by the importer.
  Other totals remain NULL; the UI displays “Time not specified” and excludes
  them from a maximum-time filter. Step times remain in the instructions.
- Source time ranges use their upper bound for filtering; consult the original
  text for the range. Nutrition is not inferred from ingredient names.
- Ingredient amounts such as “适量” and serving formulas are not converted into
  invented numeric amounts. “Plan shopping” asks users to select items and
  confirm purchase amounts. Cooking confirmation records history without
  automatically deducting unmeasured pantry quantities; the dialog explains it.
- Images use URLs pinned to the upstream revision, with a local icon fallback.
- Cooking actions are detected in Chinese and English. Compound instructions
  expose an ordered selector for every recognised action; unknown actions have
  generic preparation guidance. The original instruction remains authoritative.
- Timers do not automatically mark food or a cooking step as finished.

## Reproduce / deploy

1. Check out the pinned HowToCook revision.
2. Run `python tool/import_howtocook.py /path/to/HowToCook`.
3. Apply repository migrations through `20260918010000_howtocook_and_profile_photos.sql`.
   Older deployments also need the September 10 shopping/history repair and
   September 17 recipe-user-actions migration already present in this branch.
4. Execute `supabase/seeds/howtocook.sql`. It is idempotent by source/path.

The connected SmartPantry project received those missing backend migrations and
the seed during this change. All 307 rows and preservation of the existing
history/shopping counts were checked afterward.

## Profile and navigation

“Me” uses portrait tiles and a persistent add tile in all three tabs, including
empty tabs. Its header scrolls on small screens. Navigation triggers data refresh
and coalesces repeated taps during an active refresh. ViewModels notify listeners
after assigning refreshed data.

Edit Profile is a standalone screen with Back/Done, name, bio, photo and existing
dietary/settings fields. Avatar uploads use a private bucket, per-user storage
policies and one-hour signed read URLs refreshed with the profile. Photo bytes
are capped at 5 MB. Existing unrelated preference keys are retained.

Shopping purchase-time choices use equally sized, differently coloured buttons.
Purchase-time and manual-item dialogs provide a top-right close icon.

## Verification

Run `flutter analyze` and `flutter test`. Tests cover compound Chinese actions,
negation, time fidelity, profile serialization and empty library tabs at 320×568.
Device QA should also exercise photo picking, saving profile changes, liking and
saving recipes, history recording, navigation refresh and shopping-to-pantry flow.

## September 19 follow-up

Home and Pantry support pull-to-refresh even with empty or short lists. A pull reloads the catalogue and rotates the Home suggestions within the top 20 ranked candidates. With four or fewer candidates only their order can change; a single candidate remains the same.

Recipe details keep their existing content while loading, show a retry action on failure, and time out after 20 seconds. Route providers are captured before navigation. Double-tapping the header image adds a like once, animates a heart, and updates Me. The animation timer is cancelled when leaving the page.

Me orders liked and saved recipes by latest action time. The add tile appears after the recipes for collections of zero through five items, and disappears for larger collections. History uses the same tile threshold and retains newest-first order.

All 307 catalogue titles have reviewed English names, persisted by source key to preserve user records. Descriptions, ingredients, instructions and original notes are still in their source language. Offline machine translations failed quality review and have not been published. Full English content remains pending a reliable translation workflow.

Validation: 12 Flutter tests cover detail rendering/retry, repeated double-tap, empty and short list pull gestures, Home recommendation rotation, library ordering and the five-item threshold, plus existing cooking guidance/model cases. Physical Android validation remains outstanding.
