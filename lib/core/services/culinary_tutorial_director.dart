import '../../data/models/models.dart';
import 'cooking_action.dart';
import '../utils/recipe_sanitizer.dart';

/// Produces a deterministic, recipe-aware direction for one instruction.
/// This is a local rules engine: it does not claim that an illustration has
/// been generated or visually verified by a multimodal model.
enum RecipeCookingMethod {
  stirFry, panFry, braise, steam, boil, bake, deepFry, coldPrepare, mixed,
}

class CulinaryRecipeProfile {
  const CulinaryRecipeProfile({
    required this.method,
    required this.methodLabel,
    required this.stepCount,
    required this.workflow,
  });

  final RecipeCookingMethod method;
  final String methodLabel;
  final int stepCount;
  final List<CookingAction> workflow;

  static CulinaryRecipeProfile analyse(Recipe recipe) {
    final corpus = '${recipe.title} ${recipe.instructions.join(' ')}'.toLowerCase();
    final actions = recipe.instructions
        .map((step) => CulinaryTutorialDirector._primaryAction(
              CookingActionDetector.detectAll(step),
            ))
        .toList(growable: false);
    final RecipeCookingMethod method;
    final String label;
    if (RegExp(r'brais|red[- ]?cook|焖|红烧').hasMatch(corpus)) {
      method = RecipeCookingMethod.braise; label = 'BRAISING';
    } else if (RegExp(r'steam|steamed|蒸蛋|蒸').hasMatch(corpus)) {
      method = RecipeCookingMethod.steam; label = 'STEAMING';
    } else if (RegExp(r'stir[- ]?fry|fried rice|炒饭|翻炒').hasMatch(corpus)) {
      method = RecipeCookingMethod.stirFry; label = 'STIR-FRYING';
    } else if (RegExp(r'deep[- ]?fry|deep fry|炸').hasMatch(corpus)) {
      method = RecipeCookingMethod.deepFry; label = 'DEEP-FRYING';
    } else if (RegExp(r'pan[- ]?fry|sear|煎').hasMatch(corpus)) {
      method = RecipeCookingMethod.panFry; label = 'PAN-FRYING';
    } else if (RegExp(r'noodle|pasta|soup|boil|simmer|煮面|汤').hasMatch(corpus)) {
      method = RecipeCookingMethod.boil; label = 'BOILING / SIMMERING';
    } else if (RegExp(r'bake|roast|oven|烤').hasMatch(corpus)) {
      method = RecipeCookingMethod.bake; label = 'BAKING / ROASTING';
    } else if (RegExp(r'salad|cold|凉拌').hasMatch(corpus)) {
      method = RecipeCookingMethod.coldPrepare; label = 'COLD PREPARATION';
    } else {
      method = RecipeCookingMethod.mixed; label = 'MULTI-TECHNIQUE PREPARATION';
    }
    return CulinaryRecipeProfile(
      method: method,
      methodLabel: label,
      stepCount: recipe.instructions.length,
      workflow: List.unmodifiable(actions),
    );
  }
}

class CulinaryStepPlan {
  const CulinaryStepPlan({
    required this.title,
    required this.technique,
    required this.action,
    required this.whatYouAreDoing,
    required this.howTo,
    required this.completionCue,
    required this.visualDirection,
    required this.ingredients,
    required this.tools,
    this.safetyNote,
    required this.recipeProfile,
    required this.stageLabel,
    required this.foodState,
  });

  final String title;
  final String technique;
  final CookingAction action;
  final String whatYouAreDoing;
  final String howTo;
  final String completionCue;
  final String visualDirection;
  final List<RecipeIngredient> ingredients;
  final List<String> tools;
  final String? safetyNote;
  final CulinaryRecipeProfile recipeProfile;
  final String stageLabel;
  final String foodState;
}

class CulinaryTutorialDirector {
  CulinaryTutorialDirector._();

  static CulinaryStepPlan plan({
    required Recipe recipe,
    required int stepIndex,
    required String instruction,
    required List<RecipeIngredient> ingredients,
  }) {
    final text = instruction.toLowerCase();
    final recipeProfile = CulinaryRecipeProfile.analyse(recipe);
    final actions = CookingActionDetector.detectAll(instruction);
    final action = _primaryAction(actions);
    final stepIngredients = _resolveStepIngredients(recipe, ingredients, instruction, stepIndex);
    final tools = _recipeAwareTools(recipe, stepIndex, action, text);
    final cue = _completionCue(action, text);
    final technique = _recipeAwareTechnique(recipe, stepIndex, action, text);
    final safety = _safetyNote(action, text);
    final englishInstruction = RecipeSanitizer.toEnglish(
      instruction,
      fallback: _englishActionTitle(action, stepIndex),
    );

    return CulinaryStepPlan(
      title: _stepTitle(action, englishInstruction, stepIndex),
      technique: technique,
      action: action,
      whatYouAreDoing: _conciseAction(englishInstruction),
      howTo: _recipeAwareHowTo(
        recipe, stepIndex, action, instruction, recipeProfile, stepIngredients,
      ),
      completionCue: cue,
      visualDirection: _visualDirection(
        recipe: recipe,
        action: action,
        ingredients: stepIngredients,
        tools: tools,
        instruction: englishInstruction,
        stepIndex: stepIndex,
      ),
      ingredients: List.unmodifiable(stepIngredients),
      tools: tools,
      safetyNote: safety,
      recipeProfile: recipeProfile,
      stageLabel: _stageLabel(action, stepIndex, recipe.instructions.length),
      foodState: _foodState(action, text),
    );
  }

