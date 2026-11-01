import 'jsr:@supabase/functions-js/edge-runtime.d.ts';

const headers = {
  'Content-Type': 'application/json',
  // Flutter Web sends a browser preflight before the authenticated POST.
  // The previous function returned 405 for OPTIONS, so the POST never ran.
  'Access-Control-Allow-Origin': '*',
  'Access-Control-Allow-Headers': 'authorization, x-client-info, apikey, content-type',
  'Access-Control-Allow-Methods': 'POST, OPTIONS',
  'Access-Control-Max-Age': '86400',
  'Vary': 'Origin',
};
const MAX_PROMPT_LENGTH = 7000;
const MAX_STEP_LENGTH = 900;
const MAX_INGREDIENTS = 40;
const GEMINI_REQUEST_TIMEOUT_MS = 55_000;

async function callGemini(stage: string, url: string, init: RequestInit): Promise<Response> {
  const startedAt = Date.now();
  console.log(`[cooking-guide] ${stage}: started`);
  try {
    const response = await fetch(url, { ...init, signal: AbortSignal.timeout(GEMINI_REQUEST_TIMEOUT_MS) });
    console.log(`[cooking-guide] ${stage}: HTTP ${response.status} in ${Date.now() - startedAt}ms`);
    return response;
  } catch (error) {
    const reason = error instanceof Error ? error.message : String(error);
    console.error(`[cooking-guide] ${stage}: failed after ${Date.now() - startedAt}ms: ${reason}`);
    throw new Error(`${stage} request failed: ${reason}`);
  }
}

type IngredientInput = {
  name: string;
  quantity?: number;
  unit?: string;
  preparation?: string;
};

type SceneSpecification = {
  action: string;
  utensils: string[];
  ingredients: Array<{ name: string; state: string; quantity?: string }>;
  cooking_method: string;
  heat_level: string;
  environment: string[];
  camera_angle: string;
  starting_state: string;
  motion: string[];
  ending_state: string;
  completion_cue: string;
  motion_anchor: { x: number; y: number };
  visual_prompt: string;
};

function text(value: unknown, max = 240): string {
  return typeof value === 'string' ? value.trim().slice(0, max) : '';
}

function stringList(value: unknown, maxItems = 8): string[] {
  if (!Array.isArray(value)) return [];
  return value
    .filter((item): item is string => typeof item === 'string')
    .map((item) => item.trim().slice(0, 240))
    .filter(Boolean)
    .slice(0, maxItems);
}

