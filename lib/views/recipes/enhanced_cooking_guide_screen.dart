import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/theme/app_theme.dart';
import '../../core/utils/unit_converter.dart';
import '../../data/models/models.dart';
import '../../viewmodels/viewmodels.dart';
import '../widgets/ingredient_thumbnail.dart';
import 'cooking_guide_screen.dart';

class EnhancedCookingGuideScreen extends StatefulWidget {
  const EnhancedCookingGuideScreen({required this.recipe, super.key});

  final Recipe recipe;

  @override
  State<EnhancedCookingGuideScreen> createState() =>
      _EnhancedCookingGuideScreenState();
}

class _EnhancedCookingGuideScreenState extends State<EnhancedCookingGuideScreen>
    with SingleTickerProviderStateMixin {
  late final AnimationController _animation;

  Timer? _actionTimer;
  int _step = 0;
  int _actionIndex = 0;
  @override
  void initState() {
    super.initState();
    _animation = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1800),
    )..repeat(reverse: true);
    _actionTimer = Timer.periodic(const Duration(milliseconds: 2600), (_) {
      if (!mounted ||
          widget.recipe.instructions.isEmpty ||
          MediaQuery.disableAnimationsOf(context)) {
        return;
      }
      // Cycle through every action detected in this instruction, like a short
      // game animation sequence, rather than looping one frozen pose forever.
      final actions = _actions;
      if (actions.length > 1) {
        setState(() {
          _actionIndex = (_actionIndex + 1) % actions.length;
        });
      }
      _animation
        ..reset()
        ..forward();
    });
  }

  @override
  void dispose() {
    _animation.dispose();
    _actionTimer?.cancel();
    super.dispose();
  }

  String get _instruction => widget.recipe.instructions[_step];
  List<CookingAction> get _actions =>
      CookingActionDetector.detectAll(_instruction);
  CookingAction get _action => _actions.isEmpty
      ? CookingAction.prepare
      : _actions[_actionIndex.clamp(0, _actions.length - 1)];

  void _goTo(int index) {
    if (widget.recipe.instructions.isEmpty) return;
    setState(() {
      _step = index.clamp(0, widget.recipe.instructions.length - 1).toInt();
      _actionIndex = 0;
    });
    _animation
      ..reset()
      ..repeat(reverse: true);
  }

  List<RecipeIngredient> get _mentionedIngredients {
    final instruction = _instruction.toLowerCase();
    return widget.recipe.ingredients
        .where((ingredient) {
          final name = ingredient.name.trim().toLowerCase();
          if (name.isEmpty) return false;
          return instruction.contains(name) ||
              name.split(' ').any(
                (part) => part.length >= 4 && instruction.contains(part),
              );
        })
        .take(5)
        .toList();
  }

  String _ingredientEmoji(String name) {
    final value = name.toLowerCase();
    if (value.contains('tomato')) return '🍅';
    if (value.contains('carrot')) return '🥕';
    if (value.contains('onion')) return '🧅';
    if (value.contains('garlic')) return '🧄';
    if (value.contains('broccoli')) return '🥦';
    if (value.contains('mushroom')) return '🍄';
    if (value.contains('potato')) return '🥔';
    if (value.contains('chicken')) return '🐔';
    if (value.contains('beef')) return '🥩';
    if (value.contains('pork')) return '🥩';
    if (value.contains('fish')) return '🐟';
    if (value.contains('prawn') || value.contains('shrimp')) return '🦐';
    if (value.contains('egg')) return '🥚';
    if (value.contains('rice')) return '🍚';
    if (value.contains('noodle')) return '🍜';
    if (value.contains('bread')) return '🍞';
    if (value.contains('milk')) return '🥛';
    return '🥘';
  }

  String _actionHeading(CookingAction action) => switch (action) {
    CookingAction.crackEgg => 'Crack the eggs',
    CookingAction.season => 'Season the ingredients',
    CookingAction.fry => 'Cook in the pan',
    CookingAction.chop => 'Cut the ingredients',
    CookingAction.mix => 'Mix everything together',
    CookingAction.pour => 'Add the ingredients',
    CookingAction.boil => 'Bring to a boil',
    CookingAction.bake => 'Bake until ready',
    CookingAction.steam => 'Steam until cooked',
    CookingAction.wash => 'Wash the ingredients',
    CookingAction.serve => 'Serve the dish',
    CookingAction.prepare => 'Prepare the ingredients',
  };

  String _guidance(CookingAction action) => switch (action) {
    CookingAction.crackEgg =>
      'Crack on a flat surface, open over the bowl and check for shell pieces.',
    CookingAction.season =>
      'Add seasoning gradually, distribute it evenly, then taste before adding more.',
    CookingAction.fry =>
      'Keep the pan at the required heat and watch the colour change shown in the animation.',
    CookingAction.chop =>
      'Use a stable board, curl your fingertips back and make even cuts.',
    CookingAction.mix =>
      'Move around the full bowl so ingredients combine evenly, including the bottom.',
    CookingAction.pour =>
      'Pour gradually and watch the amount so the mixture does not become too wet.',
    CookingAction.boil =>
      'Watch the bubbles and reduce the heat if the instruction calls for a simmer.',
    CookingAction.bake =>
      'Preheat first when required and avoid opening the oven repeatedly while cooking.',
    CookingAction.steam =>
      'Keep enough water below the steamer and avoid lifting the lid too often.',
    CookingAction.wash =>
      'Rinse thoroughly and drain excess water before moving to the next step.',
    CookingAction.serve =>
      'Plate carefully, add the final garnish and check the serving temperature.',
    CookingAction.prepare =>
      'Read the full instruction first, prepare the needed ingredients, then complete the action.',
  };

  Future<void> _deductPantryIngredients() async {
    final pantry = context.read<PantryViewModel>();
    await pantry.load();
    var deducted = 0;
    for (final ingredient in widget.recipe.ingredients) {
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
    final saved = await history.recordCompleted(widget.recipe);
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
    final instructions = widget.recipe.instructions;
    if (instructions.isEmpty) {
      return Scaffold(
        appBar: AppBar(title: const Text('Cooking Guide')),
        body: const Center(child: Text('No cooking steps are available.')),
      );
    }

    final mentioned = _mentionedIngredients;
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
                  AnimatedBuilder(
                    animation: _animation,
                    builder: (context, _) => SizedBox(
                      width: double.infinity,
                      height: 300,
                      child: CustomPaint(
                        painter: CookingActionPainter(
                          progress: _animation.value,
                          action: _action,
                          instruction: _instruction,
                          ingredientName: mentioned.isEmpty ? null : mentioned.first.name,
                          ingredientQuantity: mentioned.isEmpty ? null : mentioned.first.quantity,
                          ingredientUnit: mentioned.isEmpty ? null : mentioned.first.unit,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 20),
                  Text(
                    _instruction,
                    style: Theme.of(context).textTheme.titleLarge?.copyWith(
                      fontSize: 20,
                      fontWeight: FontWeight.w900,
                      height: 1.35,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    _guidance(_action),
                    style: const TextStyle(color: AppColors.muted, height: 1.45),
                  ),
                  if (mentioned.isNotEmpty) ...[
                    const SizedBox(height: 18),
                    const Text('Ingredients used in this step', style: TextStyle(fontWeight: FontWeight.w900)),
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
          children: _step == instructions.length - 1
              ? [
                  Expanded(
                    child: OutlinedButton.icon(
                      style: OutlinedButton.styleFrom(
                        foregroundColor: const Color(0xFF43251F),
                        side: const BorderSide(color: Color(0xFF43251F), width: 1.5),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                        textStyle: const TextStyle(fontWeight: FontWeight.w800),
                        padding: const EdgeInsets.symmetric(vertical: 15),
                      ),
                      onPressed: _justBrowsing,
                      icon: const Icon(Icons.visibility_outlined),
                      label: const Text('Just browsing'),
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
                          side: const BorderSide(color: AppColors.ink, width: 1.6),
                        ),
                        elevation: 0,
                        textStyle: const TextStyle(fontWeight: FontWeight.w900),
                        padding: const EdgeInsets.symmetric(vertical: 15),
                      ),
                      onPressed: _completeGuide,
                      icon: const Icon(Icons.check_circle_outline),
                      label: const Text('Finish step'),
                    ),
                  ),
                ]
              : [
                  Expanded(
                    child: OutlinedButton.icon(
                      style: OutlinedButton.styleFrom(
                        foregroundColor: const Color(0xFF43251F),
                        side: const BorderSide(color: Color(0xFF43251F), width: 1.5),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                        textStyle: const TextStyle(fontWeight: FontWeight.w800),
                        padding: const EdgeInsets.symmetric(vertical: 15),
                      ),
                      onPressed: _step == 0 ? null : () => _goTo(_step - 1),
                      icon: const Icon(Icons.arrow_back),
                      label: const Text('Previous'),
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
                          side: const BorderSide(color: AppColors.ink, width: 1.6),
                        ),
                        elevation: 0,
                        textStyle: const TextStyle(fontWeight: FontWeight.w900),
                        padding: const EdgeInsets.symmetric(vertical: 15),
                      ),
                      onPressed: () => _goTo(_step + 1),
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
