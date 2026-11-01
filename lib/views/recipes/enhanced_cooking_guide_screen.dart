
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/theme/app_theme.dart';
import '../../core/services/culinary_tutorial_director.dart';
import '../../core/services/hybrid_cooking_illustration_service.dart';
import '../../core/utils/unit_converter.dart';
import '../../data/models/models.dart';
import '../../data/repositories/smart_pantry_repository.dart';
import '../../viewmodels/viewmodels.dart';
import '../widgets/common_widgets.dart';
import '../widgets/ingredient_thumbnail.dart';
import '../widgets/recipe_image.dart';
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
  late Future<CookingIllustrationResult> _illustrationFuture;

  @override
  void initState() {
    super.initState();
    _recipe = widget.recipe;
    _illustrationFuture = _requestIllustration();
    _refreshRecipeFromSupabase();
  }

  @override
  void dispose() {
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
          _illustrationFuture = _requestIllustration();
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
    setState(() {
      _step = index.clamp(0, _recipe.instructions.length - 1).toInt();
      _illustrationFuture = _requestIllustration();
    });
  }

  Future<CookingIllustrationResult> _requestIllustration() {
    if (_recipe.instructions.isEmpty) {
      return Future.error(StateError('This recipe has no cooking instructions.'));
    }
    final plan = CulinaryTutorialDirector.plan(
      recipe: _recipe,
      stepIndex: _step,
      instruction: _instruction,
      ingredients: _recipe.ingredients,
    );
    return HybridCookingIllustrationService.instance.generate(
      recipe: _recipe,
      stepIndex: _step,
      instruction: _instruction,
      plan: plan,
    );
  }

  String _normaliseIngredient(String value) => value
      .toLowerCase()
      .replaceAll(RegExp(r'[^a-z0-9 ]'), ' ')
      .replaceAll(RegExp(r'\s+'), ' ')
      .trim();

  bool _stepMentionsIngredient(String instruction, String rawName) {
    final name = _normaliseIngredient(rawName);
    if (name.isEmpty) return false;
    final escaped = RegExp.escape(name).replaceAll(r'\ ', r'\s+');
    // Match common singular/plural recipe wording (onion/onions, noodle/noodles)
    // without matching a short ingredient name inside an unrelated word.
    final pluralAware = escaped.endsWith('s')
        ? escaped
        : '${escaped}s?';
    if (RegExp(r'\b' + pluralAware + r'\b').hasMatch(instruction)) {
      return true;
    }

    const aliases = <String, List<String>>{
      'scallion': ['spring onion', 'green onion'],
      'spring onion': ['scallion', 'green onion'],
      'green onion': ['scallion', 'spring onion'],
      'cilantro': ['coriander'],
      'coriander': ['cilantro'],
      'capsicum': ['bell pepper'],
      'bell pepper': ['capsicum'],
      'aubergine': ['eggplant'],
      'eggplant': ['aubergine'],
      'prawn': ['shrimp'],
      'shrimp': ['prawn'],
      'courgette': ['zucchini'],
      'zucchini': ['courgette'],
    };
    final candidates = aliases[name] ?? const <String>[];
    return candidates.any((alias) {
      final aliasPattern = RegExp.escape(alias).replaceAll(r'\\ ', r'\\s+');
      return RegExp(r'\b' + aliasPattern + r's?\b').hasMatch(instruction);
    });
  }

  List<RecipeIngredient> get _mentionedIngredients {
    final instruction = _normaliseIngredient(_instruction);
    final matches = _recipe.ingredients.where((ingredient) {
      return _stepMentionsIngredient(instruction, ingredient.name);
    }).toList()
      ..sort((a, b) => b.name.length.compareTo(a.name.length));
    if (matches.isNotEmpty) return matches.take(5).toList();

    // Never attach an unrelated ingredient just to fill the illustration.
    // If a step uses a pronoun or ambiguous wording, omit ingredient chips.
    return const <RecipeIngredient>[];
  }

  Future<void> _deductPantryIngredients() async {
    final pantry = context.read<PantryViewModel>();
    await pantry.load();
    var deducted = 0;
    for (final ingredient in _recipe.ingredients) {
      final required = ingredient.quantity;
      if (required <= 0) continue;
      final index = pantry.items.indexWhere((item) =>
          item.name.trim().toLowerCase() == ingredient.name.trim().toLowerCase() &&
          UnitConverter.isCompatible(item.unit, ingredient.unit));
      if (index < 0) continue;
      final item = pantry.items[index];
      final remainingBase = UnitConverter.toBase(item.quantity, item.unit) -
          UnitConverter.toBase(required, ingredient.unit);
      final remaining = remainingBase / UnitConverter.toBase(1, item.unit);
      if (remainingBase <= 0) {
        await pantry.delete(item.id);
      } else {
        await pantry.save(
          PantryItem(
            id: item.id,
            userId: item.userId,
            pantryId: item.pantryId,
            ingredientId: item.ingredientId,
            name: item.name,
            quantity: remaining,
            unit: item.unit,
            purchaseDate: item.purchaseDate,
            expiryDate: item.expiryDate,
            category: item.category,
            brand: item.brand,
            remark: item.remark,
            lowStockThreshold: item.lowStockThreshold,
            source: item.source,
          ),
          isNew: false,
        );
      }
      deducted++;
    }
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            deducted == 0
                ? 'No matching pantry quantities were changed.'
                : 'Updated pantry quantities for $deducted ingredient(s).',
          ),
        ),
      );
    }
  }

  Future<void> _completeGuide() async {
    final history = context.read<CookingHistoryViewModel>();
    final saved = await history.recordCompleted(_recipe);
    if (!mounted) return;
    if (!saved) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(history.error ?? 'Could not save this recipe to your cooking history.'),
        ),
      );
      return;
    }
    await _deductPantryIngredients();
    if (mounted) Navigator.pop(context);
  }

  void _justBrowsing() {
    Navigator.pop(context);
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
          'Step ${_step + 1} of ${instructions.length}',
          style: const TextStyle(color: Color(0xFF43251F), fontWeight: FontWeight.w900),
        ),
        actions: [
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
                  if (_recipe.imageUrl != null && _recipe.imageUrl!.trim().isNotEmpty) ...[
                    Container(
                      margin: const EdgeInsets.only(bottom: 14),
                      height: 150,
                      width: double.infinity,
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(20),
                        border: Border.all(color: AppColors.ink.withValues(alpha: .2), width: 1.5),
                        boxShadow: const [
                          BoxShadow(color: AppColors.peach, offset: Offset(2, 3), blurRadius: 0),
                        ],
                      ),
                      clipBehavior: Clip.antiAlias,
                      child: Stack(
                        children: [
                          RecipeImage(
                            title: _recipe.title,
                            imageUrl: _recipe.imageUrl,
                            width: double.infinity,
                            height: 150,
                            fit: BoxFit.cover,
                          ),
                          Positioned(
                            bottom: 8,
                            left: 12,
                            right: 12,
                            child: Container(
                              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                              decoration: BoxDecoration(
                                color: Colors.black.withValues(alpha: .65),
                                borderRadius: BorderRadius.circular(10),
                              ),
                              child: Text(
                                _recipe.title,
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontWeight: FontWeight.w800,
                                  fontSize: 13,
                                ),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                  const SizedBox(height: 4),
                  Text(
                    plan.title,
                    style: Theme.of(context).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w900, color: AppColors.ink),
                  ),
                  const SizedBox(height: 6),
                  Text(plan.technique, style: const TextStyle(fontSize: 10, fontWeight: FontWeight.w900, letterSpacing: .9, color: AppColors.muted)),
                  const SizedBox(height: 10),
                  SizedBox(
                    width: double.infinity,
                    height: 330,
                    child: FutureBuilder<CookingIllustrationResult>(
                      future: _illustrationFuture,
                      builder: (context, snapshot) {
                        if (snapshot.connectionState != ConnectionState.done) {
                          return const Center(
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                CircularProgressIndicator(),
                                SizedBox(height: 12),
                                Text('Creating the step illustration…'),
                              ],
                            ),
                          );
                        }
                        if (snapshot.hasError || !snapshot.hasData) {
                          return Container(
                            alignment: Alignment.center,
                            padding: const EdgeInsets.all(20),
                            decoration: BoxDecoration(
                              color: AppColors.paper,
                              borderRadius: BorderRadius.circular(18),
                              border: Border.all(color: AppColors.ink.withValues(alpha: .18)),
                            ),
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                const Icon(Icons.image_not_supported_outlined, size: 38),
                                const SizedBox(height: 10),
                                const Text(
                                  'This step illustration could not be verified. Your recipe instruction is still available below.',
                                  textAlign: TextAlign.center,
                                ),
                                if (snapshot.error != null) ...[
                                  const SizedBox(height: 8),
                                  Text(
                                    snapshot.error.toString().replaceFirst('Exception: ', ''),
                                    maxLines: 5,
                                    overflow: TextOverflow.ellipsis,
                                    textAlign: TextAlign.center,
                                    style: const TextStyle(
                                      color: AppColors.muted,
                                      fontSize: 11,
                                      height: 1.35,
                                    ),
                                  ),
                                ],
                                const SizedBox(height: 12),
                                OutlinedButton.icon(
                                  onPressed: () => setState(() {
                                    _illustrationFuture = _requestIllustration();
                                  }),
                                  icon: const Icon(Icons.refresh),
                                  label: const Text('Try illustration again'),
                                ),
                              ],
                            ),
                          );
                        }
                        return Image.memory(
                          snapshot.data!.imageBytes,
                          fit: BoxFit.contain,
                          gaplessPlayback: true,
                          errorBuilder: (_, __, ___) => const Center(
                            child: Text('The generated illustration could not be displayed. Please retry.'),
                          ),
                        );
                      },
                    ),
                  ),
                  const SizedBox(height: 20),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
                    decoration: BoxDecoration(
                      color: AppColors.paper,
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(color: AppColors.ink.withValues(alpha: .18)),
                    ),
                    child: Row(children: [
                      const Icon(Icons.visibility_outlined, size: 18, color: AppColors.primary),
                      const SizedBox(width: 8),
                      Expanded(
                        child: FutureBuilder<CookingIllustrationResult?>(
                          future: _illustrationFuture,
                          builder: (context, snapshot) {
                            final scene = snapshot.data;
                            final focus = scene == null ||
                                    scene.actionDescription.isEmpty
                                ? plan.technique
                                : scene.actionDescription.toUpperCase();
                            return Text(
                              'ILLUSTRATION FOCUS · $focus',
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontSize: 10,
                                fontWeight: FontWeight.w900,
                                letterSpacing: .7,
                              ),
                            );
                          },
                        ),
                      ),
                    ]),
                  ),
                  FutureBuilder<CookingIllustrationResult?>(
                    future: _illustrationFuture,
                    builder: (context, snapshot) {
                      final scene = snapshot.data;
                      if (scene == null) return const SizedBox.shrink();
                      final states = scene.ingredientStateChanges;
                      final before = scene.startingFoodState;
                      final after = scene.endingFoodState;
                      final cue = scene.completionCue;
                      if (states.isEmpty && before.isEmpty && after.isEmpty && cue.isEmpty) {
                        return const SizedBox.shrink();
                      }
                      return Padding(
                        padding: const EdgeInsets.only(top: 12),
                        child: Container(
                          width: double.infinity,
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            color: AppColors.paper,
                            borderRadius: BorderRadius.circular(14),
                            border: Border.all(color: AppColors.ink.withValues(alpha: .14)),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Text(
                                'FOOD STATE · BEFORE → AFTER',
                                style: TextStyle(fontSize: 10, fontWeight: FontWeight.w900, letterSpacing: .7),
                              ),
                              if (before.isNotEmpty || after.isNotEmpty) ...[
                                const SizedBox(height: 7),
                                Text(
                                  '${before.isEmpty ? 'Starting state not specified' : before}  →  ${after.isEmpty ? 'Final state not specified' : after}',
                                  style: const TextStyle(fontSize: 12, height: 1.35, fontWeight: FontWeight.w600),
                                ),
                              ],
                              if (states.isNotEmpty) ...[
                                const SizedBox(height: 9),
                                for (final item in states)
                                  Padding(
                                    padding: const EdgeInsets.only(bottom: 5),
                                    child: Row(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      children: [
                                        const Icon(Icons.restaurant_outlined, size: 14, color: AppColors.primary),
                                        const SizedBox(width: 6),
                                        Expanded(
                                          child: Text(
                                            '${item['name']}: ${item['state']}${item['quantity'] == null ? '' : ' · ${item['quantity']}'}',
                                            style: const TextStyle(fontSize: 11, height: 1.3),
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                              ],
                              if (cue.isNotEmpty) ...[
                                const SizedBox(height: 5),
                                Text(
                                  'READY WHEN · $cue',
                                  style: const TextStyle(fontSize: 10, height: 1.3, fontWeight: FontWeight.w800, color: AppColors.primary),
                                ),
                              ],
                            ],
                          ),
                        ),
                      );
                    },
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
                  const SizedBox(height: 18),
                  const Text(
                    'HOW TO DO IT',
                    style: TextStyle(
                      color: AppColors.muted,
                      fontSize: 11,
                      fontWeight: FontWeight.w900,
                      letterSpacing: 1.1,
                    ),
                  ),
                  const SizedBox(height: 7),
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: AppColors.paper,
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(color: AppColors.ink.withValues(alpha: .14)),
                    ),
                    child: Text(
                      plan.howTo,
                      style: const TextStyle(fontSize: 14, height: 1.5, fontWeight: FontWeight.w600),
                    ),
                  ),
                  if (plan.completionCue.isNotEmpty) ...[
                    const SizedBox(height: 10),
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Icon(Icons.check_circle_outline, size: 17, color: AppColors.green),
                        const SizedBox(width: 7),
                        Expanded(
                          child: Text(
                            'READY WHEN · ${plan.completionCue}',
                            style: const TextStyle(fontSize: 12, height: 1.4, fontWeight: FontWeight.w700),
                          ),
                        ),
                      ],
                    ),
                  ],
                  if (plan.safetyNote != null) ...[
                    const SizedBox(height: 10),
                    Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(color: AppColors.peach.withValues(alpha: .35), borderRadius: BorderRadius.circular(14)),
                      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        const Icon(Icons.health_and_safety_outlined, size: 18, color: AppColors.primary),
                        const SizedBox(width: 8),
                        Expanded(child: Text(plan.safetyNote!, style: const TextStyle(fontSize: 12, height: 1.35))),
                      ]),
                    ),
                  ],
                  if (plan.tools.isNotEmpty) ...[
                    const SizedBox(height: 18),
                    const Text('TOOLS FOR THIS STEP', style: TextStyle(fontWeight: FontWeight.w900, fontSize: 11, letterSpacing: .5)),
                    const SizedBox(height: 8),
                    Wrap(spacing: 7, runSpacing: 7, children: plan.tools.map((tool) => Chip(visualDensity: VisualDensity.compact, avatar: const Icon(Icons.kitchen_outlined, size: 15), label: Text(tool), backgroundColor: AppColors.paper, side: BorderSide(color: AppColors.ink.withValues(alpha: .14)))).toList()),
                  ],
                  if (mentioned.isEmpty) ...[
                    const SizedBox(height: 14),
                    const Text(
                      'This step continues with ingredients prepared earlier in the recipe.',
                      style: TextStyle(color: AppColors.muted, fontSize: 12, height: 1.4),
                    ),
                  ],
                  if (mentioned.isNotEmpty) ...[
                    const SizedBox(height: 18),
                    const Text('INGREDIENTS USED IN THIS STEP', style: TextStyle(fontWeight: FontWeight.w900, fontSize: 11, letterSpacing: .5)),
                    const SizedBox(height: 8),
                    for (final ingredient in mentioned)
                      Container(
                        margin: const EdgeInsets.only(bottom: 8),
                        padding: const EdgeInsets.all(9),
                        decoration: BoxDecoration(
                          color: AppColors.paper,
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(color: AppColors.ink.withValues(alpha: .14), width: 1),
                        ),
                        child: Row(
                          children: [
                            IngredientThumbnail(name: ingredient.name, size: 46, borderRadius: 10),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(ingredient.name, maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w800)),
                                  const SizedBox(height: 2),
                                  Text('${quantityLabel(ingredient.quantity)} ${ingredient.unit}', style: const TextStyle(color: AppColors.muted, fontSize: 12)),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                  ],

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
                          label: const Text('Finish step'),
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
