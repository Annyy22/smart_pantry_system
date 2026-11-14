import 'jsr:@supabase/functions-js/edge-runtime.d.ts';

const cors = {
  'Content-Type': 'application/json',
  'Access-Control-Allow-Origin': '*',
  'Access-Control-Allow-Headers': 'authorization, x-client-info, apikey, content-type',
  'Access-Control-Allow-Methods': 'POST, OPTIONS',
  'Access-Control-Max-Age': '86400',
  'Vary': 'Origin',
};
const MAX_STEP_LENGTH = 900;
const MAX_INGREDIENTS = 30;

type IngredientInput = {
  name: string;
  quantity?: number;
  unit?: string;
  preparation?: string;
};

function reply(body: Record<string, unknown>, status = 200) {
  return new Response(JSON.stringify(body), { status, headers: cors });
}
function cleanText(value: unknown, max = 240): string {
  return typeof value === 'string' ? value.trim().slice(0, max) : '';
}
function cleanList(value: unknown, max = 8): string[] {
  if (!Array.isArray(value)) return [];
  return value.filter((item): item is string => typeof item === 'string')
    .map((item) => item.trim().slice(0, 180)).filter(Boolean).slice(0, max);
}
function parseJson(raw: string): Record<string, unknown> {
  const text = raw.trim().replace(/^\`\`\`(?:json)?/i, '').replace(/\`\`\`$/, '').trim();
  const first = text.indexOf('{');
  const last = text.lastIndexOf('}');
  if (first < 0 || last <= first) throw new Error('Gemini returned invalid scene JSON');
  return JSON.parse(text.slice(first, last + 1));
}
function normalise(value: string): string {
  return value.toLowerCase().replace(/[^a-z0-9]+/g, ' ').trim();
}

function localScene(input: {
  instruction: string; howTo: string; method: string; stage: string; foodState: string;
  visualDirection: string; tools: string[]; ingredients: IngredientInput[];
}) {
  const ingredients = input.ingredients.map((item) => ({
    name: item.name,
    state: item.preparation || input.foodState || 'prepared for this step',
    ...(typeof item.quantity === 'number'
      ? { quantity: [String(item.quantity), item.unit || ''].filter(Boolean).join(' ') }
      : {}),
  }));
  const text = input.instruction.toLowerCase();
  const action = /wash|rinse|drain/.test(text) ? 'WASHING / RINSING'
    : /chop|dice|mince|slice|cut/.test(text) ? 'CUTTING / CHOPPING'
    : /pound|crush|grind/.test(text) ? 'POUNDING'
    : /beat|whisk|mix|stir/.test(text) ? 'MIXING'
    : /pour|drizzle/.test(text) ? 'POURING'
    : /steam/.test(text) ? 'STEAMING'
    : /boil|simmer/.test(text) ? 'BOILING / SIMMERING'
    : /bake|roast/.test(text) ? 'BAKING / ROASTING'
    : /fry|saute|sauté|stir fry|sear/.test(text) ? 'STIR-FRYING / PAN-FRYING'
    : /season|sprinkle|add salt|add pepper/.test(text) ? 'SEASONING'
    : /serve|plate/.test(text) ? 'PLATING'
    : input.stage || 'PREPARATION';
  return {
    action,
    how_to: input.howTo || input.instruction,
    utensils: input.tools,
    ingredients,
    cooking_method: input.method || 'As specified by the recipe',
    heat_level: /high heat/.test(text) ? 'High heat' : /low heat|gentle/.test(text) ? 'Low / gentle heat' : 'Not specified',
    environment: ['clean kitchen work surface', 'correct cooking vessel visible'],
    camera_angle: 'three-quarter bird-eye close-up',
    starting_state: ingredients.map((item) => item.name + ' before the action').join('; ') || 'Ingredients ready for this step',
    motion: [input.instruction],
    ending_state: input.foodState || 'The ingredient reaches the state described in the instruction',
    completion_cue: 'The food should visibly match the result described in this recipe step.',
    motion_anchor: { x: 0.5, y: 0.51 },
    visual_prompt: input.visualDirection,
  };
}

Deno.serve(async (request) => {
  if (request.method === 'OPTIONS') return new Response(null, { status: 204, headers: cors });
  if (request.method !== 'POST') return reply({ error: 'Method not allowed' }, 405);

  const startedAt = Date.now();
  try {
    let body: Record<string, unknown>;
    try {
      body = await request.json();
    } catch {
      return reply({ error: 'Request body must be valid JSON.' }, 400);
    }

    const recipeTitle = cleanText(body.recipeTitle, 180) || 'Recipe';
    const instruction = cleanText(body.instruction, MAX_STEP_LENGTH);
    const method = cleanText(body.method, 100);
    const stage = cleanText(body.stage, 100);
    const foodState = cleanText(body.foodState, 160);
    const visualDirection = cleanText(body.visualDirection, 5000);
    const howTo = cleanText(body.howTo, 1200);
    const tools = cleanList(body.tools, 8);
    const ingredients: IngredientInput[] = Array.isArray(body.ingredients)
      ? body.ingredients.filter((item): item is Record<string, unknown> => !!item && typeof item === 'object')
        .slice(0, MAX_INGREDIENTS)
        .map((item) => ({
          name: cleanText(item.name, 100),
          quantity: typeof item.quantity === 'number' && Number.isFinite(item.quantity) ? item.quantity : undefined,
          unit: cleanText(item.unit, 40),
          preparation: cleanText(item.preparation, 120),
        }))
        .filter((item) => item.name.length > 0)
      : [];

    if (!instruction) return reply({ error: 'A recipe instruction is required.' }, 400);

    const baseInput = { instruction, howTo, method, stage, foodState, visualDirection, tools, ingredients };
    const fallback = localScene(baseInput);
    const apiKey = Deno.env.get('GEMINI_API_KEY');
    if (!apiKey) {
      return reply({
        sceneSpecification: fallback,
        provider: 'local-rule-fallback',
        illustrationRenderer: 'flutter-custom-painter',
        aiUnavailable: true,
        reason: 'GEMINI_API_KEY is not configured; local recipe rules are being used.',
      });
    }

    const model = Deno.env.get('GEMINI_TEXT_MODEL') || 'gemini-3.5-flash';
    const prompt = [
      'You are the Cooking Intelligence and Visual Director for a beginner cooking tutorial.',
      'Analyse this exact recipe step, not a generic cooking template.',
      'Return every explanatory text field in English, even when the supplied recipe title or instruction is in Chinese. Preserve the cooking meaning; do not echo Chinese source text.',
      'Return one JSON object only with fields: action, how_to, utensils, ingredients, cooking_method, heat_level, environment, camera_angle, starting_state, motion, ending_state, completion_cue, motion_anchor, visual_prompt.',
      'Use only ingredient names supplied in the recipe ingredient list. Do not invent ingredients, garnish, tools, temperatures, or timings.',
      'The action must be one clear physical action the learner can see. State exact hand/utensil contact and how the ingredient changes. how_to must be a short beginner-friendly explanation of only this step. Preserve the recipe facts; never invent quantities, timings, temperatures, or ingredients that are not supplied.',
      'For each ingredient return {name,state,quantity}. State must describe its visible physical form before or after this exact action.',
      'motion_anchor x and y must be normalized numbers between 0 and 1.',
      'visual_prompt must describe a single concrete scene: actual cookware, actual ingredient shapes, visible hands, action direction, contact point, food state, and a three-quarter bird-eye camera.',
      'STYLE MUST MATCH EVERY OTHER RECIPE STEP: hand-drawn wax-crayon and coloured-pencil cookbook illustration on warm cream paper, visible crayon grain and pencil hatching, imperfect dark charcoal outlines, softly saturated tomato red, egg yellow, leafy green and warm browns.',
      'Use this exact illustration medium for cookware, ingredients, hands, utensils and finished food. Keep the correct cookware for the cooking method; do not force a wok into soup, baking or serving scenes.',
      'Never use photorealism, glossy 3D, smooth vector icons, anime style, or text/captions inside the illustration.',
      'Avoid abstract shapes, vague blobs, generic icons, extra objects, labels, and text inside the illustration.',
      'Recipe: ' + recipeTitle,
      'Step: ' + (Number.isInteger(body.stepIndex) ? Number(body.stepIndex) + 1 : 1) + '/' + (Number.isInteger(body.stepCount) ? Number(body.stepCount) : 1),
      'Method: ' + method,
      'Stage: ' + stage,
      'Instruction: ' + instruction,
      'Current safe teaching explanation: ' + howTo,
      'Ingredients allowed: ' + JSON.stringify(ingredients),
      'Tools allowed: ' + JSON.stringify(tools),
      'Visual direction: ' + visualDirection,
      'Previous step: ' + cleanText(body.previousStep, MAX_STEP_LENGTH),
      'Next step: ' + cleanText(body.nextStep, MAX_STEP_LENGTH),
      'Return valid JSON, no markdown fences.',
    ].join('\n');

    const controller = new AbortController();
    const timer = setTimeout(() => controller.abort(), 18_000);
    let response: Response;
    try {
      response = await fetch(
        'https://generativelanguage.googleapis.com/v1beta/models/' +
          encodeURIComponent(model) + ':generateContent?key=' + encodeURIComponent(apiKey),
        {
          method: 'POST',
          headers: { 'Content-Type': 'application/json' },
          signal: controller.signal,
          body: JSON.stringify({
            contents: [{ role: 'user', parts: [{ text: prompt }] }],
            generationConfig: {
              temperature: 0.15,
              responseMimeType: 'application/json',
              maxOutputTokens: 1100,
            },
          }),
        },
      );
    } finally {
      clearTimeout(timer);
    }

    if (!response.ok) {
      const detail = (await response.text()).slice(0, 900);
      console.error('[generate-cooking-illustration] Gemini HTTP', response.status, detail);
      return reply({
        sceneSpecification: fallback,
        provider: 'local-rule-fallback',
        illustrationRenderer: 'flutter-custom-painter',
        aiUnavailable: true,
        reason: response.status === 429 ? 'Gemini quota reached; local scene rules used.' : 'Gemini scene analysis failed; local scene rules used.',
        providerStatus: response.status,
      });
    }

    const envelope = await response.json();
    const parts = envelope?.candidates?.[0]?.content?.parts;
    const answer = Array.isArray(parts)
      ? parts.map((part: Record<string, unknown>) => typeof part.text === 'string' ? part.text : '').join('\n').trim()
      : '';
    if (!answer) {
      return reply({
        sceneSpecification: fallback,
        provider: 'local-rule-fallback',
        illustrationRenderer: 'flutter-custom-painter',
        aiUnavailable: true,
        reason: 'Gemini returned an empty scene; local scene rules used.',
      });
    }

    const raw = parseJson(answer);
    const rawIngredients = Array.isArray(raw.ingredients) ? raw.ingredients : [];
    const stateByName = new Map<string, string>();
    for (const item of rawIngredients) {
      if (!item || typeof item !== 'object') continue;
      const candidate = item as Record<string, unknown>;
      const name = cleanText(candidate.name, 100);
      if (name) stateByName.set(normalise(name), cleanText(candidate.state, 160));
    }
    const safeIngredients = ingredients.map((item) => ({
      name: item.name,
      state: stateByName.get(normalise(item.name)) || item.preparation || foodState || 'prepared for this step',
      ...(typeof item.quantity === 'number'
        ? { quantity: [String(item.quantity), item.unit || ''].filter(Boolean).join(' ') }
        : {}),
    }));
    const anchor = raw.motion_anchor && typeof raw.motion_anchor === 'object'
      ? raw.motion_anchor as Record<string, unknown>
      : {};
    const numberOr = (value: unknown, defaultValue: number) =>
      typeof value === 'number' && Number.isFinite(value) ? Math.max(0, Math.min(1, value)) : defaultValue;

    const sceneSpecification = {
      action: cleanText(raw.action, 180) || fallback.action,
      how_to: cleanText(raw.how_to, 900) || howTo || instruction,
      utensils: tools,
      ingredients: safeIngredients,
      cooking_method: cleanText(raw.cooking_method, 100) || method,
      heat_level: cleanText(raw.heat_level, 60) || fallback.heat_level,
      environment: cleanList(raw.environment, 6).length ? cleanList(raw.environment, 6) : fallback.environment,
      camera_angle: cleanText(raw.camera_angle, 120) || fallback.camera_angle,
      starting_state: cleanText(raw.starting_state, 300) || fallback.starting_state,
      motion: cleanList(raw.motion, 6).length ? cleanList(raw.motion, 6) : fallback.motion,
      ending_state: cleanText(raw.ending_state, 300) || fallback.ending_state,
      completion_cue: cleanText(raw.completion_cue, 260) || fallback.completion_cue,
      motion_anchor: {
        x: numberOr(anchor.x, 0.5),
        y: numberOr(anchor.y, 0.51),
      },
      visual_prompt: cleanText(raw.visual_prompt, 1600) || visualDirection,
    };

    console.log('[generate-cooking-illustration] scene ready', {
      elapsedMs: Date.now() - startedAt,
      recipeTitle,
      model,
    });
    return reply({
      sceneSpecification,
      provider: 'google-gemini',
      model,
      illustrationRenderer: 'flutter-custom-painter',
      aiUnavailable: false,
    });
  } catch (error) {
    const message = error instanceof Error ? error.message : String(error);
    console.error('[generate-cooking-illustration] failed:', message);
    return reply({
      error: 'Cooking scene analysis failed; the app should use its local CustomPainter scene.',
      code: error instanceof DOMException && error.name === 'AbortError' ? 'GEMINI_TIMEOUT' : 'SCENE_ANALYSIS_FAILED',
      retryable: true,
      detail: message.slice(0, 300),
    }, 502);
  }
});
