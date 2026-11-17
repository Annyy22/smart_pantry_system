
import 'dart:async';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/theme/app_theme.dart';
import '../../core/services/culinary_tutorial_director.dart';
import '../../core/utils/recipe_sanitizer.dart';
import '../../core/utils/unit_converter.dart';
import '../../data/models/models.dart';
import '../../data/repositories/smart_pantry_repository.dart';
import '../../viewmodels/viewmodels.dart';
import '../widgets/common_widgets.dart';
import 'cooking_guide_screen.dart';

class EnhancedCookingGuideScreen extends StatefulWidget {
  const EnhancedCookingGuideScreen({required this.recipe, super.key});

  final Recipe recipe;

  @override
  State<EnhancedCookingGuideScreen> createState() =>
      _EnhancedCookingGuideScreenState();
}

class _EnhancedCookingGuideScreenState extends State<EnhancedCookingGuideScreen> {
  int _step = 0;
  late Recipe _recipe;
  bool _isRefreshing = false;
  Timer? _stepTimer;
  int _remainingSeconds = 0;
  // Each cooking step keeps its own selected timer duration (in minutes).
  final Map<int, int> _stepDurations = <int, int>{};

  @override
  void initState() {
    super.initState();
    _recipe = widget.recipe;
  }

  void _startStepTimer(int minutes) {
    _stepDurations[_step] = minutes;
    _runCurrentStepTimer(minutes);
  }

