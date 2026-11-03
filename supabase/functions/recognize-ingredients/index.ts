import 'jsr:@supabase/functions-js/edge-runtime.d.ts';

const cors = {
  'Access-Control-Allow-Origin': '*',
  'Access-Control-Allow-Headers': 'authorization, x-client-info, apikey, content-type',
  'Access-Control-Allow-Methods': 'POST, OPTIONS',
  'Access-Control-Max-Age': '86400',
  'Vary': 'Origin',
};
const headers = { ...cors, 'Content-Type': 'application/json', 'Cache-Control': 'no-store' };
const MAX_IMAGE_BASE64 = 12_000_000;

// The model must identify only food that is visibly present in the photo.
// Keep this instruction on the server; never send provider keys to the app.
const prompt = `
You are a careful food and grocery ingredient recognition system.
Inspect the supplied image and identify every distinct edible ingredient
that is clearly visible. Include fresh produce, fruit, meat, seafood, eggs,
dairy, grains, noodles, herbs, spices, sauces and packaged food when their
contents or labels are visually identifiable.
Do not guess hidden ingredients, kitchen tools, plates, packaging materials,
or non-food objects. If an item is ambiguous, omit it rather than inventing
a name. Use common English ingredient names, singular where appropriate.
Merge duplicates. Return only a JSON object with:
- "ingredients": an array of ingredient-name strings
- "confidence": a number from 0 to 1 representing overall confidence
If no food is clearly visible, return an empty ingredients array and
confidence 0.
`;

function reply(body: Record<string, unknown>, status = 200) {
  return new Response(JSON.stringify(body), { status, headers });
}

function parseModelJson(raw: string): Record<string, unknown> {
  // Gemini may wrap JSON in Markdown or add harmless text around it.
  // Extract the first complete JSON object while respecting quoted braces.
  const cleaned = raw
    .replace(/^\uFEFF/, '')
    .trim()
    .replace(/^```(?:json)?\s*/i, '')
    .replace(/\s*```$/i, '')
    .trim();

  try {
    const direct = JSON.parse(cleaned);
    if (direct && typeof direct === 'object' && !Array.isArray(direct)) {
      return direct as Record<string, unknown>;
    }
  } catch {
    // Continue with balanced-object extraction below.
  }

  const start = cleaned.indexOf('{');
  if (start < 0) throw new Error('Gemini response did not contain a JSON object');

  let depth = 0;
  let inString = false;
  let escaped = false;
  for (let i = start; i < cleaned.length; i++) {
    const char = cleaned[i];
    if (inString) {
      if (escaped) escaped = false;
      else if (char === '\\') escaped = true;
      else if (char === '"') inString = false;
      continue;
    }
    if (char === '"') inString = true;
    else if (char === '{') depth++;
    else if (char === '}') {
      depth--;
      if (depth === 0) {
        const parsed = JSON.parse(cleaned.slice(start, i + 1));
        if (!parsed || typeof parsed !== 'object' || Array.isArray(parsed)) {
          throw new Error('Gemini JSON must be an object');
        }
        return parsed as Record<string, unknown>;
      }
    }
  }
  throw new Error('Gemini returned incomplete JSON');
}

function modelErrorMessage(status: number): string {
  if (status === 400) return 'The image request was rejected. Try another JPG, PNG or WEBP photo.';
  if (status === 401 || status === 403) return 'Gemini API authentication failed. Check the GEMINI_API_KEY secret.';
  if (status === 429) return 'Gemini rate limit or free-tier quota reached. Wait and try again.';
  if (status >= 500) return 'Gemini is temporarily unavailable. Please try again.';
  return 'Gemini could not process this photo.';
}

