import 'jsr:@supabase/functions-js/edge-runtime.d.ts';

const corsHeaders = {
  'Access-Control-Allow-Origin': '*',
  'Access-Control-Allow-Headers': 'authorization, x-client-info, apikey, content-type',
  'Access-Control-Allow-Methods': 'POST, OPTIONS',
  'Access-Control-Max-Age': '86400',
  'Vary': 'Origin',
};

const jsonHeaders = {
  ...corsHeaders,
  'Content-Type': 'application/json',
  'Cache-Control': 'no-store',
};

function jsonResponse(
  body: Record<string, unknown>,
  status = 200,
): Response {
  return new Response(JSON.stringify(body), {
    status,
    headers: jsonHeaders,
  });
}

function extractJson(text: string): Record<string, unknown> {
  const cleaned = text.trim();
  try {
    return JSON.parse(cleaned);
  } catch {
    const start = cleaned.indexOf('{');
    const end = cleaned.lastIndexOf('}');
    if (start >= 0 && end > start) {
      return JSON.parse(cleaned.slice(start, end + 1));
    }
    throw new Error('The recognition model returned invalid JSON.');
  }
}

Deno.serve(async (request) => {
  if (request.method === 'OPTIONS') {
    return new Response('ok', { status: 200, headers: corsHeaders });
  }

  if (request.method !== 'POST') {
    return jsonResponse({ error: 'Method not allowed' }, 405);
  }

  try {
    const apiKey = Deno.env.get('GEMINI_API_KEY');
    if (!apiKey) {
      console.error('GEMINI_API_KEY is not configured.');
      return jsonResponse({
        error: 'Recognition is not configured. Add GEMINI_API_KEY to Edge Function secrets.',
        code: 'missing_api_key',
      }, 503);
    }

    const payload = await request.json();
    const imageBase64 = payload?.imageBase64;
    const mimeType = String(payload?.mimeType ?? 'image/jpeg')
      .split(';')[0]
      .trim()
      .toLowerCase();

    if (typeof imageBase64 !== 'string' || imageBase64.trim().length === 0) {
      return jsonResponse({
        error: 'Image data is missing.',
        code: 'missing_image',
      }, 400);
    }

    if (!['image/jpeg', 'image/png', 'image/webp'].includes(mimeType)) {
      return jsonResponse({
        error: 'Unsupported image format. Please use JPG, PNG, or WEBP.',
        code: 'unsupported_image_type',
      }, 415);
    }

    if (imageBase64.length > 12_000_000) {
      return jsonResponse({
        error: 'This photo is too large. Please choose a smaller image.',
        code: 'image_too_large',
      }, 413);
    }

    const prompt = [
      'You are a careful grocery and food ingredient recognition system.',
      'Inspect the entire image and identify every visible edible food item or cooking ingredient.',
      'Recognise raw produce, fruit, vegetables, meat, seafood, eggs, dairy, grains, rice, noodles, flour, spices, herbs, sauces and packaged groceries when the food itself is visible.',
      'Food may be whole, sliced, chopped, cooked, inside a bowl, on a plate, or partly inside transparent packaging.',
      'Do not reject an image merely because it is a kitchen scene, has a busy background, or contains more than one item.',
      'Ignore non-food objects such as plates, utensils, hands, appliances, labels and logos.',
      'Do not guess objects that are not visibly supported. If an item is partly obscured, include it only when its food identity is reasonably clear.',
      'Return common singular English ingredient names, not descriptions or recipes.',
      'Return only strict JSON with this exact shape: {"ingredients":["Carrot","Egg"],"confidence":0.95}.',
      'If no edible food is visible, return {"ingredients":[],"confidence":0}.',
    ].join(' ');

    const geminiResponse = await fetch(
      `https://generativelanguage.googleapis.com/v1beta/models/gemini-2.5-flash-lite:generateContent?key=${apiKey}`,
      {
        method: 'POST',
        headers: jsonHeaders,
        signal: AbortSignal.timeout(25_000),
        body: JSON.stringify({
          contents: [{
            role: 'user',
            parts: [
              { text: prompt },
              { inline_data: { mime_type: mimeType, data: imageBase64 } },
            ],
          }],
          generationConfig: {
            responseMimeType: 'application/json',
            temperature: 0.1,
            maxOutputTokens: 512,
          },
        }),
      },
    );

    if (!geminiResponse.ok) {
      const providerBody = await geminiResponse.text();
      console.error(
        'Gemini recognition request failed:',
        geminiResponse.status,
        providerBody,
      );
      return jsonResponse({
        error: geminiResponse.status === 429
          ? 'The AI service is temporarily busy. Please try again shortly.'
          : 'The AI image recognition provider rejected the request. Check the Edge Function logs.',
        code: geminiResponse.status === 429
          ? 'provider_rate_limited'
          : 'provider_error',
      }, geminiResponse.status === 429 ? 503 : 502);
    }

    const result = await geminiResponse.json();
    const candidate = result?.candidates?.[0];
    const parts = candidate?.content?.parts;
    const responseText = Array.isArray(parts)
      ? parts
          .map((part: Record<string, unknown>) =>
            typeof part.text === 'string' ? part.text : '')
          .join('\n')
          .trim()
      : '';

    if (!responseText) {
      console.error('Gemini returned no text candidate:', JSON.stringify({
        finishReason: candidate?.finishReason,
        promptFeedback: result?.promptFeedback,
      }));
      return jsonResponse({
        error: 'The AI could not process this image. Try another photo.',
        code: 'empty_model_response',
      }, 502);
    }

    const parsed = extractJson(responseText);
    const rawIngredients = Array.isArray(parsed.ingredients)
      ? parsed.ingredients
      : [];

    const ingredients = [...new Set(
      rawIngredients
        .filter((value: unknown) => typeof value === 'string')
        .map((value: string) => value.trim())
        .filter(Boolean),
    )].slice(0, 20);

    return jsonResponse({
      ingredients,
      confidence: Number(parsed.confidence ?? 0),
      ...(ingredients.length === 0 ? { reason: 'no_food_detected' } : {}),
    });
  } catch (error) {
    console.error('recognize-ingredients failed:', error);
    if (error instanceof DOMException && error.name === 'TimeoutError') {
      return jsonResponse({
        error: 'Image recognition took too long. Please try again.',
        code: 'provider_timeout',
      }, 504);
    }
    return jsonResponse({
      error: 'The recognition request could not be processed. Please try again.',
      code: 'invalid_recognition_request',
    }, 400);
  }
});