  static bool _isYangzhouFriedRice(Recipe recipe) =>
      recipe.title.toLowerCase().contains('yangzhou') &&
      recipe.title.toLowerCase().contains('fried rice');

  static List<RecipeIngredient> _resolveStepIngredients(
    Recipe recipe, List<RecipeIngredient> allIngredients, String instruction, int stepIndex,
  ) {
    if (_isYangzhouFriedRice(recipe)) {
      final termsByStep = <int, List<String>>{
        0: ['rice', 'egg'],
        1: ['egg', 'oil'],
        2: ['prawn', 'shrimp', 'ham', 'carrot', 'pea', 'egg'],
        3: ['rice', 'oil'],
        4: ['rice', 'egg', 'prawn', 'shrimp', 'ham', 'carrot', 'pea',
            'wine', 'soy', 'salt', 'pepper', 'spring onion', 'scallion'],
      };
      final terms = termsByStep[stepIndex];
      if (terms != null) {
        return allIngredients.where((item) {
          final name = _normalize(RecipeSanitizer.toEnglish(item.name, fallback: ''));
          return terms.any((term) => _containsWord(name, term));
        }).toList(growable: false);
      }
    }
    return _ingredientsForInstruction(allIngredients, instruction);
  }

  static String _recipeAwareTechnique(
    Recipe recipe, int stepIndex, CookingAction action, String text,
  ) {
    if (_isYangzhouFriedRice(recipe)) {
      return switch (stepIndex) {
        0 => 'COATING RICE & BEATING EGGS',
        1 => 'SCRAMBLING EGGS',
        2 => 'STIR-FRYING PRAWNS & VEGETABLES',
        3 => 'STIR-FRYING RICE',
        4 => 'COMBINING & SEASONING',
        _ => _techniqueLabel(action),
      };
    }
    return _techniqueLabel(action);
  }

  static List<String> _recipeAwareTools(
    Recipe recipe, int stepIndex, CookingAction action, String text,
  ) {
    if (_isYangzhouFriedRice(recipe)) {
      return switch (stepIndex) {
        0 => ['Large mixing bowl', 'Small bowl', 'Fork or whisk'],
        1 => ['Wok', 'Spatula', 'Small bowl'],
        2 || 3 || 4 => ['Wok', 'Spatula'],
        _ => _toolsFor(action, text),
      };
    }
    return _toolsFor(action, text);
  }

  static String _recipeAwareHowTo(
    Recipe recipe, int stepIndex, CookingAction action, String instruction,
    CulinaryRecipeProfile profile, List<RecipeIngredient> ingredients,
  ) {
    if (_isYangzhouFriedRice(recipe)) {
      return switch (stepIndex) {
        0 => 'Put the cold cooked rice in a large bowl. Add the two separated egg yolks and gently rub them through the rice with clean hands until the grains are coated. In a second bowl, beat the remaining eggs separately.',
        1 => 'Heat the wok with the oil until hot. Pour in the beaten eggs, let them set, then use the spatula to break them into small pieces. Transfer the scrambled eggs to a bowl.',
        2 => 'Add the prawns to the hot wok and fry for 90 seconds. Add the diced ham, carrot and peas; cook for 1 more minute. Transfer these ingredients to the bowl with the eggs.',
        3 => 'Add the remaining oil to the wok. Add the egg-coated rice and stir-fry over high heat for 3 minutes, tossing constantly so the grains keep moving.',
        4 => 'Return the cooked eggs, prawns, ham and vegetables to the wok. Pour the Shaoxing wine around the hot wok, add light soy sauce, salt and white pepper, then toss for 30 seconds. Finish with spring onion.',
        _ => _howTo(action, instruction, profile, ingredients),
      };
    }
    return _howTo(action, instruction, profile, ingredients);
  }

  // Keep the first meaningful physical technique in the written instruction.
  // Generic verbs such as "add" often appear before the real technique:
  // "Add tofu and stir-fry until golden" should be illustrated as stir-frying.
  static CookingAction _primaryAction(List<CookingAction> actions) {
    for (final candidate in actions) {
      if (candidate != CookingAction.pour &&
          candidate != CookingAction.prepare) {
        return candidate;
      }
    }
    return actions.isEmpty ? CookingAction.prepare : actions.first;
  }

  /// Keep the ingredients relevant to this instruction instead of showing the
  /// entire recipe in every step. Match complete ingredient names first, then
  /// useful name tokens (including common English plurals).
  static List<RecipeIngredient> _ingredientsForInstruction(
    List<RecipeIngredient> ingredients,
    String instruction,
  ) {
    if (ingredients.isEmpty) return const [];

    final normalizedInstruction = _normalize(RecipeSanitizer.toEnglish(instruction, fallback: ''));
    final rawInstruction = instruction.toLowerCase();
    final matched = <RecipeIngredient>[];

    for (final ingredient in ingredients) {
      final rawName = ingredient.name.trim().toLowerCase();
      if (rawName.isNotEmpty && rawInstruction.contains(rawName)) {
        matched.add(ingredient);
        continue;
      }
      // Include preparation metadata in matching. Datasets often store
      // names such as "cooked ham" while instructions say "ham", or keep
      // "finely diced" / "warm" in the preparation note.
      final name = _normalize('${RecipeSanitizer.toEnglish(ingredient.name, fallback: '')} ${RecipeSanitizer.toEnglish(ingredient.note ?? '', fallback: '')}');
      if (name.isEmpty) continue;

      final escapedName = RegExp.escape(name);
      final wholeName = RegExp(
        r'(^| )' + escapedName + r'( |$)',
      ).hasMatch(normalizedInstruction);
      if (wholeName) {
        matched.add(ingredient);
        continue;
      }

      final tokens = name
          .split(' ')
          .where((token) => token.length > 2 && !_genericIngredientWords.contains(token))
          .toList();
      if (tokens.isNotEmpty &&
          tokens.any((token) => _containsWord(normalizedInstruction, token))) {
        matched.add(ingredient);
      }
    }

    // Do not fill an unmatched step with every recipe ingredient.
    // Known carried-forward references are resolved by _resolveStepIngredients.
    return List.unmodifiable(matched);
  }

