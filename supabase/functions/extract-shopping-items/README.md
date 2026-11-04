# Voice Shopping List Extraction

Deploy from the repository root:

```bash
supabase functions deploy extract-shopping-items
```

The function uses the existing `GEMINI_API_KEY` Edge Function secret and the Supabase-provided `SUPABASE_URL` / `SUPABASE_SERVICE_ROLE_KEY` runtime secrets. Keep JWT verification enabled; requests are invoked by the signed-in Flutter client.

The function reads the existing `ingredients.name` catalogue as a strict allow-list. Gemini can only return names present in that catalogue; non-food speech and unknown names are discarded. The app previews the extracted items and saves them only after the user confirms.
