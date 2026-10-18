# Pantry Auto Expiry Detection — evidence and limitations

## Primary reference

- USDA Food Safety and Inspection Service, FoodKeeper dataset: https://catalog.data.gov/dataset/fsis-foodkeeper-data
- Official English JSON distribution: https://www.fsis.usda.gov/shared/data/EN/foodkeeper.json
- FoodKeeper explains storage guidance by food and storage environment; it is guidance for freshness/quality and safe handling, not a manufacturer's printed expiry date.
- Dataset licence listed on Data.gov: CC0 1.0.

## Current implementation behaviour

- The Pantry action scans existing items whose expiry date is missing.
- It only proposes a date when the item has a purchase date and matches one of the supported name rules.
- Unknown ingredients and items without a purchase date remain undated; the app asks the user to provide a date or more information.
- The user must review and confirm all proposed dates before anything is saved.
- Estimates are stored with source `auto_expiry` and a remark explaining that the value is an estimate.
- Manually entering an expiry date switches off auto-tracking for that item. Existing dates are not overwritten by the bulk action.
- The account-level preference `auto_track_expiry` enables/disables estimation.

## Important limitation before production

The current category-day rules are deliberately labelled as general estimates; they are **not yet a row-by-row import of the official FoodKeeper dataset**. FoodKeeper timelines vary by exact product and storage condition (pantry, refrigerator, freezer, opened/unopened). The current pantry schema does not capture enough of those conditions to make an exact evidence-based estimate for every ingredient. Therefore the app must never present an estimate as a confirmed expiry date or food-safety guarantee.

Recommended next improvement: import and map the official FoodKeeper records, then ask for storage location and package state where the source record requires them. When no source record matches, leave the expiry date unknown rather than inventing one. Package date/OCR should be stored separately as a label-confirmed date after user review.

## Test checklist

1. Item with a missing expiry date and purchase date, matching a supported rule: appears in review dialog.
2. Item without a purchase date or with an unsupported name: stays undated and is listed as needing more information.
3. Cancel review: no dates are changed.
4. Confirm review: only missing expiry dates are populated.
5. Existing manual dates remain unchanged.
6. Turn auto-tracking off: bulk estimate action is disabled and no automatic estimates are generated.
7. Edit an expiry date manually: the manual date remains after refresh.