  void _runCurrentStepTimer(int minutes) {
    _stepTimer?.cancel();
    if (!mounted) return;
    setState(() => _remainingSeconds = minutes * 60);
    _stepTimer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (!mounted) {
        timer.cancel();
        return;
      }
      if (_remainingSeconds <= 1) {
        timer.cancel();
        setState(() => _remainingSeconds = 0);
        if (_step < _recipe.instructions.length - 1) {
          _goTo(_step + 1);
        }
        return;
      }
      setState(() => _remainingSeconds--);
    });
  }

  @override
  void dispose() {
    _stepTimer?.cancel();
    super.dispose();
  }

  Future<void> _refreshRecipeFromSupabase() async {
    setState(() => _isRefreshing = true);
    try {
      final repo = context.read<SmartPantryRepository>();
      final updated = await repo.getRecipeById(widget.recipe.id);
      if (mounted) {
        setState(() {
          _recipe = updated;
          _step = updated.instructions.isEmpty
              ? 0
              : _step.clamp(0, updated.instructions.length - 1).toInt();
          _isRefreshing = false;
        });
      }
    } catch (_) {
      if (mounted) setState(() => _isRefreshing = false);
    }
  }

  String get _instruction => _recipe.instructions.isEmpty
      ? ''
      : _recipe.instructions[_step.clamp(0, _recipe.instructions.length - 1)];

  void _goTo(int index) {
    if (_recipe.instructions.isEmpty) return;
    _stepTimer?.cancel();
    final nextStep = index.clamp(0, _recipe.instructions.length - 1).toInt();
    setState(() {
      _remainingSeconds = 0;
      _step = nextStep;
    });

    // Each step has an independent countdown. Re-entering a configured step
    // restarts that step's own duration instead of reusing another step's time.
    final savedMinutes = _stepDurations[nextStep];
    if (savedMinutes != null) {
      _runCurrentStepTimer(savedMinutes);
    }
  }

  bool _stepMentionsIngredient(String instruction, String rawName) {
    final text = instruction.toLowerCase();
    final name = IngredientNameMatcher.key(rawName);
    if (name.isEmpty) return false;
    final escaped = RegExp.escape(name).replaceAll(r'\ ', r'\s+');
    if (RegExp(r'\b' + escaped + r's?\b').hasMatch(text)) return true;
    const aliases = <String, List<String>>{
      'scallion': ['spring onion', 'green onion'],
      'cilantro': ['coriander'],
      'bell pepper': ['capsicum'],
      'eggplant': ['aubergine'],
      'shrimp': ['prawn'],
      'zucchini': ['courgette'],
      'raspberry': ['raspberries'],
    };
    return (aliases[name] ?? const <String>[]).any((alias) =>
        RegExp(r'\b' + RegExp.escape(alias) + r's?\b').hasMatch(text));
  }

  Future<void> _deductPantryIngredients() async {
    final pantry = context.read<PantryViewModel>();
    final repository = context.read<SmartPantryRepository>();

    // Always read the latest signed-in user's rows from Supabase before
    // calculating deductions. Units are intentionally ignored: the user's
    // requested rule is to subtract the recipe quantity from pantry quantity.
    await pantry.load(forceRefresh: true);

    var updatedRecords = 0;
    for (final ingredient in _recipe.ingredients) {
      final requiredQuantity = ingredient.quantity;
      if (requiredQuantity <= 0) continue;

      final matchingItems = pantry.items.where((item) =>
          IngredientNameMatcher.matches(item.name, ingredient.name) &&
          item.quantity >= 0).toList();

      // A recipe ingredient absent from this user's Pantry is ignored.
      if (matchingItems.isEmpty) continue;

      final availableQuantity = matchingItems.fold<double>(
        0,
        (total, item) => total + item.quantity,
      );

      // If the user has some stock but not enough, remove all matching rows.
      if (availableQuantity + 0.000001 < requiredQuantity) {
        for (final item in matchingItems) {
          await repository.deletePantryItem(item.id);
          updatedRecords++;
        }
        continue;
      }

      // Otherwise deduct the requested quantity across matching rows.
      var remainingToDeduct = requiredQuantity;
      for (final item in matchingItems) {
        if (remainingToDeduct <= 0.000001) break;

        final used = item.quantity < remainingToDeduct
            ? item.quantity
            : remainingToDeduct;
        final left = item.quantity - used;
        remainingToDeduct -= used;

        if (left <= 0.000001) {
          await repository.deletePantryItem(item.id);
        } else {
          await repository.updatePantryItem(
            PantryItem(
              id: item.id,
              userId: item.userId,
              pantryId: item.pantryId,
              ingredientId: item.ingredientId,
              name: item.name,
              quantity: left,
              unit: item.unit,
              purchaseDate: item.purchaseDate,
              expiryDate: item.expiryDate,
              category: item.category,
              brand: item.brand,
              remark: item.remark,
              lowStockThreshold: item.lowStockThreshold,
              source: item.source,
            ),
          );
        }
        updatedRecords++;
      }
    }

    // Confirm the result by fetching the persisted Supabase rows again.
    await pantry.load(forceRefresh: true);

    if (mounted) {
      final message = updatedRecords > 0
          ? 'Pantry updated: $updatedRecords item record(s) deducted or removed.'
          : 'No matching pantry ingredients were found to deduct.';
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(message)),
      );
    }
  }

  Future<void> _completeGuide() async {
    // The guide is a child route of Recipe Details. Always return to that
    // exact details screen after the user confirms completion, even if a
    // history or pantry request fails.
    String? failureMessage;

    try {
      final history = context.read<CookingHistoryViewModel>();
      try {
        final saved = await history.recordCompleted(_recipe);
        if (!saved) {
          failureMessage = history.error ?? 'Cooking history could not be saved.';
        }
      } catch (error) {
        failureMessage = 'Cooking history could not be saved: $error';
      }

      // Only a confirmed "Finish cooking" action consumes pantry stock.
      try {
        await _deductPantryIngredients();
      } catch (error) {
        failureMessage = failureMessage == null
            ? 'Pantry quantities could not be updated: $error'
            : '$failureMessage Pantry quantities could not be updated: $error';
      }
    } finally {
      if (mounted) {
        Navigator.of(context).pop<bool>(true);
      }
    }

    // The detail screen is now visible again; report any partial failure there.
    if (mounted && failureMessage != null) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            failureMessage!,
          ),
        ),
      );
    }
  }

  void _justBrowsing() {
    // Browsing never records completion or deducts ingredients.
    Navigator.of(context).pop<bool>(false);
  }

  @override
  Widget build(BuildContext context) {
    final instructions = _recipe.instructions;
    if (instructions.isEmpty) {
      return Scaffold(
        appBar: AppBar(title: const Text('Cooking Guide')),
        body: const Center(child: Text('No cooking steps are available.')),
      );
    }

    final plan = CulinaryTutorialDirector.plan(
      recipe: _recipe,
      stepIndex: _step,
      instruction: _instruction,
      ingredients: _recipe.ingredients,
    );
    final mentioned = plan.ingredients;
    final progress = (_step + 1) / instructions.length;

    return Scaffold(
      backgroundColor: AppColors.cream,
      appBar: AppBar(
        backgroundColor: AppColors.cream,
        surfaceTintColor: Colors.transparent,
        title: Text(
          '${RecipeSanitizer.toEnglish(_recipe.title, fallback: 'Cooking Guide')} · Step ${_step + 1} of ${instructions.length}',
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(color: Color(0xFF43251F), fontWeight: FontWeight.w900),
        ),
        actions: [
          PopupMenuButton<int>(
            tooltip: 'Set step timer',
            onSelected: _startStepTimer,
            itemBuilder: (context) => const [
              PopupMenuItem(value: 1, child: Text('1 minute')),
              PopupMenuItem(value: 5, child: Text('5 minutes')),
              PopupMenuItem(value: 10, child: Text('10 minutes')),
              PopupMenuItem(value: 20, child: Text('20 minutes')),
            ],
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 8),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(Icons.timer_outlined),
                  const SizedBox(width: 4),
                  Text(
                    _remainingSeconds > 0
                        ? '${(_remainingSeconds ~/ 60).toString().padLeft(2, '0')}:${(_remainingSeconds % 60).toString().padLeft(2, '0')}'
                        : 'Timer',
                    style: const TextStyle(fontWeight: FontWeight.w700),
                  ),
                ],
              ),
            ),
          ),
          IconButton(
            tooltip: 'Refresh recipe from Supabase',
            onPressed: _isRefreshing ? null : _refreshRecipeFromSupabase,
            icon: _isRefreshing
                ? const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Icon(Icons.refresh),
          ),
        ],
      ),
      body: SafeArea(
        child: Column(
          children: [
            TweenAnimationBuilder<double>(
              tween: Tween(begin: 0, end: progress),
              duration: const Duration(milliseconds: 450),
              builder: (_, value, __) =>
                  LinearProgressIndicator(
                    value: value,
                    minHeight: 7,
                    backgroundColor: AppColors.peach,
                    color: AppColors.green,
                    borderRadius: BorderRadius.circular(10),
                  ),
            ),
            Expanded(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(18, 12, 18, 120),
                children: [
                  const SizedBox(height: 4),
                  SizedBox(
                    width: double.infinity,
                    height: 330,
                    child: TweenAnimationBuilder<double>(
                      key: ValueKey('cooking-scene-${_recipe.id}-$_step'),
                      tween: Tween<double>(begin: 0, end: 1),
                      duration: const Duration(milliseconds: 2600),
                      builder: (context, progress, _) {
                        final mainIngredient = plan.ingredients.isEmpty
                            ? null
                            : plan.ingredients.first;
                        return CustomPaint(
                          painter: CookingActionPainter(
                            progress: progress,
                            action: plan.action,
                            instruction: _instruction,
                            // Every recipe uses the same hand-drawn crayon
                            // scene painter. Ingredients are selected for
                            // this step by CulinaryTutorialDirector.
                            ingredientName: mainIngredient == null ? null : RecipeSanitizer.toEnglish(mainIngredient.name, fallback: 'ingredient'),
                            ingredientNames: plan.ingredients
                                .map((item) => RecipeSanitizer.toEnglish(item.name, fallback: 'ingredient'))
                                .toList(growable: false),
                            ingredientQuantity: mainIngredient?.quantity,
                            ingredientUnit: mainIngredient == null ? null : RecipeSanitizer.toEnglish(mainIngredient.unit, fallback: ''),
                            foodState: plan.foodState,
                          ),
                          child: const SizedBox.expand(),
                        );
                      },
                    ),
                  ),
                  const SizedBox(height: 20),
                  Padding(
                    padding: const EdgeInsets.only(top: 12),
                    child: Text(
                      'FOOD STATE · ${plan.foodState}',
                      style: const TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w800,
                        color: AppColors.muted,
                      ),
                    ),
                  ),
                  const SizedBox(height: 14),
                  const Text(
                    'WHAT YOU ARE DOING',
                    style: TextStyle(
                      color: AppColors.muted,
                      fontSize: 11,
                      fontWeight: FontWeight.w900,
                      letterSpacing: 1.1,
                    ),
                  ),
                  const SizedBox(height: 5),
                  Text(
                    plan.whatYouAreDoing,
                    style: Theme.of(context).textTheme.titleLarge?.copyWith(
                      fontSize: 20,
                      fontWeight: FontWeight.w900,
                      height: 1.35,
                    ),
                  ),
                  const SizedBox(height: 12),

                ],
              ),
            ),
          ],
        ),
      ),
      bottomNavigationBar: SafeArea(
        minimum: const EdgeInsets.all(16),
        child: Row(
          children: [
            Expanded(
              child: OutlinedButton.icon(
                style: OutlinedButton.styleFrom(
                  foregroundColor: const Color(0xFF43251F),
                  side: BorderSide(color: AppColors.ink.withValues(alpha: .35), width: 1),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                  textStyle: const TextStyle(fontWeight: FontWeight.w800),
                  padding: const EdgeInsets.symmetric(vertical: 15),
                ),
                onPressed: _step == 0 ? null : () => _goTo(_step - 1),
                icon: const Icon(Icons.arrow_back),
                label: const Text('Previous step'),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: FilledButton.icon(
                style: FilledButton.styleFrom(
                  backgroundColor: const Color(0xFFC94735),
                  foregroundColor: Colors.white,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(16),
                    side: BorderSide(color: AppColors.ink.withValues(alpha: .35), width: 1),
                  ),
                  elevation: 0,
                  textStyle: const TextStyle(fontWeight: FontWeight.w900),
                  padding: const EdgeInsets.symmetric(vertical: 15),
                ),
                onPressed: () {
                  if (_step < instructions.length - 1) {
                    _goTo(_step + 1);
                    return;
                  }
                  showDialog<void>(
                    context: context,
                    builder: (dialogContext) => AlertDialog(
                      backgroundColor: AppColors.cream,
                      title: const Text('Finish cooking guide?'),
                      content: const Text(
                        'You have reached the last step. Would you like to finish and save this recipe to your cooking history?',
                      ),
                      actions: [
                        TextButton(
                          onPressed: () {
                            Navigator.pop(dialogContext);
                            _justBrowsing();
                          },
                          child: const Text('Just browsing'),
                        ),
                        FilledButton.icon(
                          onPressed: () {
                            Navigator.pop(dialogContext);
                            _completeGuide();
                          },
                          icon: const Icon(Icons.check_circle_outline),
                          label: const Text('Finish cooking'),
                        ),
                      ],
                    ),
                  );
                },
                icon: const Icon(Icons.arrow_forward),
                label: const Text('Next step'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
