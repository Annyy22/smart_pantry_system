import 'jsr:@supabase/functions-js/edge-runtime.d.ts';
import { createClient } from 'https://esm.sh/@supabase/supabase-js@2';

const cors = {
  'Access-Control-Allow-Origin': '*',
  'Access-Control-Allow-Headers': 'authorization, x-client-info, apikey, content-type',
  'Access-Control-Allow-Methods': 'POST, OPTIONS',
};
const reply = (body: Record<string, unknown>, status = 200) =>
  new Response(JSON.stringify(body), { status, headers: { ...cors, 'Content-Type': 'application/json', 'Cache-Control': 'no-store' } });

const aliases: Record<string, string> = {
  scallion: 'spring onion',
  'green onion': 'spring onion',
  cilantro: 'coriander',
  'bell pepper': 'capsicum',
  'chinese cabbage': 'napa cabbage',
  'pak choi': 'bok choy',
};

function normalize(value: string): string {
  const key = value.trim().toLowerCase().replace(/\s+/g, ' ');
  return aliases[key] ?? key.replace(/\b\w/g, (letter) => letter.toUpperCase());
}


const numberWords: Record<string, number> = {
  one: 1, two: 2, three: 3, four: 4, five: 5, six: 6, seven: 7, eight: 8, nine: 9, ten: 10, eleven: 11, twelve: 12, thirteen: 13, fourteen: 14, fifteen: 15,
  sixteen: 16, seventeen: 17, eighteen: 18, nineteen: 19, twenty: 20,
  a: 1, an: 1,
};
const fallbackUnits = new Set(['pcs', 'piece', 'pieces', 'g', 'kg', 'ml', 'l', 'bottle', 'bottles', 'carton', 'cartons', 'pack', 'packs', 'bunch', 'bunches', 'dozen', 'item']);

function extractFromTranscript(transcript: string, allowedNames: string[]) {
  const tokens = transcript.toLowerCase().match(/[a-z]+|\d+(?:\.\d+)?/g) ?? [];
  const candidates = allowedNames.map((name) => ({
    name,
    words: name.toLowerCase().match(/[a-z]+/g) ?? [],
  })).filter((entry) => entry.words.length > 0)
    .sort((a, b) => b.words.length - a.words.length || b.name.length - a.name.length);
  const found = new Map<string, { name: string; quantity: number; unit: string; confidence: number }>();

  for (let i = 0; i < tokens.length; i++) {
    let match: typeof candidates[number] | undefined;
    let consumed = 0;
    for (const candidate of candidates) {
      const lastWord = candidate.words[candidate.words.length - 1];
      const plural = lastWord === 'tomato' || lastWord === 'potato'
        ? lastWord + 'es'
        : lastWord.endsWith('y')
          ? lastWord.slice(0, -1) + 'ies'
          : /(?:s|x|ch|sh)$/.test(lastWord) ? lastWord + 'es' : lastWord + 's';
      // Catalogue entries are often stored as plural labels (for example
      // "Eggs"), while people naturally say the singular ("four egg").
      // Match both directions without producing malformed forms like "eggses".
      const singular = lastWord.endsWith('ies')
        ? lastWord.slice(0, -3) + 'y'
        : /(?:ches|shes|xes|zes)$/.test(lastWord)
          ? lastWord.slice(0, -2)
          : lastWord.endsWith('oes')
            ? lastWord.slice(0, -2)
            : lastWord.endsWith('s') && !lastWord.endsWith('ss')
              ? lastWord.slice(0, -1)
              : lastWord;
      const variants = [
        candidate.words,
        candidate.words.map((word, index) => index === candidate.words.length - 1 ? plural : word),
        candidate.words.map((word, index) => index === candidate.words.length - 1 ? singular : word),
      ];
      const variant = variants.find((words) => words.every((word, offset) => tokens[i + offset] === word));
      if (variant) { match = candidate; consumed = variant.length; break; }
    }
    if (!match) continue;

    // Accept natural speech in either order: "3 tomatoes" and
    // "tomatoes 3". Consume a trailing number so it cannot be read as
    // another item on the next loop iteration.
    const beforeQuantity = tokens[i - 1];
    const afterQuantity = tokens[i + consumed];
    const isQuantity = (value: string | undefined) =>
      value != null && (/^\d+(?:\.\d+)?$/.test(value) || numberWords[value] != null);
    const quantityAfterName = !isQuantity(beforeQuantity) && isQuantity(afterQuantity);
    const rawQuantity = quantityAfterName ? afterQuantity : beforeQuantity;
    const quantity = rawQuantity && /^\d+(?:\.\d+)?$/.test(rawQuantity)
      ? Number(rawQuantity)
      : numberWords[rawQuantity ?? ''] ?? 1;
    if (!Number.isFinite(quantity) || quantity <= 0 || quantity > 10000) continue;

    const unitIndex = i + consumed + (quantityAfterName ? 1 : 0);
    const possibleUnit = tokens[unitIndex];
    const unit = possibleUnit && fallbackUnits.has(possibleUnit) ? possibleUnit : 'item';
    const key = match.name.toLowerCase() + '|' + unit;
    const previous = found.get(key);
    if (previous) previous.quantity += quantity;
    else found.set(key, { name: match.name, quantity, unit, confidence: 1 });
    i += consumed - 1 + (quantityAfterName ? 1 : 0);
  }
  return [...found.values()].slice(0, 20);
}

