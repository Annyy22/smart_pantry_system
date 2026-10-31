# Recipe-aware Cooking Guide direction

The Cooking Guide now derives a per-step direction from the selected recipe and the
current instruction. The local director provides a stable primary cooking technique,
a step heading, plain-language action guidance, tools, a completion cue, optional
safety guidance, and a scene brief for the existing 2D painter.

## Runtime flow

1. Load the latest recipe and its ordered instruction list.
2. Match only explicitly mentioned recipe ingredients to the current instruction.
   Ambiguous or unmatched ingredients are omitted rather than guessed.
3. Classify the physical cooking technique. Specific techniques take precedence
   over generic verbs such as "add" so "add tofu and fry" is directed as frying.
4. Keep one primary scene for the step. The painter animates that action instead
   of cycling through several unrelated scenes during one instruction.
5. Present the step title, technique, instruction, how-to guidance, tools,
   completion cue, and relevant safety note to the user.

## Visual direction contract

The director creates a scene brief tied to the recipe title, exact step text,
matched ingredients, tools, cooking action, and the existing Japanese retro
picture-book art direction. A future image-generation worker can use this brief
to generate a dedicated asset keyed by recipe ID, recipe version, and step ID.

## Important current limitation

This implementation improves local action classification and the existing
CustomPainter scene selection. It does not yet call an image-generation model,
persist generated illustration files, or run an independent multimodal image
review. The scene brief is the deterministic input contract for those later
server-side capabilities. Do not label a generated image as approved until an
independent visual check has actually passed.

## Verification

Unit tests cover technique precedence, pounding scene direction, and the rule
against inventing ingredients when ingredient matching is ambiguous.
