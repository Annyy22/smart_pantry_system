import 'jsr:@supabase/functions-js/edge-runtime.d.ts';

const cors = {
  'Access-Control-Allow-Origin': '*',
  'Access-Control-Allow-Headers': 'authorization, x-client-info, apikey, content-type',
  'Access-Control-Allow-Methods': 'POST, OPTIONS',
  'Access-Control-Max-Age': '86400',
  'Vary': 'Origin',
};
const headers = { ...cors, 'Content-Type': 'application/json', 'Cache-Control': 'no-store' };
const MODEL = '@cf/moondream/moondream3.1-9B-A2B';

function reply(body: Record<string, unknown>, status = 200) {
  return new Response(JSON.stringify(body), { status, headers });
}
function parseObject(raw: string): Record<string, unknown> {
  const clean = raw.trim().replace(/^```(?:json)?/i, '').replace(/```$/, '').trim();
  try { return JSON.parse(clean); } catch {
    const a = clean.indexOf('{'), b = clean.lastIndexOf('}');
    if (a >= 0 && b > a) return JSON.parse(clean.slice(a, b + 1));
    throw new Error('Vision model returned invalid JSON');
  }
}

Deno.serve(async (req) => {
  if (req.method === 'OPTIONS') return new Response('ok', { status: 204, headers: cors });
  if (req.method !== 'POST') return reply({ error: 'Method not allowed' }, 405);

  try {
    const account = Deno.env.get('CLOUDFLARE_ACCOUNT_ID');
    const token = Deno.env.get('CLOUDFLARE_API_TOKEN');
    if (!account || !token) return reply({
      error: 'Add CLOUDFLARE_ACCOUNT_ID and CLOUDFLARE_API_TOKEN to Supabase Edge Function secrets.',
      code: 'missing_cloudflare_credentials',
    }, 503);

    const body = await req.json();
    const image = body?.imageBase64;
    const mime = String(body?.mimeType ?? 'image/jpeg').split(';')[0].trim().toLowerCase();
    if (typeof image !== 'string' || !image.trim()) return reply({ error: 'Image data is missing.', code: 'missing_image' }, 400);
    if (!['image/jpeg', 'image/png', 'image/webp'].includes(mime)) return reply({ error: 'Use JPG, PNG or WEBP.', code: 'unsupported_image_type' }, 415);
    if (image.length > 12000000) return reply({ error: 'Photo is too large. Choose a smaller image.', code: 'image_too_large' }, 413);

    const question = 'Identify all clearly visible edible ingredients in this photo, including vegetables, fruit, meat, seafood, eggs, dairy, rice, grains, noodles, flour, herbs, spices and sauces. Ignore utensils, plates, hands and appliances. Do not guess unclear objects. Return ONLY JSON: {"ingredients":["Carrot","Egg"],"confidence":0.95}. Use common singular English food names. If no food is visible return {"ingredients":[],"confidence":0}.';
    const controller = new AbortController();
    const timer = setTimeout(() => controller.abort(), 25000);
    let response: Response;
    try {
      response = await fetch('https://api.cloudflare.com/client/v4/accounts/' + account + '/ai/run/' + MODEL, {
        method: 'POST',
        headers: { 'Authorization': 'Bearer ' + token, 'Content-Type': 'application/json' },
        signal: controller.signal,
        body: JSON.stringify({
          task: 'query',
          image: 'data:' + mime + ';base64,' + image,
          question,
          reasoning: false,
          temperature: 0.1,
          max_tokens: 512,
        }),
      });
    } finally { clearTimeout(timer); }

    if (!response.ok) {
      const detail = (await response.text()).slice(0, 1000);
      console.error('[recognize-ingredients] Cloudflare AI', response.status, detail);
      const limited = response.status === 429;
      return reply({
        error: limited ? 'The free AI allowance is exhausted. Try again after the daily reset.' : 'The vision provider rejected the image.',
        code: limited ? 'provider_quota_exceeded' : 'provider_error',
        retryable: limited || response.status >= 500,
        providerStatus: response.status,
        providerDetail: detail,
      }, limited ? 503 : 502);
    }

    const envelope = await response.json();
    const answer = envelope?.result?.answer ?? envelope?.answer;
    if (typeof answer !== 'string' || !answer.trim()) return reply({ error: 'The AI could not identify food. Try a clearer photo.', code: 'empty_model_response' }, 502);
    const parsed = parseObject(answer);
    const raw = Array.isArray(parsed.ingredients) ? parsed.ingredients : [];
    const ingredients = [...new Set(raw.filter((x: unknown): x is string => typeof x === 'string').map((x: string) => x.trim()).filter(Boolean))].slice(0, 20);
    return reply({
      ingredients,
      confidence: Math.max(0, Math.min(1, Number(parsed.confidence ?? 0))),
      ...(ingredients.length ? {} : { reason: 'no_food_detected' }),
      provider: 'cloudflare-workers-ai',
      model: MODEL,
    });
  } catch (error) {
    const message = error instanceof Error ? error.message : String(error);
    console.error('[recognize-ingredients] failed:', message);
    if (error instanceof DOMException && error.name === 'AbortError') return reply({ error: 'Recognition timed out. Please try again.', code: 'provider_timeout', retryable: true }, 504);
    return reply({ error: 'The recognition request could not be processed.', code: 'invalid_recognition_request', detail: message.slice(0, 300) }, 400);
  }
});
