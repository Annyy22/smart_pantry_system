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
    if (!supabaseUrl || !serviceKey || !geminiKey) {
      return reply({ error: 'Configure SUPABASE_SERVICE_ROLE_KEY and GEMINI_API_KEY in Edge Function secrets.', code: 'MISSING_SECRETS' }, 503);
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
- Support English, Mandarin Chinese and Bahasa Malaysia input; output ingredient names in the catalogue's English form.
- If no clear food ingredient is requested, return an empty items array.
Return strict JSON: { "items": [{ "name": string, "quantity": number, "unit": string, "confidence": number }] }.
Transcript: ${transcript}`;

    const response = await fetch('https://generativelanguage.googleapis.com/v1beta/interactions', {
      method: 'POST',
      headers: { 'Content-Type': 'application/json', 'x-goog-api-key': geminiKey },
      body: JSON.stringify({
        model: 'gemini-3.8-flash',
        input: prompt,
        response_format: {
          type: 'text',
          mime_type: 'application/json',
          schema: {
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
        },
        generation_config: { max_output_tokens: 1200 },
      }),
      signal: AbortSignal.timeout(20000),
    });
    if (!response.ok) {
      const providerError = (await response.text()).slice(0, 1000);
      console.error('[extract-shopping-items] Gemini Interactions API error', response.status, providerError);
      const code = response.status === 404
        ? 'AI_MODEL_UNAVAILABLE'
        : response.status === 429
          ? 'AI_RATE_LIMITED'
          : 'AI_PROVIDER_ERROR';
      return reply({ error: 'AI extraction is temporarily unavailable. Please try again.', code }, 503);
    }

    const envelope = await response.json();
    const interactionText = Array.isArray(envelope?.steps)
      ? envelope.steps
          .filter((step: { type?: string }) => step?.type === 'model_output')
          .flatMap((step: { content?: Array<{ type?: string; text?: string }> }) => Array.isArray(step.content) ? step.content : [])
          .filter((part: { type?: string; text?: string }) => part?.type === 'text' && typeof part.text === 'string')
          .map((part: { text?: string }) => part.text ?? '')
          .join('')
      : '';
    const answer = typeof envelope?.output_text === 'string'
      ? envelope.output_text
      : interactionText || envelope?.candidates?.[0]?.content?.parts?.map((part: { text?: string }) => part.text ?? '').join('') ?? '';
    if (!answer) return reply({ items: [] });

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
    return reply({ items: [...merged.values()] });
  } catch (error) {
    console.error('[extract-shopping-items] failed', error);
    return reply({ error: 'Could not extract food items from this speech.', code: 'EXTRACTION_FAILED' }, 502);
  }
});