function parseObject(raw: string): Record<string, unknown> {
  const clean = raw.trim().replace(/^```(?:json)?/i, '').replace(/```$/i, '').trim();
  const start = clean.indexOf('{');
  const end = clean.lastIndexOf('}');
  if (start < 0 || end <= start) throw new Error('Invalid AI response');
  return JSON.parse(clean.slice(start, end + 1));
}

Deno.serve(async (req) => {
  if (req.method === 'OPTIONS') return new Response(null, { status: 204, headers: cors });
  if (req.method !== 'POST') return reply({ error: 'Method not allowed' }, 405);

  try {
    const { transcript } = await req.json();
    if (typeof transcript !== 'string' || !transcript.trim() || transcript.length > 1200) {
      return reply({ error: 'Please provide a short voice transcript.', code: 'INVALID_TRANSCRIPT' }, 400);
    }

    const supabaseUrl = Deno.env.get('SUPABASE_URL');
    const serviceKey = Deno.env.get('SUPABASE_SERVICE_ROLE_KEY');
    const geminiKey = Deno.env.get('GEMINI_API_KEY');
    if (!supabaseUrl || !serviceKey) {
      return reply({ error: 'Configure SUPABASE_URL and SUPABASE_SERVICE_ROLE_KEY in Edge Function secrets.', code: 'MISSING_SECRETS' }, 503);
    }

    // The ingredient catalogue is the allow-list. The model cannot add arbitrary nouns.
    const admin = createClient(supabaseUrl, serviceKey, { auth: { persistSession: false } });
    const { data: catalogue, error: catalogueError } = await admin
      .from('ingredients')
      .select('name')
      .limit(2500);
    if (catalogueError) throw new Error('Could not load the ingredient catalogue: ' + catalogueError.message);

    const allowedNames = [...new Set((catalogue ?? [])
      .map((row: { name?: unknown }) => typeof row.name === 'string' ? normalize(row.name) : '')
      .filter((name: string) => name.length > 1))].slice(0, 2500);
    if (allowedNames.length === 0) return reply({ items: [], reason: 'empty_ingredient_catalogue' });

    // Gemini is optional for simple voice shopping requests. A missing or unavailable
    // provider must not block exact catalogue matches from being added.
    if (!geminiKey) {
      const fallbackItems = extractFromTranscript(transcript, allowedNames);
      if (fallbackItems.length > 0) {
        console.warn('[extract-shopping-items] Gemini key missing; using catalogue fallback');
        return reply({ items: fallbackItems, extractionMode: 'catalogue_fallback' });
      }
      return reply({ items: [], status: 'not_found', message: 'Not Found' });
    }

    const prompt = `You extract grocery ingredients from a short spoken shopping request.
Only select ingredient names from this exact allowed catalogue:
${allowedNames.join(', ')}

Rules:
- Ignore greetings, chit-chat, explanations, jokes, non-food products and unrelated speech.
- Return only food ingredients that the speaker clearly intends to buy.
- Never invent an ingredient or output a name outside the catalogue.
- Extract quantities only when explicitly spoken. If absent, use quantity 1 and unit "item".
- Preserve the spoken quantity and compatible unit (pcs, g, kg, ml, L, bottle, carton, pack, bunch, dozen, item).
- Resolve corrections: if the speaker says to cancel/remove an item, do not include it.
- Merge repeated mentions of the same ingredient and unit by adding quantities.
- Accept English speech only. If the transcript is not English or is too unclear to understand reliably, return an empty items array.
- Always return ingredient names and units in English.
- If no clear food ingredient is requested, return an empty items array.
Return strict JSON: { "items": [{ "name": string, "quantity": number, "unit": string, "confidence": number }] }.
Transcript: ${transcript}`;

    let response: Response | null = null;
    let networkFailure = '';
    try {
      response = await fetch('https://generativelanguage.googleapis.com/v1beta/models/gemini-3.8-flash:generateContent', {
        method: 'POST',
        headers: { 'Content-Type': 'application/json', 'x-goog-api-key': geminiKey },
        body: JSON.stringify({
          contents: [{ role: 'user', parts: [{ text: prompt }] }],
          generationConfig: {
            responseMimeType: 'application/json',
            responseJsonSchema: {
              type: 'object',
              properties: {
                items: {
                  type: 'array',
                  items: {
                    type: 'object',
                    properties: {
                      name: { type: 'string' },
                      quantity: { type: 'number' },
                      unit: { type: 'string' },
                      confidence: { type: 'number' },
                    },
                    required: ['name', 'quantity', 'unit', 'confidence'],
                  },
                },
              },
              required: ['items'],
            },
            maxOutputTokens: 1200,
          },
        }),
        signal: AbortSignal.timeout(20000),
      });
    } catch (error) {
      networkFailure = error instanceof Error ? error.message : String(error);
      console.warn('[extract-shopping-items] Gemini request failed; using catalogue fallback', networkFailure);
    }
    if (!response) {
      const fallbackItems = extractFromTranscript(transcript, allowedNames);
      return reply(fallbackItems.length > 0
        ? { items: fallbackItems, extractionMode: 'catalogue_fallback' }
        : { items: [], status: 'not_found', message: 'Not Found', extractionMode: 'catalogue_fallback' });
    }
    if (!response.ok) {
      const providerError = (await response.text()).slice(0, 1000);
      console.error('[extract-shopping-items] Gemini generateContent error', response.status, providerError);
      const code = response.status === 404
        ? 'AI_MODEL_UNAVAILABLE'
        : response.status === 429
          ? 'AI_RATE_LIMITED'
          : response.status >= 500
            ? 'AI_PROVIDER_UNAVAILABLE'
            : 'AI_PROVIDER_ERROR';
      // Keep voice shopping usable during Gemini outages. The fallback only accepts
      // exact ingredient names (or simple plurals) from the database catalogue.
      const fallbackItems = extractFromTranscript(transcript, allowedNames);
      if (fallbackItems.length > 0) {
        console.warn('[extract-shopping-items] using catalogue-only transcript fallback', code);
        return reply({ items: fallbackItems, extractionMode: 'catalogue_fallback' });
      }
      return reply({ items: [], status: 'not_found', message: 'Not Found', extractionMode: 'catalogue_fallback' });
    }

    const envelope = await response.json();
    const answer = envelope?.candidates?.[0]?.content?.parts
      ?.map((part: { text?: string }) => typeof part.text === 'string' ? part.text : '')
      .join('') ?? '';
    if (!answer) return reply({ items: [], status: 'not_found', message: 'Not Found' });

    const parsed = parseObject(answer);
    const allowed = new Map(allowedNames.map((name) => [name.toLowerCase(), name]));
    const validUnits = new Set(['pcs', 'piece', 'pieces', 'g', 'kg', 'ml', 'l', 'bottle', 'bottles', 'carton', 'cartons', 'pack', 'packs', 'bunch', 'bunches', 'dozen', 'item']);
    const items = Array.isArray(parsed.items) ? parsed.items.flatMap((raw: Record<string, unknown>) => {
      if (!raw || typeof raw !== 'object' || typeof raw.name !== 'string') return [];
      const name = allowed.get(normalize(raw.name).toLowerCase());
      const quantity = Number(raw.quantity);
      const unit = typeof raw.unit === 'string' ? raw.unit.toLowerCase().trim() : 'item';
      const confidence = Number(raw.confidence);
      if (!name || !Number.isFinite(quantity) || quantity <= 0 || quantity > 10000) return [];
      if (!validUnits.has(unit) || !Number.isFinite(confidence) || confidence < 0.72) return [];
      return [{ name, quantity, unit, confidence }];
    }).slice(0, 20) : [];

    // Merge duplicate normalized names/units defensively after model output.
    const merged = new Map<string, { name: string; quantity: number; unit: string; confidence: number }>();
    for (const item of items) {
      const key = item.name.toLowerCase() + '|' + item.unit;
      const previous = merged.get(key);
      if (previous) previous.quantity += item.quantity;
      else merged.set(key, { ...item });
    }
    const extractedItems = [...merged.values()];
    if (extractedItems.length === 0) {
      // If the model misses a simple phrase such as "four egg", retry with
      // the deterministic catalogue matcher before telling the user nothing
      // was found.
      const fallbackItems = extractFromTranscript(transcript, allowedNames);
      if (fallbackItems.length > 0) {
        return reply({ items: fallbackItems, status: 'success', extractionMode: 'catalogue_fallback' });
      }
      return reply({ items: [], status: 'not_found', message: 'Not Found' });
    }
    return reply({ items: extractedItems, status: 'success' });
  } catch (error) {
    const message = error instanceof Error ? error.message : String(error);
    console.error('[extract-shopping-items] failed', message);
    // Catalogue/database failures are service availability problems, not
    // speech-recognition failures. Return a useful code for Flutter diagnostics.
    const isCatalogueFailure = message.includes('ingredient catalogue');
    return reply({
      error: isCatalogueFailure
        ? 'Could not load the food catalogue. Please try again shortly.'
        : 'Could not extract food items from this speech.',
      code: isCatalogueFailure ? 'CATALOGUE_UNAVAILABLE' : 'EXTRACTION_FAILED',
    }, isCatalogueFailure ? 503 : 502);
  }
});
