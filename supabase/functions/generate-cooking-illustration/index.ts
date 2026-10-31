import 'jsr:@supabase/functions-js/edge-runtime.d.ts';

const headers = { 'Content-Type': 'application/json' };
const MAX_PROMPT_LENGTH = 7000;

Deno.serve(async (request) => {
  if (request.method !== 'POST') {
    return new Response(JSON.stringify({ error: 'Method not allowed' }), {
      status: 405,
      headers,
    });
  }

  try {
    const apiKey = Deno.env.get('GEMINI_API_KEY');
    if (!apiKey) {
      return new Response(JSON.stringify({ error: 'AI illustration is not configured' }), {
        status: 503,
        headers,
      });
    }

    const body = await request.json();
    const recipeTitle = typeof body.recipeTitle === 'string'
      ? body.recipeTitle.slice(0, 180)
      : 'Recipe';
    const instruction = typeof body.instruction === 'string'
      ? body.instruction.slice(0, 900)
      : '';
    const method = typeof body.method === 'string' ? body.method.slice(0, 100) : '';
    const stage = typeof body.stage === 'string' ? body.stage.slice(0, 100) : '';
    const foodState = typeof body.foodState === 'string' ? body.foodState.slice(0, 120) : '';
    const visualDirection = typeof body.visualDirection === 'string'
      ? body.visualDirection.slice(0, MAX_PROMPT_LENGTH)
      : '';

    if (!instruction || !visualDirection) {
      return new Response(JSON.stringify({ error: 'A recipe step and visual direction are required' }), {
        status: 400,
        headers,
      });
    }

    const prompt = [
      'Create one polished instructional cooking illustration for a mobile cooking guide.',
      'This is a single scene, not a collage, storyboard, infographic, photo, or UI screenshot.',
      `Recipe: ${recipeTitle}.`,
      `Recipe cooking method: ${method}.`,
      `Step stage: ${stage}. Expected food state: ${foodState}.`,
      `Exact instruction: ${instruction}.`,
      'The instruction and visual direction are authoritative. Show only the named ingredients, the correct utensil, and the exact physical action. Make hand position, utensil contact, ingredient shape, and food transformation unmistakable.',
      'Do not substitute generic food icons, invent garnish, add unrelated objects, add lettering, labels, numbers, watermarks, borders, panels, or UI controls.',
      'Visual style: Japanese light-retro picture-book illustration, hand-drawn bold imperfect black outlines, warm softly saturated colours, subtle paper grain, flat shadow blocks, clean white background, clear 3/4 bird-eye view, centered action, generous white space.',
      visualDirection,
    ].join('\n');

    const response = await fetch(
      `https://generativelanguage.googleapis.com/v1beta/models/gemini-2.5-flash-image:generateContent?key=${apiKey}`,
      {
        method: 'POST',
        headers,
        body: JSON.stringify({
          contents: [{ parts: [{ text: prompt }] }],
          generationConfig: {
            responseModalities: ['TEXT', 'IMAGE'],
          },
        }),
      },
    );

    if (!response.ok) {
      const detail = await response.text();
      console.error('Gemini image generation failed:', response.status, detail.slice(0, 500));
      return new Response(JSON.stringify({ error: 'Image generation provider failed' }), {
        status: 502,
        headers,
      });
    }

    const result = await response.json();
    const parts = result?.candidates?.[0]?.content?.parts ?? [];
    const imagePart = parts.find((part: Record<string, unknown>) =>
      part.inlineData && typeof part.inlineData.data === 'string'
    );
    const imageBase64 = imagePart?.inlineData?.data;
    const mimeType = imagePart?.inlineData?.mimeType ?? 'image/png';

    if (typeof imageBase64 !== 'string' || imageBase64.length === 0) {
      return new Response(JSON.stringify({ error: 'The image provider returned no illustration' }), {
        status: 502,
        headers,
      });
    }

    return new Response(JSON.stringify({ imageBase64, mimeType }), { headers });
  } catch (error) {
    console.error('generate-cooking-illustration failed:', error);
    return new Response(JSON.stringify({ error: 'Invalid illustration request' }), {
      status: 400,
      headers,
    });
  }
});
