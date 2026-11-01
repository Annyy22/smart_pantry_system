# Gemini AI setup

The Smart Pantry AI features use one server-side Gemini API key:

- `recognize-ingredients`: Gemini Vision identifies food in uploaded photos.
- `generate-cooking-illustration`: Gemini Text optionally enriches the recipe-specific cooking scene.
- Flutter `CookingActionPainter`: draws the illustration locally. This is the primary renderer and does not require Cloudflare or Gemini image generation.

## 1. Create a Gemini API key

1. Open https://aistudio.google.com/apikey
2. Create an API key for your Google AI Studio project.
3. Keep the key private. Do not paste it into Flutter, `.env` files committed to Git, or source code.

Gemini API quotas and free-tier eligibility depend on the selected model, region, and current Google AI Studio terms. A free quota is not unlimited.

## 2. Add the key to Supabase

1. Open https://supabase.com/dashboard/project/jgcfonrkmseuvoojbkvi/functions/secrets
2. Add a secret with this exact name:

   `GEMINI_API_KEY`

3. Paste the API key as its value and save.

The same key is used by both Edge Functions. No Cloudflare credentials are required for ingredient recognition or Cooking Guide illustrations.

## 3. Optional model overrides

The deployed functions have defaults. Only add these if you need to change the model:

- `GEMINI_VISION_MODEL` — default: `gemini-3.5-flash`
- `GEMINI_TEXT_MODEL` — default: `gemini-3.5-flash`

## 4. Verify in the app

1. Restart Smart Pantry.
2. Open Pantry → Scan Ingredients and upload a clear JPG, PNG, or WEBP photo.
3. Open a recipe → Start Cooking.
4. Confirm the step illustration appears immediately from Flutter CustomPainter. Gemini Text can enrich the scene description in the background.

If `GEMINI_API_KEY` is not configured, Pantry Scan returns a clear missing-key error. Cooking Guide continues to render its local CustomPainter illustration and uses the local recipe rules as its scene fallback.
