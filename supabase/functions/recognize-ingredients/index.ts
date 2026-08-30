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
    const apiKey = Deno.env.get('GEMINI_API_KEY') || 'AQ.Ab8RN6ISnYba20vfBXFj7EUy-bUyD2eZ1XfI1p_peYFWJH4AlA';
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
      'Identify only edible pantry ingredients visible in this image.',
      'Return strict JSON in this form: {"ingredients":["Carrot"],"confidence":0.95}.',
      'Use common singular English ingredient names. Do not include explanations.',
    ].join(' ');

    const geminiResponse = await fetch(
      `https://generativelanguage.googleapis.com/v1beta/models/gemini-1.5-flash:generateContent?key=${apiKey}`,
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
          generationConfig: { responseMimeType: 'application/json', temperature: 0.1 },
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
      ? parsed.ingredients.filter((value: unknown) => typeof value === 'string').slice(0, 10)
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