function parseJsonObject(raw: string): Record<string, unknown> {
  const cleaned = raw.trim()
    .replace(/^\`\`\`(?:json)?/i, '')
    .replace(/\`\`\`$/, '')
    .trim();
  const first = cleaned.indexOf('{');
  const last = cleaned.lastIndexOf('}');
  if (first < 0 || last <= first) throw new Error('Scene planner returned invalid JSON');
  return JSON.parse(cleaned.slice(first, last + 1));
}

function normaliseName(value: string): string {
  return value.toLowerCase().replace(/[^a-z0-9]+/g, ' ').trim();
}

function buildScene(raw: Record<string, unknown>, allowedIngredients: IngredientInput[], instruction: string): SceneSpecification {
  const stepText = normaliseName(instruction);
  const rawIngredients = Array.isArray(raw.ingredients) ? raw.ingredients : [];
  const ingredients = rawIngredients
    .filter((item): item is Record<string, unknown> => !!item && typeof item === 'object')
    .map((item) => {
      const name = text(item.name, 100);
      const normalized = normaliseName(name);
      if (!name || !normalized) return null;

      // The model may describe a physical state in the name ("whole dried
      // kelp sheet"). Match that back to the canonical recipe ingredient
      // ("kelp") so the state and ingredient identity stay separate.
      const recipeMatch = allowedIngredients.find((ingredient) => {
        const allowedName = normaliseName(ingredient.name);
        return normalized === allowedName ||
          normalized.includes(allowedName) ||
          allowedName.includes(normalized);
      });
      const tokens = normalized.split(' ').filter((token) => token.length > 2);
      const explicitlyInStep = stepText.includes(normalized) ||
        tokens.some((token) => stepText.includes(token));
      if (!recipeMatch && !explicitlyInStep) return null;

      const canonicalName = recipeMatch?.name ?? name;
      const knownQuantity = recipeMatch && typeof recipeMatch.quantity === 'number'
        ? [String(recipeMatch.quantity), recipeMatch.unit || ''].filter(Boolean).join(' ')
        : undefined;
      return {
        name: canonicalName,
        state: text(item.state, 160) || 'as described in the recipe step',
        ...(knownQuantity ? { quantity: knownQuantity } : {}),
      };
    })
    .filter((item): item is { name: string; state: string; quantity?: string } => item !== null)
    .slice(0, MAX_INGREDIENTS);

  // Preserve every ingredient assigned by the deterministic Flutter Step Plan,
  // even if Gemini omits one while describing the scene. QA must inspect all of them.
  for (const required of allowedIngredients) {
    if (!ingredients.some((item) =>
      normaliseName(item.name) === normaliseName(required.name)
    )) {
      ingredients.push({
        name: required.name,
        state: required.preparation || 'as described in the exact recipe step',
        ...(typeof required.quantity === 'number'
          ? { quantity: [String(required.quantity), required.unit || ''].filter(Boolean).join(' ') }
          : {}),
      });
    }
  }

  const rawAnchor = raw.motion_anchor && typeof raw.motion_anchor === 'object'
    ? raw.motion_anchor as Record<string, unknown>
    : {};
  const anchorNumber = (value: unknown, fallback: number, min: number, max: number) =>
    typeof value === 'number' && Number.isFinite(value)
      ? Math.max(min, Math.min(max, value))
      : fallback;

  return {
    action: text(raw.action, 180) || instruction,
    utensils: stringList(raw.utensils, 8),
    ingredients,
    cooking_method: text(raw.cooking_method, 100) || 'as specified by the instruction',
    heat_level: text(raw.heat_level, 60) || 'not specified',
    environment: stringList(raw.environment, 8),
    camera_angle: text(raw.camera_angle, 120) || 'close-up three-quarter cooking view',
    starting_state: text(raw.starting_state, 300) || 'Show the ingredients and utensil immediately before the stated action.',
    motion: stringList(raw.motion, 8),
    ending_state: text(raw.ending_state, 300) || 'Show only the result explicitly described by this step.',
    completion_cue: text(raw.completion_cue, 240),
    motion_anchor: {
      x: anchorNumber(rawAnchor.x, 0.5, 0.15, 0.85),
      y: anchorNumber(rawAnchor.y, 0.51, 0.2, 0.82),
    },
    visual_prompt: text(raw.visual_prompt, MAX_PROMPT_LENGTH),
  };
}

function buildImagePrompt(input: {
  recipeTitle: string;
  instruction: string;
  method: string;
  stepIndex: number;
  stepCount: number;
  scene: SceneSpecification;
  visualDirection: string;
  stage: string;
  foodState: string;
}): string {
  const scene = input.scene;
  const ingredientText = scene.ingredients.length
    ? scene.ingredients.map((item) => `- ${item.name}: ${item.state}${item.quantity ? ` (${item.quantity})` : ''}`).join('\n')
    : 'Only show ingredients explicitly named in the exact step; do not invent food items.';
  return [
    'Create ONE clear instructional cooking illustration for a mobile cooking guide.',
    'The image must teach a beginner what to physically do at a glance.',
    'Create one coherent overhead cooking workspace. When the exact instruction contains multiple distinct actions, show each action clearly in its own physical vessel within that same workspace; this is not a decorative collage.',
    `Recipe: ${input.recipeTitle}.`,
    `Step: ${input.stepIndex + 1} of ${input.stepCount}.`,
    `Whole-recipe cooking method: ${input.method || 'follow the exact step'}.`,
    `Recipe stage: ${input.stage || 'not specified'}.`,
    `Expected food state: ${input.foodState || 'only what the instruction states'}.`,
    `Exact instruction: ${input.instruction}`,
    `Main physical action: ${scene.action}`,
    `Specific utensils: ${scene.utensils.join(', ') || 'only the utensil required by the exact action'}`,
    `Ingredients and physical states:\n${ingredientText}`,
    `Cooking method: ${scene.cooking_method}. Heat: ${scene.heat_level}.`,
    `Environment: ${scene.environment.join('; ')}`,
    `Starting state: ${scene.starting_state}`,
    `Visible action: ${scene.motion.join('; ')}`,
    `Animation focal point (normalized x,y from top-left): ${scene.motion_anchor.x.toFixed(2)}, ${scene.motion_anchor.y.toFixed(2)}.`,
    `Ending state: ${scene.ending_state}`,
    `Camera: ${scene.camera_angle}`,
    scene.visual_prompt,
    input.visualDirection,
    'Composition rules: use a close-up or first-person operation view; keep the actual food, utensil and contact point large and unmistakable; show the correct vessel (for example, a deep soup pot for simmering, a frying pan for pan-frying, a mortar for pounding).',
    'Never use abstract geometric shapes, generic food icons, empty placeholder bowls, vague oval food shapes, decorative unrelated backgrounds, unexplained props, invented garnish, labels, captions, lettering, numbers, watermarks, borders or UI controls.',
    'Every named ingredient must be recognisable as real food: cooked rice shows separate grains; egg yolks look like yellow yolks; beaten eggs are visible as a separate liquid mixture. Hands and utensils visibly contact the food while performing the described action.',
    'Art direction: Japanese light-retro picture-book illustration, hand-drawn bold imperfect black outlines, warm softly saturated colours, subtle paper grain, flat shadow blocks, clean white or very pale cream background, consistent 3/4 bird-eye view.',
  ].filter(Boolean).join('\n').slice(0, MAX_PROMPT_LENGTH);
}


type ImagePayload = { imageBase64: string; mimeType: string };

async function generateImage(apiKey: string, prompt: string): Promise<ImagePayload> {
  const response = await callGemini(
    'image generation',
    `https://generativelanguage.googleapis.com/v1beta/models/gemini-2.5-flash-image:generateContent?key=${apiKey}`,
    {
      method: 'POST',
      headers,
      body: JSON.stringify({
        contents: [{ parts: [{ text: prompt }] }],
        generationConfig: { responseModalities: ['TEXT', 'IMAGE'] },
      }),
    },
  );
  if (!response.ok) {
    const detail = await response.text();
    console.error('Gemini image generation failed:', response.status, detail.slice(0, 500));
    throw new Error('Image generation provider failed');
  }
  const result = await response.json();
  const parts = result?.candidates?.[0]?.content?.parts ?? [];
  const imagePart = parts.find((part: any) => typeof part?.inlineData?.data === 'string');
  const imageBase64 = imagePart?.inlineData?.data;
  if (typeof imageBase64 !== 'string' || imageBase64.length === 0) {
    throw new Error('Image provider returned no illustration');
  }
  return {
    imageBase64,
    mimeType: imagePart?.inlineData?.mimeType ?? 'image/png',
  };
}

