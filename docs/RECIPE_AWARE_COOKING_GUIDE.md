# Recipe-aware Cooking Guide

The active recipe-detail route opens `EnhancedCookingGuideScreen`. This screen uses
the local Culinary Tutorial Director, the Supabase
`generate-cooking-illustration` Edge Function, Gemini scene planning, Gemini image
generation, and Flutter's action-specific CustomPainter animation.

## Runtime flow

1. Load the latest recipe and its ordered instruction list from Supabase.
2. Build a deterministic local step plan from the recipe, current instruction,
   matched ingredients, cooking technique, tools, food state and completion cue.
3. Send the complete recipe context to the Edge Function: recipe title, all
   ingredients with quantity/unit/preparation, all ordered instructions, the
   current step, adjacent steps, local action and visual direction.
4. The Edge Function first calls Gemini text reasoning to produce a structured
   Scene Specification: physical action, specific utensils, ingredient states,
   cooking method, heat, environment, camera angle, starting state, motion and
   ending state.
5. The Edge Function validates ingredient names against the recipe ingredient
   list/current instruction, then builds a concrete image prompt from the scene.
6. Gemini image generation creates one recipe- and step-specific picture-book
   illustration.
7. Flutter reads the returned Scene Specification and uses its action to select
   the matching motion overlay. The generated image supplies the recognizable
   food, cookware and scene; CustomPainter supplies moving action cues.
8. If AI generation is unavailable, the full local CustomPainter scene remains
   animated as the fallback. The guide does not block the user on image generation.

## Visual and motion contract

- One coherent primary action is shown for each instruction.
- Use a specific vessel/tool rather than an ambiguous generic container.
- Preserve recipe ingredient identity and physical state.
- Keep the current step authoritative; adjacent steps provide continuity only.
- Do not add ingredients, garnish, labels, unrelated props or abstract shapes.
- Keep the existing Japanese light-retro picture-book direction: bold imperfect
  black outlines, warm softly saturated colours, subtle paper grain, flat shadow
  blocks and a clean pale background.
- AI-generated static artwork and Flutter motion are complementary layers, not
  alternatives. The AI image must not disable the action animation.

## Important limitations

- The returned Scene Specification is structured AI output, not a guarantee that
  every visual detail is correct.
- The generated image is not independently inspected by a vision-based quality
  gate yet. Do not label it as visually verified or approved.
- The current Flutter illustration cache is in-memory only. Generated assets are
  not yet persisted per recipe/step in Supabase Storage or a database table.
- The local CustomPainter is a deterministic motion layer, not a full physics
  simulation or generated video. It animates recognizable action cues such as
  stirring, chopping, pouring, seasoning, simmering and steaming.

## Verification

The existing Culinary Tutorial Director tests cover technique precedence,
pounding scene direction, recipe-specific cooking profiles and avoiding
unmatched ingredients. Flutter analysis, test execution, Edge Function type
checking, deployed-function verification and on-device visual review must still
pass before this change is considered production-verified.
