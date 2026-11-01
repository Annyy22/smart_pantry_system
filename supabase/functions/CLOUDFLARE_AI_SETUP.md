# Cloudflare AI setup (deprecated for Smart Pantry)

Smart Pantry no longer requires Cloudflare credentials for ingredient recognition or Cooking Guide illustrations.

Current providers:
- Ingredient photo recognition: Google Gemini Vision through `recognize-ingredients`.
- Recipe-step scene intelligence: Google Gemini Text through `generate-cooking-illustration` when configured.
- Cooking-step illustration rendering: Flutter `CustomPainter` locally. It works without Cloudflare and without Gemini image generation.

Follow [GEMINI_AI_SETUP.md](./GEMINI_AI_SETUP.md) to configure the single `GEMINI_API_KEY` Supabase Edge Function secret.

Do not add `CLOUDFLARE_ACCOUNT_ID` or `CLOUDFLARE_API_TOKEN` for these two features. Existing Cloudflare credentials, if any, are not used by the new implementation.