type ImageQuality = {
  passed: boolean;
  issues: string[];
  correction: string;
};

async function inspectImage(
  apiKey: string,
  image: ImagePayload,
  recipeTitle: string,
  instruction: string,
  scene: SceneSpecification,
): Promise<ImageQuality> {
  const response = await callGemini(
    'visual quality inspection',
    `https://generativelanguage.googleapis.com/v1beta/models/gemini-3.8-flash:generateContent?key=${apiKey}`,
    {
      method: 'POST',
      headers,
      body: JSON.stringify({
        contents: [{
          role: 'user',
          parts: [
            {
              text: [
                'You are a strict visual quality inspector for a beginner cooking tutorial.',
                'Inspect the supplied illustration against the exact recipe step and scene specification.',
                'PASS only if a beginner can identify every required action, the actual food ingredients, their correct physical states, and the correct utensil/vessel at a glance.',
                'For instructions containing multiple actions, FAIL if even one action is missing. For separate preparation tasks, require visibly separate bowls/vessels and distinguishable actions.',
                'FAIL if a bowl or plate is empty when the instruction requires food, if rice is not recognisable as individual cooked grains, if egg yolks are not visibly coating rice when required, or if remaining eggs are not visibly beaten separately when required.',
                'FAIL if the image is abstract, generic, visually ambiguous, shows the wrong food/tool/vessel/action, invents prominent ingredients, contradicts the food state, omits the main action, or contains text/UI.',
                'Do not fail merely for harmless decorative differences or illustration style.',
                `Recipe: ${recipeTitle}`,
                `Exact step: ${instruction}`,
                `Required action: ${scene.action}`,
                `Required utensils: ${scene.utensils.join(', ') || 'only those essential to the action'}`,
                `Required ingredients/states: ${scene.ingredients.map((item) => `${item.name}: ${item.state}`).join('; ') || 'only ingredients named in the step'}`,
                `Starting state: ${scene.starting_state}`,
                `Visible motion: ${scene.motion.join('; ')}`,
                `Ending state: ${scene.ending_state}`,
                'Return JSON only: {"passed": boolean, "issues": string[], "correction": "one concise corrective instruction for image regeneration"}.',
                'Be conservative: if the core action or the main food cannot be confidently identified from the picture, passed must be false.',
              ].join('\n'),
            },
            { inlineData: { mimeType: image.mimeType, data: image.imageBase64 } },
          ],
        }],
        generationConfig: {
          temperature: 0.1,
          responseMimeType: 'application/json',
        },
      }),
    },
  );
  if (!response.ok) {
    const detail = await response.text();
    console.error('Gemini visual quality inspection failed:', response.status, detail.slice(0, 500));
    throw new Error('Visual quality inspection failed');
  }
  const result = await response.json();
  const rawText = result?.candidates?.[0]?.content?.parts
    ?.map((part: any) => typeof part?.text === 'string' ? part.text : '')
    .join('\n') ?? '';
  const raw = parseJsonObject(rawText);
  return {
    passed: raw.passed === true,
    issues: stringList(raw.issues, 6),
    correction: text(raw.correction, 600) || 'Make the main ingredient, correct utensil or vessel, and exact physical action larger, more concrete, and unmistakable. Remove ambiguous or unrelated objects.',
  };
}

