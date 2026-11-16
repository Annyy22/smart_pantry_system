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
Inspect the entire supplied image and identify every distinct edible ingredient
that is clearly visible. Include fresh produce, fruit, meat, seafood, eggs,
dairy, grains, noodles, herbs, spices, sauces and packaged food when their
contents or labels are visually identifiable.

For EACH ingredient, actively estimate the quantity visible in the photo. Quantity detection is a required part of this task:
- Count every separately visible item, not just the ingredient type. Examples:
  3 tomatoes = 3 pieces; 2 onions = 2 pieces; 5 bananas = 5 pieces;
  6 eggs = 6 eggs; 4 chicken drumsticks = 4 pieces.
- Inspect the whole image and count repeated objects carefully. Do not report
  quantity 1 merely because there is one ingredient name or one group.
- For loose foods, count individual pieces when distinguishable. For small
  loose foods that cannot be counted, use g only when a defensible visual
  estimate is possible; otherwise return null.
- For a clearly visible bunch, bag, pack, bottle, carton or can, count packages
  and use the matching unit (bunch, bag, pack, bottle, carton or can). If a
  readable net-weight/volume label is visible, use that stated amount and unit.
- Do not invent package sizes, weights, volumes, or contents from appearance.
  Do not infer the number of items hidden inside an opaque package.
- If exactly one separate item is clearly visible, quantity may be 1. If several
  are visible, return their actual count. If overlap or occlusion prevents a
  reliable count, set estimated_quantity and unit to null rather than guessing.
- Quantity must be a positive number when supplied. Use a unit that matches
  the counted amount (piece, egg, bunch, bag, pack, bottle, carton, can, g, kg,
  ml or L).

Do not guess hidden ingredients, kitchen tools, plates, packaging materials,
or non-food objects. Use common English ingredient names, singular where
appropriate. Merge duplicates of the same ingredient and sum their visible
counts when possible. Keep ingredient_details names consistent with ingredients.
Return only JSON with:
- "ingredients": ingredient-name strings
- "ingredient_details": objects containing name, category, estimated_quantity,
  unit, and package_info (use null for unknown fields)
- "confidence": a number from 0 to 1
If no food is clearly visible, return empty ingredients and ingredient_details
arrays and confidence 0.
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

type IngredientDetail = {
  name: string;
  category: string | null;
  estimated_quantity: number | null;
  unit: string | null;
  package_info: string | null;
};

const INGREDIENT_ALIASES: Record<string, string> = {
  scallion: 'spring onion', 'green onion': 'spring onion',
  cilantro: 'coriander', 'bell pepper': 'capsicum',
  'garbanzo bean': 'chickpea', 'garbanzo beans': 'chickpea',
};

function normalizeIngredient(value: string): string {
  const cleaned = value.trim().replace(/\s+/g, ' ').toLowerCase();
  return INGREDIENT_ALIASES[cleaned] ?? cleaned.replace(/\b\w/g, (letter) => letter.toUpperCase());
}

function validateIngredients(value: unknown): string[] {
  if (!Array.isArray(value)) return [];
  return [...new Set(value.filter((item): item is string => typeof item === 'string')
    .map(normalizeIngredient).filter((item) => item.length > 1 && item.length <= 60))].slice(0, 25);
}