  static const Set<String> _genericIngredientWords = {
    'fresh', 'large', 'small', 'medium', 'chopped', 'sliced',
    'diced', 'minced', 'ground', 'optional', 'some',
  };

  static String _normalize(String value) => value
      .toLowerCase()
      .replaceAll(RegExp(r'[^a-z0-9 ]'), ' ')
      .replaceAll(RegExp(r'\s+'), ' ')
      .trim();

  static bool _containsWord(String text, String word) {
    final variants = <String>{word};
    if (word.endsWith('ies') && word.length > 4) {
      variants.add('${word.substring(0, word.length - 3)}y');
    } else if (word.endsWith('y') && word.length > 3) {
      variants.add('${word.substring(0, word.length - 1)}ies');
    } else if (word.endsWith('i') && word.length > 3) {
      variants.add('${word.substring(0, word.length - 1)}ies');
    } else if (word.endsWith('es') && word.length > 4) {
      variants.add(word.substring(0, word.length - 2));
    } else if (word.endsWith('s') && word.length > 3) {
      variants.add(word.substring(0, word.length - 1));
    } else {
      variants.add('${word}s');
    }
    return variants.any(
      (variant) => RegExp(r'(^| )' + RegExp.escape(variant) + r'( |$)').hasMatch(text),
    );
  }

  static String _stageLabel(CookingAction action, int stepIndex, int totalSteps) {
    if (action == CookingAction.serve) return 'FINISHING';
    if (stepIndex == 0) return 'PREPARATION';
    if (stepIndex >= totalSteps - 1) return 'FINAL COOKING';
    return switch (action) {
      CookingAction.chop || CookingAction.wash || CookingAction.prepare => 'INGREDIENT PREPARATION',
      CookingAction.crackEgg || CookingAction.mix || CookingAction.pound => 'MIXING / TEXTURE',
      CookingAction.fry || CookingAction.boil || CookingAction.bake || CookingAction.steam => 'MAIN COOKING',
      CookingAction.pour || CookingAction.season => 'FLAVOUR BUILDING',
      CookingAction.serve => 'FINISHING',
    };
  }

  static String _foodState(CookingAction action, String text) {
    if (RegExp(r'golden|brown|crispy|crisp').hasMatch(text)) return 'golden-brown';
    if (RegExp(r'paste|pound|crush').hasMatch(text)) return 'crushed paste';
    if (RegExp(r'thicken|reduce|glaze').hasMatch(text)) return 'thickened sauce';
    if (RegExp(r'tender|soft|cook through').hasMatch(text)) return 'tender and cooked';
    return switch (action) {
      CookingAction.chop => 'cut into prepared pieces',
      CookingAction.wash => 'clean and drained',
      CookingAction.crackEgg || CookingAction.mix => 'mixed together',
      CookingAction.fry => 'cooking in the pan',
      CookingAction.boil => 'boiling or simmering',
      CookingAction.steam => 'steaming',
      CookingAction.bake => 'baking',
      CookingAction.pour => 'being added to the vessel',
      CookingAction.season => 'seasoned evenly',
      CookingAction.pound => 'being crushed',
      CookingAction.serve => 'ready to serve',
      CookingAction.prepare => 'prepared for the next step',
    };
  }

  static String _englishActionTitle(CookingAction action, int index) => switch (action) {
    CookingAction.crackEgg => 'Crack and prepare the egg',
    CookingAction.pound => 'Pound the ingredients',
    CookingAction.season => 'Season the dish',
    CookingAction.fry => 'Cook the ingredients in the pan',
    CookingAction.chop => 'Prepare the ingredients',
    CookingAction.mix => 'Mix the ingredients',
    CookingAction.pour => 'Add the ingredients',
    CookingAction.boil => 'Boil or simmer the ingredients',
    CookingAction.bake => 'Bake or roast the ingredients',
    CookingAction.steam => 'Steam the ingredients',
    CookingAction.wash => 'Wash the ingredients',
    CookingAction.serve => 'Plate and serve the dish',
    CookingAction.prepare => 'Complete preparation step ${index + 1}',
  };

  static String _stepTitle(
    CookingAction action,
    String instruction,
    int index,
  ) {
    final firstSentence = instruction
        .split(RegExp(r'[.!?;]'))
        .first
        .trim();
    if (firstSentence.isNotEmpty && firstSentence.length <= 58) {
      return firstSentence.replaceFirstMapped(
        RegExp(r'^[a-z]'),
        (match) => match.group(0)!.toUpperCase(),
      );
    }
    return switch (action) {
      CookingAction.crackEgg => 'Crack the egg',
      CookingAction.pound => 'Pound the ingredients',
      CookingAction.season => 'Season the dish',
      CookingAction.fry => 'Fry the ingredients',
      CookingAction.chop => 'Prepare the ingredients',
      CookingAction.mix => 'Mix the ingredients',
      CookingAction.pour => 'Add the ingredients',
      CookingAction.boil => 'Boil or simmer',
      CookingAction.bake => 'Bake or roast',
      CookingAction.steam => 'Steam the ingredients',
      CookingAction.wash => 'Wash the ingredients',
      CookingAction.serve => 'Plate and serve',
      CookingAction.prepare => 'Complete step ${index + 1}',
    };
  }