async function planScene(apiKey: string, input: {
  recipeTitle: string;
  instruction: string;
  method: string;
  stepIndex: number;
  stepCount: number;
  ingredients: IngredientInput[];
  allInstructions: string[];
  previousStep: string;
  nextStep: string;
  visualDirection: string;
  tools: string[];
  stage: string;
  foodState: string;
}): Promise<SceneSpecification> {
  const systemPrompt = [
    'You are a precise culinary process analyst and visual cooking director.',
    'Analyze the complete recipe context and the current instruction, then return one concrete visual scene specification.',
    'The exact current instruction is authoritative and must be followed literally. Do not omit any action in a multi-action instruction and do not illustrate a later step.',
    'When the current instruction contains two distinct actions (for example coating rice with yolks AND beating remaining eggs), represent BOTH actions clearly in one coherent overhead composition using separate bowls or vessels where appropriate. Do not collapse them into a generic mixing scene.',
    'Use only the supplied step-specific ingredient list for visible food. The complete recipe ingredient list is continuity context only, not permission to add unrelated ingredients.',
    'Never use abstract placeholders: an empty bowl, an oval blob, a generic food shape or a utensil line cannot represent a named ingredient or action.',
    'Identify specific physical utensils, ingredients and their physical states, the exact action, cooking method, heat, environment, camera angle, starting state, visible motion and ending state.',
    'Use specific vessel names. Do not say generic container when the action requires a saucepan, deep soup pot, wok, frying pan, steamer, mixing bowl, mortar, chopping board, colander or baking tray.',
    'Only include ingredients present in the recipe ingredient list or explicitly named in the current instruction. Never invent garnish or extra ingredients.',
    'Use previous and next steps only to maintain continuity; never import a later action into the current scene.',
    'Use the supplied recipe stage and expected food state as context, but the exact current instruction remains authoritative.',
    'If a detail is not stated, choose the safest ordinary visual assumption and do not invent quantities, times or temperatures.',
    'Make the visual understandable to a beginner without reading the instruction.',
    'Return JSON only with keys: action, utensils (string array), ingredients (array of {name,state,quantity}), cooking_method, heat_level, environment (string array), camera_angle, starting_state, motion (string array), ending_state, completion_cue, motion_anchor ({x,y} normalized 0..1 coordinates of the actual contact point where the utensil meets the food or vessel), visual_prompt.',
    'Choose motion_anchor to point at the physical action contact point in the planned illustration composition, not the image center by habit. x=0 is left and x=1 is right; y=0 is top and y=1 is bottom. Keep the point within x 0.15..0.85 and y 0.20..0.82.'
  ].join('\n');

  const context = {
    recipe: input.recipeTitle,
    whole_recipe_method: input.method,
    all_ingredients: input.ingredients,
    // Keep planner context focused: the current exact instruction plus its
    // immediate neighbours is enough for continuity and reduces latency.
    neighbouring_instructions: [input.previousStep, input.instruction, input.nextStep].filter(Boolean),
    previous_step: input.previousStep || null,
    current_step_number: input.stepIndex + 1,
    total_steps: input.stepCount,
    exact_current_instruction: input.instruction,
    next_step_for_continuity_only: input.nextStep || null,
    existing_local_visual_direction: input.visualDirection,
    recipe_stage: input.stage,
    expected_food_state: input.foodState,
    locally_detected_tools: input.tools,
  };

  const response = await callGemini(
    'recipe scene planning',
    `https://generativelanguage.googleapis.com/v1beta/models/gemini-3.8-flash:generateContent?key=${apiKey}`,
    {
      method: 'POST',
      headers,
      body: JSON.stringify({
        systemInstruction: { parts: [{ text: systemPrompt }] },
        contents: [{ role: 'user', parts: [{ text: JSON.stringify(context) }] }],
        generationConfig: {
          temperature: 0.2,
          responseMimeType: 'application/json',
        },
      }),
    },
  );

  if (!response.ok) {
    const detail = await response.text();
    console.error('Gemini scene planning failed:', response.status, detail.slice(0, 500));
    throw new Error('Scene planning provider failed');
  }

  const result = await response.json();
  const rawText = result?.candidates?.[0]?.content?.parts
    ?.map((part: any) => typeof part?.text === 'string' ? part.text : '')
    .join('\n') ?? '';
  if (!rawText) throw new Error('Scene planner returned no text');
  return buildScene(parseJsonObject(rawText), input.ingredients, input.instruction);
}