Deno.serve(async (req) => {
  if (req.method === 'OPTIONS') return new Response(null, { status: 204, headers: cors });
  if (req.method !== 'POST') return reply({ error: 'Method not allowed' }, 405);

  const startedAt = Date.now();
  try {
    const apiKey = Deno.env.get('GEMINI_API_KEY');
    if (!apiKey) {
      return reply({
        error: 'Add GEMINI_API_KEY to Supabase Edge Function Secrets.',
        code: 'MISSING_GEMINI_API_KEY',
        setup: 'Supabase Dashboard → Edge Functions → Secrets',
      }, 503);
    }

    let body: Record<string, unknown>;
    try {
      body = await req.json();
    } catch {
      return reply({ error: 'Request body must be valid JSON.', code: 'INVALID_JSON' }, 400);
    }

    const image = body.imageBase64;
    const mime = String(body.mimeType ?? 'image/jpeg').split(';')[0].trim().toLowerCase();
    const supportedMime = new Set([
      'image/jpeg', 'image/jpg', 'image/png', 'image/webp',
      'image/heic', 'image/heif', 'image/gif', 'image/avif',
    ]);

    if (typeof image !== 'string' || !image.trim()) {
      return reply({ error: 'Image data is missing.', code: 'MISSING_IMAGE' }, 400);
    }
    if (!supportedMime.has(mime)) {
      return reply({ error: 'Use a JPG, PNG or WEBP photo.', code: 'UNSUPPORTED_IMAGE_TYPE' }, 415);
    }
    if (image.length > MAX_IMAGE_BASE64) {
      return reply({ error: 'Photo is too large. Choose a smaller image.', code: 'IMAGE_TOO_LARGE' }, 413);
    }

    // Retry transient provider overloads once with exponential backoff, then
    // continue to the next configured vision model. Keep model names configurable
    // because model availability can change independently of this Edge Function.
    const preferredModel = Deno.env.get('GEMINI_VISION_MODEL') || 'gemini-3.8-flash';
    const configuredFallbacks = (Deno.env.get('GEMINI_VISION_FALLBACK_MODELS') ||
      'gemini-3.6-flash,gemini-3.5-flash-lite')
      .split(',')
      .map((value) => value.trim())
      .filter(Boolean);
    const models = [...new Set([preferredModel, ...configuredFallbacks])];
    const attemptedModels: string[] = [];
    let model = preferredModel;
    let response: Response | null = null;
    let lastNetworkError = '';
    let lastProviderDetail = '';
    let lastProviderStatus = 0;

    for (const candidate of models) {
      model = candidate;
      for (let attempt = 0; attempt < 2; attempt++) {
        attemptedModels.push(candidate + (attempt ? ':retry' : ''));
        const controller = new AbortController();
        const timer = setTimeout(() => controller.abort(), 10_000);
        try {
          response = await fetch(
            'https://generativelanguage.googleapis.com/v1beta/models/' +
              encodeURIComponent(candidate) + ':generateContent',
            {
              method: 'POST',
              headers: { 'Content-Type': 'application/json', 'x-goog-api-key': apiKey },
              signal: controller.signal,
              body: JSON.stringify({
                contents: [{
                  role: 'user',
                  parts: [
                    { text: prompt },
                    { inline_data: { mime_type: mime, data: image } },
                  ],
                }],
                generationConfig: {
                  temperature: 0.1,
                  responseMimeType: 'application/json',
                  responseJsonSchema: {
                    type: 'object',
                    properties: {
                      ingredients: { type: 'array', items: { type: 'string' } },
                      confidence: { type: 'number' },
                    },
                    required: ['ingredients', 'confidence'],
                    propertyOrdering: ['ingredients', 'confidence'],
                  },
                  maxOutputTokens: 1024,
                },
              }),
            },
          );
        } catch (error) {
          lastNetworkError = error instanceof Error ? error.message : String(error);
          console.error('[recognize-ingredients] network failure', {
            model: candidate,
            attempt: attempt + 1,
            detail: lastNetworkError.slice(0, 240),
          });
          response = null;
        } finally {
          clearTimeout(timer);
        }

        if (response?.ok) break;
        const status = response?.status ?? 0;
        if (response && status >= 400) {
          lastProviderStatus = status;
          lastProviderDetail = (await response.clone().text()).slice(0, 800);
        }

        // These errors need configuration, quota, or request changes; retrying
        // other models would hide the real problem and waste the user's time.
        if (status === 400 || status === 401 || status === 403 || status === 429) break;

        // Retry only transient failures (network errors, timeouts, 5xx, 408).
        // A 404 usually means this model ID is unavailable, so try the next model.
        const transient = !response || status === 408 || status >= 500;
        if (!transient || attempt === 1) break;

        const backoffMs = 700 * (2 ** attempt) + Math.floor(Math.random() * 300);
        await new Promise((resolve) => setTimeout(resolve, backoffMs));
      }

      if (response?.ok) break;
      const status = response?.status ?? 0;
      if (status === 400 || status === 401 || status === 403 || status === 429) break;
      response = null;
    }

    if (!response) {
      const providerUnavailable = lastProviderStatus >= 500;
      return reply({
        error: providerUnavailable
          ? 'Gemini vision models are temporarily unavailable. Please try again shortly.'
          : 'The recognition service could not connect to Gemini. Please try again shortly.',
        code: providerUnavailable ? 'GEMINI_PROVIDER_UNAVAILABLE' : 'GEMINI_NETWORK_UNAVAILABLE',
        retryable: true,
        attemptedModels,
        providerStatus: lastProviderStatus || undefined,
        detail: lastProviderDetail || lastNetworkError.slice(0, 240),
      }, 503);
    }
    if (!response.ok) {
      const providerDetail = (await response.text()).slice(0, 1200);
      console.error('[recognize-ingredients] Gemini HTTP', response.status, providerDetail);
      return reply({
        error: modelErrorMessage(response.status),
        code: response.status === 429 ? 'GEMINI_QUOTA_EXCEEDED' : 'GEMINI_PROVIDER_ERROR',
        retryable: response.status === 429 || response.status >= 500,
        providerStatus: response.status,
        attemptedModels,
        model,
        providerDetail,
      }, response.status === 429 ? 429 : 502);
    }

    const envelope = await response.json();
    const parts = envelope?.candidates?.[0]?.content?.parts;
    const answer = Array.isArray(parts)
      ? parts.map((part: Record<string, unknown>) => typeof part.text === 'string' ? part.text : '').join('\n').trim()
      : '';
    if (!answer) {
      const finishReason = envelope?.candidates?.[0]?.finishReason ?? 'UNKNOWN';
      return reply({
        error: 'Gemini returned no ingredient result. Try a brighter photo with the food separated.',
        code: 'EMPTY_GEMINI_RESPONSE',
        finishReason,
      }, 502);
    }

    const candidate = envelope?.candidates?.[0];
    const finishReason = String(candidate?.finishReason ?? 'UNKNOWN');
    const usage = envelope?.usageMetadata ?? {};
    let parsed: Record<string, unknown>;
    try {
      parsed = parseModelJson(answer);
    } catch (parseError) {
      // Recover only fully quoted names when Gemini explicitly hit its token cap.
      const arrayStart = answer.indexOf('"ingredients"');
      const arrayOpen = arrayStart >= 0 ? answer.indexOf('[', arrayStart) : -1;
      if (arrayOpen >= 0 && finishReason === 'MAX_TOKENS') {
        const arrayText = answer.slice(arrayOpen + 1);
        const recovered = [...arrayText.matchAll(/"((?:\\\\.|[^"\\\\])*)"/g)]
          .map((match) => { try { return JSON.parse('"' + match[1] + '"'); } catch { return ''; } })
          .filter((value) => typeof value === 'string' && value.trim().length > 1);
        if (recovered.length > 0) {
          parsed = { ingredients: recovered, confidence: 0.5 };
          console.warn('[recognize-ingredients] recovered complete names from truncated JSON', { finishReason, recoveredCount: recovered.length });
        } else {
          return reply({ error: 'Gemini stopped before completing the ingredient list. Please try again.', code: 'GEMINI_OUTPUT_TRUNCATED', retryable: true, finishReason, usage }, 502);
        }
      } else {
        console.error('[recognize-ingredients] invalid model JSON', { finishReason, detail: parseError instanceof Error ? parseError.message : String(parseError), answerPreview: answer.slice(0, 300) });
        return reply({ error: 'Gemini returned an incomplete ingredient result. Please try again.', code: 'GEMINI_INVALID_JSON', retryable: true, finishReason, usage }, 502);
      }
    }
    if (!Array.isArray(parsed.ingredients)) {
      console.error('[recognize-ingredients] invalid schema', Object.keys(parsed));
      return reply({
        error: 'Gemini could not return a valid ingredient list. Please try the photo again.',
        code: 'INVALID_INGREDIENT_SCHEMA',
        retryable: true,
      }, 502);
    }
    const rawIngredients = parsed.ingredients;
    const ingredients = [...new Set(
      rawIngredients
        .filter((item: unknown): item is string => typeof item === 'string')
        .map((item: string) => item.trim().replace(/\s+/g, ' '))
        .filter((item: string) => item.length > 1 && item.length <= 60),
    )].slice(0, 25);
    const rawConfidence = Number(parsed.confidence ?? 0);
    const confidence = Number.isFinite(rawConfidence)
      ? Math.max(0, Math.min(1, rawConfidence))
      : 0;

    console.log('[recognize-ingredients] success', {
      elapsedMs: Date.now() - startedAt,
      count: ingredients.length,
      model,
    });

    return reply({
      ingredients,
      confidence,
      ...(ingredients.length === 0 ? { reason: 'no_food_detected' } : {}),
      provider: 'google-gemini',
      model,
    });
  } catch (error) {
    const message = error instanceof Error ? error.message : String(error);
    console.error('[recognize-ingredients] failed:', message);
    if (error instanceof DOMException && error.name === 'AbortError') {
      return reply({
        error: 'Food recognition timed out. Try a smaller, clearer photo.',
        code: 'GEMINI_TIMEOUT',
        retryable: true,
      }, 504);
    }
    return reply({
      error: 'The recognition request could not be processed.',
      code: message.includes('JSON') ? 'GEMINI_INVALID_JSON' : 'RECOGNITION_REQUEST_FAILED',
      detail: message.slice(0, 300),
      retryable: true,
    }, 502);
  }
});
