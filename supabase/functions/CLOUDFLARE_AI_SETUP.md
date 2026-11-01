# Free AI provider setup for Smart Pantry

Smart Pantry now uses Cloudflare Workers AI for ingredient recognition and Cooking Guide illustrations.

## Models
- Ingredient photo recognition and illustration verification: @cf/moondream/moondream3.1-9B-A2B
- Cooking illustration generation: @cf/black-forest-labs/flux-1-schnell

## Free allowance
Cloudflare Workers AI currently includes 10,000 Neurons per day on the Free plan, shared across models, resetting daily at 00:00 UTC. Once exhausted, requests fail until reset. This is a free allowance, not unlimited usage.

## One-time Cloudflare setup
1. Sign in at https://dash.cloudflare.com/
2. Open AI > Workers AI and enable it if prompted.
3. Copy the Cloudflare Account ID from the account overview.
4. Create an API token with Workers AI Read and Write/Edit permissions.
5. Keep the token private. Never put it in Flutter, GitHub source, or a client-side .env file.

## Add secrets to Supabase
Open project jgcfonrkmseuvoojbkvi, then Project Settings > Edge Functions > Secrets. Add:
- CLOUDFLARE_ACCOUNT_ID = your Cloudflare Account ID
- CLOUDFLARE_API_TOKEN = your Cloudflare API token
Do not remove GEMINI_API_KEY yet; other project functions may still use it.

## Deploy updated functions
From the Smart Pantry project root, run:

```powershell
supabase functions deploy recognize-ingredients --project-ref jgcfonrkmseuvoojbkvi
supabase functions deploy generate-cooking-illustration --project-ref jgcfonrkmseuvoojbkvi
```

## Expected behaviour
- Ingredient recognition analyses uploaded photos and returns English ingredient names and confidence.
- Cooking illustrations are generated from the exact step-specific scene description.
- A separate vision pass checks the illustration against the recipe step.
- HTTP 429 is returned as a quota error; do not automatically retry repeatedly.
- Recipe instructions remain available when illustration generation is unavailable.

## Official references
- Pricing: https://developers.cloudflare.com/workers-ai/platform/pricing/
- Moondream vision: https://developers.cloudflare.com/workers-ai/models/moondream3.1-9B-A2B/
- FLUX.1 Schnell: https://developers.cloudflare.com/workers-ai/models/flux-1-schnell/