function extractFoodDetails(value: unknown, ingredients: string[]): IngredientDetail[] {
  if (!Array.isArray(value)) return [];
  const allowed = new Set(ingredients.map((name) => name.toLowerCase()));
  return value.flatMap((entry): IngredientDetail[] => {
    if (!entry || typeof entry !== 'object') return [];
    const item = entry as Record<string, unknown>;
    if (typeof item.name !== 'string') return [];
    const name = normalizeIngredient(item.name);
    if (!allowed.has(name.toLowerCase())) return [];
    const quantity = typeof item.estimated_quantity === 'number' &&
      Number.isFinite(item.estimated_quantity) && item.estimated_quantity >= 0
      ? item.estimated_quantity : null;
    return [{
      name,
      category: typeof item.category === 'string' ? item.category.slice(0, 40) : null,
      estimated_quantity: quantity,
      unit: typeof item.unit === 'string' ? item.unit.slice(0, 24) : null,
      package_info: typeof item.package_info === 'string' ? item.package_info.slice(0, 120) : null,
    }];
  }).slice(0, 25);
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

    // Try the configured Gemini model first, then the current stable Flash
    // model if the configured model is unavailable or temporarily rate-limited.
    // Keep the total provider wait bounded for the mobile client.
    const preferredModel = Deno.env.get('GEMINI_VISION_MODEL') || 'gemini-3.6-flash';
    const geminiModels = [...new Set([preferredModel, 'gemini-3.5-flash-lite', 'gemini-3.8-flash'])];
    const attemptedModels: string[] = [];
    let model = preferredModel;
    let response: Response | null = null;
    let lastNetworkError = '';
    let lastProviderDetail = '';
    let lastProviderStatus = 0;

    if (apiKey) {
      for (const candidateModel of geminiModels) {
        attemptedModels.push(candidateModel);
        model = candidateModel;
        const controller = new AbortController();
        const timer = setTimeout(() => controller.abort(), 22_000);
        try {
          const candidateResponse = await fetch(
            'https://generativelanguage.googleapis.com/v1beta/models/' +
              encodeURIComponent(candidateModel) + ':generateContent',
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
                      ingredient_details: {
                        type: 'array',
                        items: {
                          type: 'object',
                          properties: {
                            name: { type: 'string' },
                            category: { type: ['string', 'null'] },
                            estimated_quantity: { type: ['number', 'null'] },
                            unit: { type: ['string', 'null'] },
                            package_info: { type: ['string', 'null'] },
                          },
                          required: ['name', 'category', 'estimated_quantity', 'unit', 'package_info'],
                        },
                      },
                      confidence: { type: 'number' },
                    },
                    required: ['ingredients', 'ingredient_details', 'confidence'],
                    propertyOrdering: ['ingredients', 'ingredient_details', 'confidence'],
                  },
                  maxOutputTokens: 1024,
                },
              }),
            },
          );
          if (candidateResponse.ok) {
            response = candidateResponse;
            break;
          }
          lastProviderStatus = candidateResponse.status;
          lastProviderDetail = (await candidateResponse.clone().text()).slice(0, 800);
          response = candidateResponse;
          const canTryAnotherGeminiModel = candidateResponse.status === 404 ||
            candidateResponse.status === 429 || candidateResponse.status >= 500;
          if (!canTryAnotherGeminiModel) break;
        } catch (error) {
          lastNetworkError = error instanceof Error ? error.message : String(error);
          response = null;
          console.warn('[recognize-ingredients] Gemini model request failed', {
            model: candidateModel,
            detail: lastNetworkError.slice(0, 180),
          });
        } finally {
          clearTimeout(timer);
        }
      }
    }

    let provider = 'google-gemini';
    let openAiResponse = false;
    const openAiKey = Deno.env.get('OPENAI_API_KEY');
    const geminiStatus = response?.status ?? lastProviderStatus;
    const shouldFallback = !response?.ok &&
      (!response || geminiStatus === 401 || geminiStatus === 403 ||
        geminiStatus === 404 || geminiStatus === 408 || geminiStatus === 429 || geminiStatus >= 500);

    console.log('[recognize-ingredients] provider availability', { geminiConfigured: Boolean(apiKey), openAiConfigured: Boolean(openAiKey), geminiStatus: geminiStatus || undefined });
    if (shouldFallback && openAiKey) {
      console.log('[recognize-ingredients] starting OpenAI fallback');
      const openAiModel = Deno.env.get('OPENAI_VISION_MODEL') || 'gpt-5.4-mini';
      const supportedOpenAiMime = new Set(['image/jpeg', 'image/jpg', 'image/png', 'image/webp', 'image/gif']);
      if (supportedOpenAiMime.has(mime)) {
        const controller = new AbortController();
        const timer = setTimeout(() => controller.abort(), 12_000);
        try {
          const fallbackResponse = await fetch('https://api.openai.com/v1/chat/completions', {
            method: 'POST',
            headers: { 'Content-Type': 'application/json', 'Authorization': 'Bearer ' + openAiKey },
            signal: controller.signal,
            body: JSON.stringify({
              model: openAiModel,
              messages: [{
                role: 'user',
                content: [
                  { type: 'text', text: prompt },
                  { type: 'image_url', image_url: { url: 'data:' + mime + ';base64,' + image, detail: 'high' } },
                ],
              }],
              tools: [{
                type: 'function',
                function: {
                  name: 'recognize_ingredients',
                  description: 'Return clearly visible edible ingredients with normalized names and cautious visual details.',
                  strict: true,
                  parameters: {
                    type: 'object',
                    properties: {
                      ingredients: { type: 'array', items: { type: 'string' } },
                      confidence: { type: 'number' },
                      ingredient_details: {
                        type: 'array',
                        items: {
                          type: 'object',
                          properties: {
                            name: { type: 'string' },
                            category: { type: ['string', 'null'] },
                            estimated_quantity: { type: ['number', 'null'] },
                            unit: { type: ['string', 'null'] },
                            package_info: { type: ['string', 'null'] },
                          },
                          required: ['name', 'category', 'estimated_quantity', 'unit', 'package_info'],
                          additionalProperties: false,
                        },
                      },
                    },
                    required: ['ingredients', 'confidence', 'ingredient_details'],
                    additionalProperties: false,
                  },
                },
              }],
              tool_choice: { type: 'function', function: { name: 'recognize_ingredients' } },
              max_completion_tokens: 1400,
            }),
          });
          if (fallbackResponse.ok) {
            response = fallbackResponse;
            provider = 'openai';
            model = openAiModel;
            openAiResponse = true;
          } else {
            const detail = (await fallbackResponse.text()).slice(0, 800);
            let providerErrorCode = '';
            try {
              providerErrorCode = String(
                (JSON.parse(detail) as Record<string, unknown>)?.error &&
                ((JSON.parse(detail) as Record<string, unknown>).error as Record<string, unknown>)?.code || '',
              );
            } catch {
              providerErrorCode = '';
            }
            const creditsExhausted = providerErrorCode === 'insufficient_quota' ||
              providerErrorCode === 'credit_balance_exhausted';
            console.error('[recognize-ingredients] OpenAI fallback HTTP', fallbackResponse.status, detail);
            return reply({
              error: creditsExhausted
                ? !apiKey
                  ? 'Gemini recognition is not configured and the OpenAI fallback has no credits. Add a valid GEMINI_API_KEY in Supabase Edge Function Secrets.'
                  : geminiStatus === 429
                  ? 'Gemini is rate-limited and the OpenAI fallback has no credits. Check Gemini API quota or billing, then try again.'
                  : 'Gemini recognition is temporarily unavailable and the OpenAI fallback has no credits. Check the Gemini API key, model access and quota.'
                : fallbackResponse.status === 401 || fallbackResponse.status === 403
                ? 'OpenAI fallback authentication failed. Check the OPENAI_API_KEY secret.'
                : fallbackResponse.status === 429
                ? 'Both recognition providers are rate-limited. Please wait and try again.'
                : 'Gemini and OpenAI recognition services are currently unavailable.',
              code: creditsExhausted
                ? !apiKey
                  ? 'MISSING_VISION_PROVIDER_KEYS'
                  : geminiStatus === 429
                  ? 'GEMINI_QUOTA_EXCEEDED'
                  : 'GEMINI_PROVIDER_UNAVAILABLE'
                : fallbackResponse.status === 401 || fallbackResponse.status === 403
                ? 'OPENAI_AUTH_FAILED'
                : fallbackResponse.status === 429
                ? 'VISION_PROVIDERS_RATE_LIMITED'
                : 'VISION_PROVIDERS_UNAVAILABLE',
              retryable: creditsExhausted
                ? Boolean(apiKey) && geminiStatus !== 429
                : fallbackResponse.status === 429 || fallbackResponse.status >= 500,
              geminiStatus: geminiStatus || undefined,
              openAiStatus: fallbackResponse.status,
              detail,
            }, 503);
          }
        } catch (error) {
          const detail = error instanceof Error ? error.message : String(error);
          console.error('[recognize-ingredients] OpenAI fallback network failure', detail);
          return reply({
            error: 'Gemini and OpenAI recognition services could not complete this request. Please try again.',
            code: 'VISION_PROVIDERS_UNAVAILABLE',
            retryable: true,
            geminiStatus: geminiStatus || undefined,
            detail: detail.slice(0, 240),
          }, 503);
        } finally {
          clearTimeout(timer);
        }
      } else {
        console.warn('[recognize-ingredients] OpenAI fallback skipped for unsupported MIME type', mime);
      }
    }

    if (!response?.ok) {
      if (!apiKey && !openAiKey) {
        return reply({
          error: 'Configure GEMINI_API_KEY or OPENAI_API_KEY in Supabase Edge Function Secrets.',
          code: 'MISSING_VISION_PROVIDER_KEYS',
          setup: 'Supabase Dashboard → Edge Functions → Secrets',
        }, 503);
      }
      if (!openAiKey && shouldFallback) {
        return reply({
          error: 'Gemini is unavailable and OPENAI_API_KEY is not configured for fallback.',
          code: 'OPENAI_FALLBACK_NOT_CONFIGURED',
          retryable: true,
          attemptedModels,
          providerStatus: geminiStatus || undefined,
        }, 503);
      }
    }

    if (!response) {
      const providerUnavailable = lastProviderStatus >= 500 || lastProviderStatus === 429 || lastProviderStatus === 404;
      return reply({
        error: openAiKey && !new Set(['image/jpeg', 'image/jpg', 'image/png', 'image/webp', 'image/gif']).has(mime)
          ? 'Gemini is unavailable. OpenAI fallback accepts JPG, PNG, WEBP or GIF; please choose a supported photo.'
          : providerUnavailable
          ? 'Gemini vision models are temporarily unavailable. Please try again shortly.'
          : 'The recognition service could not connect to Gemini. Please try again shortly.',
        code: openAiKey && !new Set(['image/jpeg', 'image/jpg', 'image/png', 'image/webp', 'image/gif']).has(mime)
          ? 'OPENAI_FALLBACK_UNSUPPORTED_IMAGE_TYPE'
          : providerUnavailable ? 'GEMINI_PROVIDER_UNAVAILABLE' : 'GEMINI_NETWORK_UNAVAILABLE',
        retryable: true,
        attemptedModels,
        providerStatus: lastProviderStatus || undefined,
        detail: lastProviderDetail || lastNetworkError.slice(0, 240),
      }, 503);
    }
    if (!response.ok) {
      const providerDetail = (await response.text()).slice(0, 1200);
      console.error('[recognize-ingredients] provider HTTP', response.status, providerDetail);
      return reply({
        error: openAiResponse ? 'OpenAI Vision could not process this photo.' : modelErrorMessage(response.status),
        code: openAiResponse ? 'OPENAI_PROVIDER_ERROR' : (response.status === 429 ? 'GEMINI_QUOTA_EXCEEDED' : 'GEMINI_PROVIDER_ERROR'),
        retryable: response.status === 429 || response.status >= 500,
        providerStatus: response.status,
        attemptedModels,
        provider,
        model,
        providerDetail,
      }, response.status === 429 ? 429 : 502);
    }

    const envelope = await response.json();
    let answer = '';
    let candidate: Record<string, unknown> = {};
    let finishReason = 'UNKNOWN';
    let usage: Record<string, unknown> = {};
    if (openAiResponse) {
      candidate = envelope?.choices?.[0] ?? {};
      const openAiMessage = candidate.message as Record<string, unknown> | undefined;
      const toolCalls = candidate?.tool_calls;
      const functionCall = Array.isArray(toolCalls)
        ? toolCalls.find((call: Record<string, unknown>) =>
            (call.function as Record<string, unknown> | undefined)?.name === 'recognize_ingredients')
        : undefined;
      const functionArguments = (functionCall?.function as Record<string, unknown> | undefined)?.arguments;
      const content = openAiMessage?.content;
      answer = typeof functionArguments === 'string'
        ? functionArguments.trim()
        : typeof content === 'string'
        ? content.trim()
        : Array.isArray(content)
        ? content.map((part: Record<string, unknown>) => typeof part.text === 'string' ? part.text : '').join('\\n').trim()
        : '';
      finishReason = String(candidate?.finish_reason ?? 'UNKNOWN');
      usage = envelope?.usage ?? {};
    } else {
      const parts = envelope?.candidates?.[0]?.content?.parts;
      answer = Array.isArray(parts)
        ? parts.map((part: Record<string, unknown>) => typeof part.text === 'string' ? part.text : '').join('\\n').trim()
        : '';
      candidate = envelope?.candidates?.[0] ?? {};
      finishReason = String(candidate?.finishReason ?? 'UNKNOWN');
      usage = envelope?.usageMetadata ?? {};
    }
    if (!answer) {
      return reply({
        error: 'The vision provider returned no ingredient result. Try a brighter photo with the food separated.',
        code: 'EMPTY_VISION_RESPONSE',
        provider,
        finishReason,
      }, 502);
    }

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
          return reply({ error: 'The vision provider stopped before completing the ingredient list. Please try again.', code: 'VISION_OUTPUT_TRUNCATED', retryable: true, provider, finishReason, usage }, 502);
        }
      } else {
        console.error('[recognize-ingredients] invalid vision JSON', { finishReason, detail: parseError instanceof Error ? parseError.message : String(parseError), answerPreview: answer.slice(0, 300) });
        return reply({ error: 'The vision provider returned an incomplete ingredient result. Please try again.', code: 'VISION_INVALID_JSON', retryable: true, provider, finishReason, usage }, 502);
      }
    }
    if (!Array.isArray(parsed.ingredients)) {
      console.error('[recognize-ingredients] invalid schema', Object.keys(parsed));
      return reply({
        error: 'The vision provider could not return a valid ingredient list. Please try the photo again.',
        code: 'INVALID_INGREDIENT_SCHEMA',
        retryable: true,
      }, 502);
    }
    const ingredients = validateIngredients(parsed.ingredients);
    const ingredientDetails = extractFoodDetails(parsed.ingredient_details, ingredients);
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
      ingredientDetails,
      confidence,
      ...(ingredients.length === 0 ? { reason: 'no_food_detected' } : {}),
      provider,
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