  static String _techniqueLabel(CookingAction action) => switch (action) {
    CookingAction.crackEgg => 'EGG PREPARATION',
    CookingAction.pound => 'POUNDING',
    CookingAction.season => 'SEASONING',
    CookingAction.fry => 'PAN-FRYING / STIR-FRYING',
    CookingAction.chop => 'CUTTING / CHOPPING',
    CookingAction.mix => 'MIXING',
    CookingAction.pour => 'ADDING / POURING',
    CookingAction.boil => 'BOILING / SIMMERING',
    CookingAction.bake => 'BAKING / ROASTING',
    CookingAction.steam => 'STEAMING',
    CookingAction.wash => 'WASHING / RINSING',
    CookingAction.serve => 'PLATING',
    CookingAction.prepare => 'PREPARATION',
  };

  static String _conciseAction(String instruction) {
    final clean = instruction.trim();
    if (clean.isEmpty) return 'Prepare the ingredients for this step.';
    final firstSentence = clean.split(RegExp(r'(?<=[.!?])\\s+')).first.trim();
    final concise = firstSentence.replaceFirst(RegExp(r'[.!?]+
    final clean = instruction.trim();
    if (clean.isNotEmpty) return clean;
    return 'Prepare the ingredients for this step.';
  }

  static String _howTo(
    CookingAction action,
    String instruction,
    CulinaryRecipeProfile profile,
    List<RecipeIngredient> ingredients,
  ) {
    final namedIngredients = ingredients
        .map((item) => RecipeSanitizer.toEnglish(item.name, fallback: 'the ingredients'))
        .where((name) => name.isNotEmpty)
        .join(' and ');
    final subject = namedIngredients.isEmpty ? 'the named ingredients' : namedIngredients;

    if (profile.method == RecipeCookingMethod.braise) {
      if (action == CookingAction.fry) {
        return 'For this braised dish, arrange $subject in a single layer and sear the surfaces evenly. Turn carefully so the pieces keep their shape; follow the recipe instruction for the colour before adding the braising liquid in its later step.';
      }
      if (action == CookingAction.pour) {
        return 'Add only the sauce or liquid named in this recipe around $subject. Pour steadily into the pan, then follow the next simmering instruction rather than stirring the pieces roughly.';
      }
      if (action == CookingAction.boil) {
        return 'Bring the braising liquid to the gentle simmer described in this recipe. Keep the ingredients in the sauce and let the liquid reduce gradually; avoid a hard rolling boil that can break delicate pieces.';
      }
    }

    if (profile.method == RecipeCookingMethod.stirFry &&
        action == CookingAction.fry) {
      return 'Keep the wok hot and move $subject continuously with the spatula. Break up clumps, spread the ingredients across the hot surface, then toss so they cook evenly without sitting in one wet pile.';
    }

    if (profile.method == RecipeCookingMethod.steam) {
      if (action == CookingAction.mix) {
        return 'Combine the egg mixture gently using the quantities in this recipe. Avoid whipping excess air into it, then strain if the instruction calls for it so the steamed custard has a smooth texture.';
      }
      if (action == CookingAction.steam) {
        return 'Place the prepared mixture in the steamer once the water is producing steady steam. Keep the lid closed and use the gentle heat described by the recipe so the centre sets without becoming full of bubbles.';
      }
    }

    if (profile.method == RecipeCookingMethod.boil &&
        action == CookingAction.boil) {
      return 'Bring the cooking liquid to a full boil before adding $subject if the recipe says to do so. Keep the ingredients moving enough to prevent sticking, then check the texture and timing specified in this recipe.';
    }

    final base = switch (action) {
      CookingAction.crackEgg =>
        'Crack the egg into a clean bowl. Check that no shell pieces fall in.',
      CookingAction.pound =>
        'Use a mortar and pestle. Press and pound in short strokes, turning the ingredients until they reach the texture described in the recipe.',
      CookingAction.season =>
        'Add the stated seasoning in the amount given by the recipe. Distribute it evenly and taste only when the food is safe to do so.',
      CookingAction.fry =>
        'Use the pan and heat level specified by the recipe. Keep the ingredients moving when stir-frying and watch for the colour or texture described.',
      CookingAction.chop =>
        'Place the ingredient on a stable chopping board. Use the appropriate cutting motion and aim for the size described in the recipe.',
      CookingAction.mix =>
        'Combine the ingredients with the stated tool. Scrape around the sides and bottom so the mixture becomes even.',
      CookingAction.pour =>
        'Add the ingredient gradually where practical. Follow the quantity in the recipe and avoid splashing hot liquids.',
      CookingAction.boil =>
        'Bring the liquid to the stated boil, then reduce to a simmer if the recipe says so. Check the ingredient texture as it cooks.',
      CookingAction.bake =>
        'Use the oven temperature and timing specified by the recipe. Arrange the food with space where needed for even cooking.',
      CookingAction.steam =>
        'Place the food in the steamer after the water is producing steam. Keep the lid on and follow the recipe timing.',
      CookingAction.wash =>
        'Rinse the ingredient under clean running water, then drain it before continuing.',
      CookingAction.serve =>
        'Transfer the finished food carefully to a serving plate. Add only the garnish specified by the recipe.',
      CookingAction.prepare =>
        'Follow the instruction in order. Prepare the named ingredients and tools before moving to the next step.',
    };
    return base;
  }

  static String _completionCue(CookingAction action, String text) {
    if (RegExp(r'golden|brown|crispy').hasMatch(text)) {
      return 'Look for the golden-brown or crisp appearance stated in the recipe. Avoid relying on colour alone to confirm food safety.';
    }
    if (RegExp(r'paste|pound|crush').hasMatch(text)) {
      return 'The ingredients should reach the paste or crushed texture described in the recipe, with no large pieces if a smooth texture is required.';
    }
    if (RegExp(r'tender|soft').hasMatch(text)) {
      return 'Check that the ingredient has reached the tenderness described in the recipe.';
    }
    if (RegExp(r'thick|reduce|thicken').hasMatch(text)) {
      return 'The liquid should reduce to the thickness described in the recipe without scorching.';
    }
    if (RegExp(r'boil|simmer').hasMatch(text)) {
      return 'The liquid should reach the stated boil or a gentle simmer, as required by this step.';
    }
    return switch (action) {
      CookingAction.crackEgg => 'The egg is in the bowl and no shell pieces are visible.',
      CookingAction.pound => 'The ingredients have reached the coarse or smooth texture specified by the recipe.',
      CookingAction.season => 'The seasoning is distributed evenly and matches the recipe quantity.',
      CookingAction.fry => 'The ingredient has reached the colour and texture described in the recipe.',
      CookingAction.chop => 'The pieces are cut to a reasonably even size for this recipe.',
      CookingAction.mix => 'The ingredients are evenly combined with no unmixed pockets.',
      CookingAction.pour => 'The stated amount has been added without spills.',
      CookingAction.boil => 'The ingredient has reached the cooking state and timing specified in the recipe.',
      CookingAction.bake => "The food has reached the recipe's stated bake time and doneness checks.",
      CookingAction.steam => "The food has reached the recipe's stated steaming time and doneness checks.",
      CookingAction.wash => 'The ingredient is rinsed and excess water has drained.',
      CookingAction.serve => "The food is plated and the recipe's final additions are complete.",
      CookingAction.prepare => 'The instruction is complete and the ingredients are ready for the next step.',
    };
  }

  static List<String> _toolsFor(CookingAction action, String text) {
    final tools = switch (action) {
      CookingAction.crackEgg || CookingAction.mix => <String>['Mixing bowl'],
      CookingAction.pound => <String>['Mortar and pestle'],
      CookingAction.season => <String>['Measuring spoon', 'Pan or mixing bowl'],
      CookingAction.fry => <String>['Frying pan or wok', 'Spatula'],
      CookingAction.chop => <String>['Chopping board', 'Kitchen knife'],
      CookingAction.pour => <String>['Measuring cup or spoon', 'Cooking vessel'],
      CookingAction.boil => <String>['Cooking pot'],
      CookingAction.bake => <String>['Oven', 'Baking tray'],
      CookingAction.steam => <String>['Steamer', 'Lid'],
      CookingAction.wash => <String>['Colander'],
      CookingAction.serve => <String>['Serving plate', 'Serving utensil'],
      CookingAction.prepare => <String>[],
    };
    final extra = <String>[];
    if (text.contains('whisk')) extra.add('Whisk');
    if (text.contains('grater') || text.contains('grate')) extra.add('Grater');
    if (text.contains('strainer') || text.contains('sieve')) extra.add('Strainer');
    if (text.contains('tongs')) extra.add('Kitchen tongs');
    if (text.contains('mortar') || text.contains('pestle')) {
      extra.add('Mortar and pestle');
    }
    return <String>{...tools, ...extra}.toList();
  }

  static String? _safetyNote(CookingAction action, String text) {
    if (action == CookingAction.chop) {
      return 'Use a stable chopping board and keep fingertips curled away from the blade.';
    }
    if (action == CookingAction.fry) {
      return 'Keep water away from hot oil and lower wet ingredients carefully to reduce splashing.';
    }
    if (action == CookingAction.boil || action == CookingAction.steam) {
      return 'Open lids away from your face and hands to avoid steam burns.';
    }
    if (RegExp(r'chicken|poultry|pork|minced meat|ground meat|fish|seafood').hasMatch(text)) {
      return 'Cook to a verified safe internal temperature; colour alone cannot confirm that meat or seafood is safe.';
    }
    return null;
  }

  static String _visualDirection({
    required Recipe recipe,
    required CookingAction action,
    required List<RecipeIngredient> ingredients,
    required List<String> tools,
    required String instruction,
    required int stepIndex,
  }) {
    final subjects = ingredients.isEmpty
        ? 'Show only the food items explicitly named in the instruction; do not invent ingredients.'
        : ingredients.map((item) => RecipeSanitizer.toEnglish(item.name, fallback: 'ingredient')).join(', ');
    final quantities = ingredients.isEmpty
        ? 'Do not add quantity labels unless the recipe provides them.'
        : ingredients.map((item) {
            final amount = item.quantity == item.quantity.roundToDouble()
                ? item.quantity.toInt().toString()
                : item.quantity.toString();
            final unit = item.unit.trim();
            final preparation = item.note?.trim();
            final englishName = RecipeSanitizer.toEnglish(item.name, fallback: 'ingredient');
            final englishPreparation = RecipeSanitizer.toEnglish(preparation ?? '', fallback: '');
            final preparedName = englishPreparation.isEmpty
                ? englishName
                : '$englishName ($englishPreparation)';
            return unit.isEmpty
                ? '$preparedName: $amount'
                : '$preparedName: $amount $unit';
          }).join('; ');
    final toolText = tools.isEmpty
        ? 'Only show the minimum tools clearly required by the instruction.'
        : tools.join(', ');
    final actionText = switch (action) {
      CookingAction.crackEgg => 'an egg being cracked into a bowl',
      CookingAction.pound => 'ingredients being pounded inside a mortar with a pestle',
      CookingAction.season => 'seasoning being sprinkled or measured onto the dish',
      CookingAction.fry => 'the named ingredients being cooked in a hot pan with a spatula',
      CookingAction.chop => 'the named ingredient being cut on a chopping board with a knife',
      CookingAction.mix => 'the named ingredients being stirred or whisked in a bowl',
      CookingAction.pour => 'the named ingredient being poured into the correct vessel',
      CookingAction.boil => 'the named ingredients cooking in a pot of boiling or simmering liquid',
      CookingAction.bake => 'the named food arranged on an oven tray',
      CookingAction.steam => 'the named food inside a steamer with visible steam',
      CookingAction.wash => 'the named ingredient being rinsed and drained',
      CookingAction.serve => 'the finished dish being transferred onto a serving plate',
      CookingAction.prepare => 'the named ingredients being prepared on a clean work surface',
    };
    return 'RECIPE: ${RecipeSanitizer.toEnglish(recipe.title, fallback: 'Home-Style Recipe')}. WHOLE-RECIPE METHOD: ${CulinaryRecipeProfile.analyse(recipe).methodLabel}. ' +
        'STEP STAGE: ${_stageLabel(action, stepIndex, recipe.instructions.length)}. ' +
        'EXPECTED FOOD STATE: ${_foodState(action, instruction.toLowerCase())}. EXACT STEP: "$instruction". '
        'ONE SCENE ONLY. PRIMARY ACTION: $actionText. '
        'STEP INGREDIENTS: $subjects. INGREDIENT AMOUNTS: $quantities. '
        'REQUIRED TOOLS: $toolText. '
        'Illustrate the named ingredient physically undergoing this exact action; '
        'make the hand position, utensil contact, food shape and food state unmistakable. '
        'If the instruction describes a sequence, depict the primary action selected for this step, '
        'not a different later or earlier action. Keep all ingredients recognisable and correctly coloured. '
        'Do not replace ingredients with generic food shapes, invent garnish, add unrelated objects, '
        'or write captions, labels, numbers or UI text inside the artwork. '
        'Visual consistency reference: use the same immediate readability as the Yangzhou Fried Rice guide scene—'
        'one unmistakable action, recognisable real ingredients, visible hand-to-tool contact, and a clear before/after food state. '
        'This is a visual-quality reference only: never copy Yangzhou ingredients, a wok, or its cooking sequence into another recipe. '
        'Keep each recipe method, cookware, ingredient preparation, and food state specific to its own instruction. '
        'Composition: clear 3/4 bird-eye view, one central cooking action, generous white space. '
        'STYLE LOCK FOR EVERY RECIPE AND EVERY STEP: hand-drawn crayon and coloured-pencil recipe illustration, '
        'warm cream paper, visible wax-crayon grain and pencil hatching, slightly uneven dark charcoal outlines, '
        'softly saturated tomato red, egg yellow, leafy green and toasted warm browns. '
        'Cookware, ingredients, utensils and finished food must all use this same hand-rendered style. '
        'Keep cookware appropriate to this recipe; never force a wok into boiling, baking or serving scenes. '
        'No photorealism, glossy 3D, smooth vector icons, anime styling, captions or text inside the artwork.';
  }
}
), '');
    if (concise.isEmpty) return 'Prepare the ingredients for this step.';
    return '${concise[0].toUpperCase()}${concise.substring(1)}.';
  }

  static String _whatYouAreDoing(CookingAction action, String instruction) {
    final clean = instruction.trim();
    if (clean.isNotEmpty) return clean;
    return 'Prepare the ingredients for this step.';
  }

  static String _howTo(
    CookingAction action,
    String instruction,
    CulinaryRecipeProfile profile,
    List<RecipeIngredient> ingredients,
  ) {
    final namedIngredients = ingredients
        .map((item) => RecipeSanitizer.toEnglish(item.name, fallback: 'the ingredients'))
        .where((name) => name.isNotEmpty)
        .join(' and ');
    final subject = namedIngredients.isEmpty ? 'the named ingredients' : namedIngredients;

    if (profile.method == RecipeCookingMethod.braise) {
      if (action == CookingAction.fry) {
        return 'For this braised dish, arrange $subject in a single layer and sear the surfaces evenly. Turn carefully so the pieces keep their shape; follow the recipe instruction for the colour before adding the braising liquid in its later step.';
      }
      if (action == CookingAction.pour) {
        return 'Add only the sauce or liquid named in this recipe around $subject. Pour steadily into the pan, then follow the next simmering instruction rather than stirring the pieces roughly.';
      }
      if (action == CookingAction.boil) {
        return 'Bring the braising liquid to the gentle simmer described in this recipe. Keep the ingredients in the sauce and let the liquid reduce gradually; avoid a hard rolling boil that can break delicate pieces.';
      }
    }

    if (profile.method == RecipeCookingMethod.stirFry &&
        action == CookingAction.fry) {
      return 'Keep the wok hot and move $subject continuously with the spatula. Break up clumps, spread the ingredients across the hot surface, then toss so they cook evenly without sitting in one wet pile.';
    }

    if (profile.method == RecipeCookingMethod.steam) {
      if (action == CookingAction.mix) {
        return 'Combine the egg mixture gently using the quantities in this recipe. Avoid whipping excess air into it, then strain if the instruction calls for it so the steamed custard has a smooth texture.';
      }
      if (action == CookingAction.steam) {
        return 'Place the prepared mixture in the steamer once the water is producing steady steam. Keep the lid closed and use the gentle heat described by the recipe so the centre sets without becoming full of bubbles.';
      }
    }

    if (profile.method == RecipeCookingMethod.boil &&
        action == CookingAction.boil) {
      return 'Bring the cooking liquid to a full boil before adding $subject if the recipe says to do so. Keep the ingredients moving enough to prevent sticking, then check the texture and timing specified in this recipe.';
    }

    final base = switch (action) {
      CookingAction.crackEgg =>
        'Crack the egg into a clean bowl. Check that no shell pieces fall in.',
      CookingAction.pound =>
        'Use a mortar and pestle. Press and pound in short strokes, turning the ingredients until they reach the texture described in the recipe.',
      CookingAction.season =>
        'Add the stated seasoning in the amount given by the recipe. Distribute it evenly and taste only when the food is safe to do so.',
      CookingAction.fry =>
        'Use the pan and heat level specified by the recipe. Keep the ingredients moving when stir-frying and watch for the colour or texture described.',
      CookingAction.chop =>
        'Place the ingredient on a stable chopping board. Use the appropriate cutting motion and aim for the size described in the recipe.',
      CookingAction.mix =>
        'Combine the ingredients with the stated tool. Scrape around the sides and bottom so the mixture becomes even.',
      CookingAction.pour =>
        'Add the ingredient gradually where practical. Follow the quantity in the recipe and avoid splashing hot liquids.',
      CookingAction.boil =>
        'Bring the liquid to the stated boil, then reduce to a simmer if the recipe says so. Check the ingredient texture as it cooks.',
      CookingAction.bake =>
        'Use the oven temperature and timing specified by the recipe. Arrange the food with space where needed for even cooking.',
      CookingAction.steam =>
        'Place the food in the steamer after the water is producing steam. Keep the lid on and follow the recipe timing.',
      CookingAction.wash =>
        'Rinse the ingredient under clean running water, then drain it before continuing.',
      CookingAction.serve =>
        'Transfer the finished food carefully to a serving plate. Add only the garnish specified by the recipe.',
      CookingAction.prepare =>
        'Follow the instruction in order. Prepare the named ingredients and tools before moving to the next step.',
    };
    return base;
  }

  static String _completionCue(CookingAction action, String text) {
    if (RegExp(r'golden|brown|crispy').hasMatch(text)) {
      return 'Look for the golden-brown or crisp appearance stated in the recipe. Avoid relying on colour alone to confirm food safety.';
    }
    if (RegExp(r'paste|pound|crush').hasMatch(text)) {
      return 'The ingredients should reach the paste or crushed texture described in the recipe, with no large pieces if a smooth texture is required.';
    }
    if (RegExp(r'tender|soft').hasMatch(text)) {
      return 'Check that the ingredient has reached the tenderness described in the recipe.';
    }
    if (RegExp(r'thick|reduce|thicken').hasMatch(text)) {
      return 'The liquid should reduce to the thickness described in the recipe without scorching.';
    }
    if (RegExp(r'boil|simmer').hasMatch(text)) {
      return 'The liquid should reach the stated boil or a gentle simmer, as required by this step.';
    }
    return switch (action) {
      CookingAction.crackEgg => 'The egg is in the bowl and no shell pieces are visible.',
      CookingAction.pound => 'The ingredients have reached the coarse or smooth texture specified by the recipe.',
      CookingAction.season => 'The seasoning is distributed evenly and matches the recipe quantity.',
      CookingAction.fry => 'The ingredient has reached the colour and texture described in the recipe.',
      CookingAction.chop => 'The pieces are cut to a reasonably even size for this recipe.',
      CookingAction.mix => 'The ingredients are evenly combined with no unmixed pockets.',
      CookingAction.pour => 'The stated amount has been added without spills.',
      CookingAction.boil => 'The ingredient has reached the cooking state and timing specified in the recipe.',
      CookingAction.bake => "The food has reached the recipe's stated bake time and doneness checks.",
      CookingAction.steam => "The food has reached the recipe's stated steaming time and doneness checks.",
      CookingAction.wash => 'The ingredient is rinsed and excess water has drained.',
      CookingAction.serve => "The food is plated and the recipe's final additions are complete.",
      CookingAction.prepare => 'The instruction is complete and the ingredients are ready for the next step.',
    };
  }

  static List<String> _toolsFor(CookingAction action, String text) {
    final tools = switch (action) {
      CookingAction.crackEgg || CookingAction.mix => <String>['Mixing bowl'],
      CookingAction.pound => <String>['Mortar and pestle'],
      CookingAction.season => <String>['Measuring spoon', 'Pan or mixing bowl'],
      CookingAction.fry => <String>['Frying pan or wok', 'Spatula'],
      CookingAction.chop => <String>['Chopping board', 'Kitchen knife'],
      CookingAction.pour => <String>['Measuring cup or spoon', 'Cooking vessel'],
      CookingAction.boil => <String>['Cooking pot'],
      CookingAction.bake => <String>['Oven', 'Baking tray'],
      CookingAction.steam => <String>['Steamer', 'Lid'],
      CookingAction.wash => <String>['Colander'],
      CookingAction.serve => <String>['Serving plate', 'Serving utensil'],
      CookingAction.prepare => <String>[],
    };
    final extra = <String>[];
    if (text.contains('whisk')) extra.add('Whisk');
    if (text.contains('grater') || text.contains('grate')) extra.add('Grater');
    if (text.contains('strainer') || text.contains('sieve')) extra.add('Strainer');
    if (text.contains('tongs')) extra.add('Kitchen tongs');
    if (text.contains('mortar') || text.contains('pestle')) {
      extra.add('Mortar and pestle');
    }
    return <String>{...tools, ...extra}.toList();
  }

  static String? _safetyNote(CookingAction action, String text) {
    if (action == CookingAction.chop) {
      return 'Use a stable chopping board and keep fingertips curled away from the blade.';
    }
    if (action == CookingAction.fry) {
      return 'Keep water away from hot oil and lower wet ingredients carefully to reduce splashing.';
    }
    if (action == CookingAction.boil || action == CookingAction.steam) {
      return 'Open lids away from your face and hands to avoid steam burns.';
    }
    if (RegExp(r'chicken|poultry|pork|minced meat|ground meat|fish|seafood').hasMatch(text)) {
      return 'Cook to a verified safe internal temperature; colour alone cannot confirm that meat or seafood is safe.';
    }
    return null;
  }

  static String _visualDirection({
    required Recipe recipe,
    required CookingAction action,
    required List<RecipeIngredient> ingredients,
    required List<String> tools,
    required String instruction,
    required int stepIndex,
  }) {
    final subjects = ingredients.isEmpty
        ? 'Show only the food items explicitly named in the instruction; do not invent ingredients.'
        : ingredients.map((item) => RecipeSanitizer.toEnglish(item.name, fallback: 'ingredient')).join(', ');
    final quantities = ingredients.isEmpty
        ? 'Do not add quantity labels unless the recipe provides them.'
        : ingredients.map((item) {
            final amount = item.quantity == item.quantity.roundToDouble()
                ? item.quantity.toInt().toString()
                : item.quantity.toString();
            final unit = item.unit.trim();
            final preparation = item.note?.trim();
            final englishName = RecipeSanitizer.toEnglish(item.name, fallback: 'ingredient');
            final englishPreparation = RecipeSanitizer.toEnglish(preparation ?? '', fallback: '');
            final preparedName = englishPreparation.isEmpty
                ? englishName
                : '$englishName ($englishPreparation)';
            return unit.isEmpty
                ? '$preparedName: $amount'
                : '$preparedName: $amount $unit';
          }).join('; ');
    final toolText = tools.isEmpty
        ? 'Only show the minimum tools clearly required by the instruction.'
        : tools.join(', ');
    final actionText = switch (action) {
      CookingAction.crackEgg => 'an egg being cracked into a bowl',
      CookingAction.pound => 'ingredients being pounded inside a mortar with a pestle',
      CookingAction.season => 'seasoning being sprinkled or measured onto the dish',
      CookingAction.fry => 'the named ingredients being cooked in a hot pan with a spatula',
      CookingAction.chop => 'the named ingredient being cut on a chopping board with a knife',
      CookingAction.mix => 'the named ingredients being stirred or whisked in a bowl',
      CookingAction.pour => 'the named ingredient being poured into the correct vessel',
      CookingAction.boil => 'the named ingredients cooking in a pot of boiling or simmering liquid',
      CookingAction.bake => 'the named food arranged on an oven tray',
      CookingAction.steam => 'the named food inside a steamer with visible steam',
      CookingAction.wash => 'the named ingredient being rinsed and drained',
      CookingAction.serve => 'the finished dish being transferred onto a serving plate',
      CookingAction.prepare => 'the named ingredients being prepared on a clean work surface',
    };
    return 'RECIPE: ${RecipeSanitizer.toEnglish(recipe.title, fallback: 'Home-Style Recipe')}. WHOLE-RECIPE METHOD: ${CulinaryRecipeProfile.analyse(recipe).methodLabel}. ' +
        'STEP STAGE: ${_stageLabel(action, stepIndex, recipe.instructions.length)}. ' +
        'EXPECTED FOOD STATE: ${_foodState(action, instruction.toLowerCase())}. EXACT STEP: "$instruction". '
        'ONE SCENE ONLY. PRIMARY ACTION: $actionText. '
        'STEP INGREDIENTS: $subjects. INGREDIENT AMOUNTS: $quantities. '
        'REQUIRED TOOLS: $toolText. '
        'Illustrate the named ingredient physically undergoing this exact action; '
        'make the hand position, utensil contact, food shape and food state unmistakable. '
        'If the instruction describes a sequence, depict the primary action selected for this step, '
        'not a different later or earlier action. Keep all ingredients recognisable and correctly coloured. '
        'Do not replace ingredients with generic food shapes, invent garnish, add unrelated objects, '
        'or write captions, labels, numbers or UI text inside the artwork. '
        'Visual consistency reference: use the same immediate readability as the Yangzhou Fried Rice guide scene—'
        'one unmistakable action, recognisable real ingredients, visible hand-to-tool contact, and a clear before/after food state. '
        'This is a visual-quality reference only: never copy Yangzhou ingredients, a wok, or its cooking sequence into another recipe. '
        'Keep each recipe method, cookware, ingredient preparation, and food state specific to its own instruction. '
        'Composition: clear 3/4 bird-eye view, one central cooking action, generous white space. '
        'STYLE LOCK FOR EVERY RECIPE AND EVERY STEP: hand-drawn crayon and coloured-pencil recipe illustration, '
        'warm cream paper, visible wax-crayon grain and pencil hatching, slightly uneven dark charcoal outlines, '
        'softly saturated tomato red, egg yellow, leafy green and toasted warm browns. '
        'Cookware, ingredients, utensils and finished food must all use this same hand-rendered style. '
        'Keep cookware appropriate to this recipe; never force a wok into boiling, baking or serving scenes. '
        'No photorealism, glossy 3D, smooth vector icons, anime styling, captions or text inside the artwork.';
  }
}
