import 'jsr:@supabase/functions-js/edge-runtime.d.ts';

const jsonHeaders = { 'Content-Type': 'application/json' };

Deno.serve(async (request) => {
  if (request.method !== 'POST') {
    return new Response(JSON.stringify({ error: 'Method not allowed' }), {
      status: 405,
      headers: jsonHeaders,
    });
  }

  try {
    const apiKey = Deno.env.get('GEMINI_API_KEY');
    if (!apiKey) {
      return new Response(JSON.stringify({ error: 'Recognition is not configured' }), {
        status: 503,
        headers: jsonHeaders,
      });
    }

    const { imageBase64, mimeType = 'image/jpeg' } = await request.json();
    if (typeof imageBase64 !== 'string' || imageBase64.length === 0) {
      return new Response(JSON.stringify({ error: 'Image is required' }), {
        status: 400,
        headers: jsonHeaders,
      });
    }

    const prompt = [
      'Identify every clearly visible edible pantry or grocery ingredient in this image.',
      'Ignore cookware, packaging text, logos, people, and non-food objects.',
      'Return strict JSON in this form: {"ingredients":["Carrot","Egg"],"confidence":0.95}.',
      'Use common singular English ingredient names. Do not include explanations.',
      'Only include an ingredient when there is reasonable visual evidence. If uncertain, leave it out.',
    ].join(' ');

    const geminiResponse = await fetch(
      `https://generativelanguage.googleapis.com/v1beta/models/gemini-2.5-flash:generateContent?key=${apiKey}`,
      {
        method: 'POST',
        headers: jsonHeaders,
        body: JSON.stringify({
          contents: [{
            parts: [
              { text: prompt },
              { inline_data: { mime_type: mimeType, data: imageBase64 } },
            ],
          }],
          generationConfig: {
            responseMimeType: 'application/json',
            temperature: 0.1,
          },
        }),
      },
    );

    if (!geminiResponse.ok) {
      return new Response(JSON.stringify({ error: 'Recognition provider failed' }), {
        status: 502,
        headers: jsonHeaders,
      });
    }

    const result = await geminiResponse.json();
    const text = result?.candidates?.[0]?.content?.parts?.[0]?.text;
    const parsed = JSON.parse(text ?? '{"ingredients":[]}');
    const ingredients = Array.isArray(parsed.ingredients)
      ? [...new Set(
          parsed.ingredients
            .filter((value: unknown) => typeof value === 'string')
            .map((value: string) => value.trim())
            .filter(Boolean),
        )].slice(0, 10)
      : [];

    return new Response(JSON.stringify({
      ingredients,
      confidence: Number(parsed.confidence ?? 0),
    }), { headers: jsonHeaders });
  } catch {
    return new Response(JSON.stringify({ error: 'Invalid recognition request' }), {
      status: 400,
      headers: jsonHeaders,
    });
  }
});