Deno.serve(async (request) => {
  // CORS preflight must be answered before method validation.
  if (request.method === 'OPTIONS') {
    return new Response('ok', { status: 200, headers });
  }

  if (request.method !== 'POST') {
    return new Response(JSON.stringify({ error: 'Method not allowed' }), { status: 405, headers });
  }

  try {
    const requestStartedAt = Date.now();
    console.log('[cooking-guide] POST received');
    const apiKey = Deno.env.get('GEMINI_API_KEY');
    if (!apiKey) {
      return new Response(JSON.stringify({ error: 'AI illustration is not configured' }), { status: 503, headers });
    }

    const body = await request.json();
    const recipeTitle = text(body.recipeTitle, 180) || 'Recipe';
    const instruction = text(body.instruction, MAX_STEP_LENGTH);
    const method = text(body.method, 100);
    const visualDirection = text(body.visualDirection, MAX_PROMPT_LENGTH);
    const stage = text(body.stage, 100);
    const foodState = text(body.foodState, 160);
    const stepIndex = Number.isInteger(body.stepIndex) ? Math.max(0, body.stepIndex) : 0;
    const stepCount = Number.isInteger(body.stepCount) ? Math.max(1, body.stepCount) : 1;
    const allInstructions = stringList(body.allInstructions, 100).map((step) => step.slice(0, MAX_STEP_LENGTH));
    const previousStep = text(body.previousStep, MAX_STEP_LENGTH);
    const nextStep = text(body.nextStep, MAX_STEP_LENGTH);
    const tools = stringList(body.tools, 8);
    const ingredients: IngredientInput[] = Array.isArray(body.ingredients)
      ? body.ingredients
        .filter((item: unknown) => !!item && typeof item === 'object')
        .slice(0, MAX_INGREDIENTS)
        .map((item: any) => ({
          name: text(item.name, 100),
          quantity: typeof item.quantity === 'number' ? item.quantity : undefined,
          unit: text(item.unit, 40),
          preparation: text(item.preparation, 120),
        }))
        .filter((item: IngredientInput) => item.name.length > 0)
      : [];

    if (!instruction || !visualDirection) {
      return new Response(JSON.stringify({ error: 'A recipe step and visual direction are required' }), { status: 400, headers });
    }

    if (ingredients.length === 0) {
      return new Response(JSON.stringify({ error: 'No verified ingredients were assigned to this cooking step.' }), { status: 422, headers });
    }

    // CulinaryTutorialDirector already provides the recipe-specific action plan.
    // Reuse that trusted plan directly instead of waiting for a redundant LLM call.
    console.log('[cooking-guide] validating request complete; using trusted step plan');
    const sceneSpecification: SceneSpecification = {
      action: visualDirection,
      utensils: tools,
      ingredients: ingredients.map((item) => ({
        name: item.name,
        state: item.preparation || foodState || 'prepared for this exact step',
        ...(typeof item.quantity === 'number'
          ? { quantity: [String(item.quantity), item.unit || ''].filter(Boolean).join(' ') }
          : {}),
      })),
      cooking_method: method || 'as described by the recipe instruction',
      heat_level: 'only as stated in the recipe instruction',
      environment: ['clean practical cooking workspace', 'correct cooking vessel visible'],
      camera_angle: 'close 3/4 bird-eye view focused on the food and utensil contact point',
      starting_state: foodState || 'Show the ingredients immediately before this exact action.',
      motion: [instruction],
      ending_state: foodState || 'Show only the result explicitly reached by this step.',
      completion_cue: 'The visible food state must match the exact recipe instruction.',
      motion_anchor: { x: 0.5, y: 0.52 },
      visual_prompt: visualDirection,
    };

    const prompt = buildImagePrompt({
      recipeTitle,
      instruction,
      method,
      stepIndex,
      stepCount,
      scene: sceneSpecification,
      visualDirection,
      stage,
      foodState,
    });

    console.log('[cooking-guide] scene planned; generating image');
    let image = await generateImage(apiKey, prompt);
    let quality: ImageQuality;
    try {
      console.log('[cooking-guide] image generated; running visual QA');
      quality = await inspectImage(apiKey, image, recipeTitle, instruction, sceneSpecification);
    } catch (error) {
      console.error('Initial visual quality check failed:', error);
      // A failed inspection is not proof of a bad image. Keep the generated
      // scene, but mark it as unverified so the client can log the limitation.
      quality = {
        passed: false,
        issues: ['Visual quality could not be verified'],
        correction: 'Regenerate once with a larger, clearer close-up of the exact ingredient, correct utensil or vessel, and physical action.',
      };
    }

    // Keep one generation + one verification pass per request. A rejected
    // draft is returned as a clear retryable error instead of doubling latency.
    const regenerationAttempted = false;

    if (!quality.passed) {
      console.warn('Cooking illustration did not pass visual QA:', quality.issues);
      return new Response(JSON.stringify({
        error: 'Cooking illustration did not pass visual quality checks',
        sceneSpecification,
        qualityCheck: { ...quality, regenerationAttempted },
      }), { status: 422, headers });
    }

    console.log(`[cooking-guide] success in ${Date.now() - requestStartedAt}ms; regenerated=${regenerationAttempted}`);
    return new Response(JSON.stringify({
      imageBase64: image.imageBase64,
      mimeType: image.mimeType,
      sceneSpecification,
      qualityCheck: { ...quality, regenerationAttempted },
    }), { headers });
  } catch (error) {
    const message = error instanceof Error ? error.message : String(error);
    console.error('[cooking-guide] failed:', message);
    return new Response(JSON.stringify({ error: 'Cooking scene generation failed', detail: message.slice(0, 500) }), { status: 502, headers });
  }
});
