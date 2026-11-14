# Voice Shopping List Extraction

This Edge Function converts the final speech transcript from the Flutter Voice Shopping List flow into validated shopping-list items. The Flutter client invokes the function named `extract-shopping-items`.

## Deploy to the Smart Pantry Supabase project

Run these commands from the repository root:

```bash
supabase login
supabase link --project-ref jgcfonrkmseuvoojbkvi
supabase functions deploy extract-shopping-items --project-ref jgcfonrkmseuvoojbkvi
supabase functions list --project-ref jgcfonrkmseuvoojbkvi
```

Keep JWT verification enabled. Do not deploy this function with `--no-verify-jwt`; the Flutter app invokes it using the signed-in user's Supabase session.

## Required Edge Function secrets

The function requires the Gemini API key and currently calls the stable `gemini-3.8-flash` model through the Gemini `generateContent` REST endpoint with JSON structured output. Supabase provides `SUPABASE_URL` and `SUPABASE_SERVICE_ROLE_KEY` to the Edge Function runtime.

If the function returns `MISSING_SECRETS`, configure the key without committing it to Git:

```bash
supabase secrets set GEMINI_API_KEY=YOUR_GEMINI_API_KEY --project-ref jgcfonrkmseuvoojbkvi
```

Never put the actual API key in this repository, app source, or commit history.

## Extraction and save behavior

- Reads the existing `ingredients.name` catalogue as a strict allow-list.
- Gemini may return only ingredient names present in that catalogue.
- Ignores greetings, chit-chat, unrelated speech, and non-food products.
- Accepts English speech only. The Flutter speech recognizer is locked to an installed English locale, and the Edge Function instructs Gemini to reject non-English transcripts.
- Preserves spoken quantities and compatible units, merges duplicate items, and filters low-confidence or invalid results.
- Returns validated items to Flutter. After the user reviews/edits the transcript and presses **Send**, the app adds the extracted items directly to the active shopping list.

## Smoke test

With a valid signed-in session, say:

```text
I want four egg and two bottles of milk.
```

Expected extraction preview (assuming Egg and Milk exist in the ingredient catalogue):

- Egg — 6 pieces
- Milk — 2 bottles

Press Send once and verify that both rows appear directly in the Shopping List. A successful deployment alone does not prove the complete microphone-to-database flow; test it on the target device.

## Troubleshooting

- `404 NOT_FOUND`: deploy the function to the same Supabase project referenced by the Flutter app.
- `MISSING_SECRETS`: configure `GEMINI_API_KEY` as shown above.
- `401` / `403`: confirm the user is signed in and the request includes a current Supabase access token. Keep JWT verification enabled.
- `AI_PROVIDER_ERROR`: check the Gemini API key, quota, and provider response in Edge Function logs.
