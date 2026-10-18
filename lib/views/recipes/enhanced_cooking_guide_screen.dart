import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/theme/app_theme.dart';
import '../../core/utils/unit_converter.dart';
import '../../data/models/models.dart';
import '../../viewmodels/viewmodels.dart';
import '../widgets/common_widgets.dart';
import '../widgets/ingredient_thumbnail.dart';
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

  String get _instruction => widget.recipe.instructions[_step];
  CookingAction get _action => CookingActionDetector.detect(_instruction);

  void _goTo(int index) {
    if (widget.recipe.instructions.isEmpty) return;
    setState(() {
      _step = index.clamp(0, widget.recipe.instructions.length - 1).toInt();
    });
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

  String _guidance(CookingAction action) => switch (action) {
    CookingAction.crackEgg =>
      'Crack on a flat surface, open over the bowl and check for shell pieces.',
    CookingAction.season =>
      'Add seasoning gradually, distribute it evenly, then taste before adding more.',
    CookingAction.fry =>
      'Keep the pan at the required heat and watch the colour change shown in the illustration.',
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

  bool _stepDialogOpen = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _showStepDialog();
    });
  }

  Future<void> _showStepDialog() async {
    if (!mounted || _stepDialogOpen || widget.recipe.instructions.isEmpty) return;
    _stepDialogOpen = true;
    final instructions = widget.recipe.instructions;
    final mentioned = _mentionedIngredients;
    final isLastStep = _step >= instructions.length - 1;
    var advanceToNextStep = false;
    var finishRecipe = false;

    await showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (dialogContext) => Dialog(
        backgroundColor: AppColors.cream,
        insetPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 20),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 520, maxHeight: 760),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 18, 20, 10),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            'Step ${_step + 1} of ${instructions.length}',
                            style: const TextStyle(
                              color: Color(0xFF43251F),
                              fontSize: 18,
                              fontWeight: FontWeight.w900,
                            ),
                          ),
                        ),
                        IconButton(
                          tooltip: 'Just browse',
                          onPressed: () {
                            Navigator.pop(dialogContext);
                            _justBrowsing();
                          },
                          icon: const Icon(Icons.close),
                        ),
                      ],
                    ),
                    ClipRRect(
                      borderRadius: BorderRadius.circular(20),
                      child: LinearProgressIndicator(
                        value: (_step + 1) / instructions.length,
                        minHeight: 7,
                        backgroundColor: AppColors.peach,
                        color: AppColors.green,
                      ),
                    ),
                  ],
                ),
              ),
              Flexible(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.fromLTRB(20, 4, 20, 12),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      SizedBox(
                        width: double.infinity,
                        height: 240,
                        child: CustomPaint(
                          painter: CookingActionPainter(
                            progress: 0,
                            action: _action,
                            instruction: _instruction,
                            ingredientName: mentioned.isEmpty
                                ? null
                                : mentioned.map((ingredient) => ingredient.name).join(', '),
                            ingredientQuantity: mentioned.isEmpty ? null : mentioned.first.quantity,
                            ingredientUnit: mentioned.isEmpty ? null : mentioned.first.unit,
                          ),
                        ),
                      ),
                      const SizedBox(height: 12),
                      Text(
                        _instruction,
                        style: Theme.of(context).textTheme.titleLarge?.copyWith(
                          color: const Color(0xFF43251F),
                          fontSize: 19,
                          fontWeight: FontWeight.w900,
                          height: 1.3,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        _guidance(_action),
                        style: const TextStyle(color: AppColors.muted, height: 1.4),
                      ),
                      if (mentioned.isNotEmpty) ...[
                        const SizedBox(height: 16),
                        const Text(
                          'Ingredients used in this step',
                          style: TextStyle(fontWeight: FontWeight.w900),
                        ),
                        const SizedBox(height: 8),
                        for (final ingredient in mentioned)
                          Container(
                            margin: const EdgeInsets.only(bottom: 7),
                            padding: const EdgeInsets.all(8),
                            decoration: BoxDecoration(
                              color: AppColors.paper,
                              borderRadius: BorderRadius.circular(13),
                            ),
                            child: Row(
                              children: [
                                IngredientThumbnail(
                                  name: ingredient.name,
                                  size: 42,
                                  borderRadius: 10,
                                ),
                                const SizedBox(width: 10),
                                Expanded(
                                  child: Text(
                                    ingredient.name,
                                    maxLines: 2,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(fontWeight: FontWeight.w800),
                                  ),
                                ),
                                const SizedBox(width: 8),
                                Text(
                                  '${quantityLabel(ingredient.quantity)} ${ingredient.unit}',
                                  style: const TextStyle(
                                    color: AppColors.muted,
                                    fontSize: 12,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ],
                            ),
                          ),
                      ],
                    ],
                  ),
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 8, 20, 18),
                child: Row(
                  children: [
                    Expanded(
                      child: OutlinedButton(
                        style: OutlinedButton.styleFrom(
                          foregroundColor: const Color(0xFF43251F),
                          side: BorderSide(color: AppColors.ink.withValues(alpha: .28)),
                          padding: const EdgeInsets.symmetric(vertical: 14),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(15),
                          ),
                        ),
                        onPressed: () {
                          Navigator.pop(dialogContext);
                          _justBrowsing();
                        },
                        child: const Text('Just browse'),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: FilledButton.icon(
                        style: FilledButton.styleFrom(
                          backgroundColor: const Color(0xFFC94735),
                          foregroundColor: Colors.white,
                          padding: const EdgeInsets.symmetric(vertical: 14),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(15),
                          ),
                        ),
                        onPressed: () {
                          finishRecipe = isLastStep;
                          advanceToNextStep = !isLastStep;
                          Navigator.pop(dialogContext);
                        },
                        icon: Icon(isLastStep ? Icons.check_circle_outline : Icons.done),
                        label: const Text('Finish step'),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
    _stepDialogOpen = false;
    if (!mounted) return;
    if (finishRecipe) {
      await _completeGuide();
    } else if (advanceToNextStep) {
      _goTo(_step + 1);
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _showStepDialog();
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final instructions = widget.recipe.instructions;
    if (instructions.isEmpty) {
      return Scaffold(
        backgroundColor: AppColors.cream,
        appBar: AppBar(
          backgroundColor: AppColors.cream,
          title: const Text('Cooking Guide'),
        ),
        body: const Center(child: Text('No cooking steps are available.')),
      );
    }

    return Scaffold(
      backgroundColor: AppColors.cream,
      appBar: AppBar(
        backgroundColor: AppColors.cream,
        surfaceTintColor: Colors.transparent,
        title: const Text(
          'Cooking Guide',
          style: TextStyle(color: Color(0xFF43251F), fontWeight: FontWeight.w900),
        ),
      ),
      body: Center(
        child: Padding(
          padding: const EdgeInsets.all(28),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.menu_book_rounded, size: 58, color: Color(0xFFC94735)),
              const SizedBox(height: 16),
              Text(
                widget.recipe.name,
                textAlign: TextAlign.center,
                style: const TextStyle(
                  color: Color(0xFF43251F),
                  fontSize: 23,
                  fontWeight: FontWeight.w900,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                '${instructions.length} illustrated cooking steps',
                style: const TextStyle(color: AppColors.muted),
              ),
              const SizedBox(height: 22),
              FilledButton.icon(
                onPressed: _showStepDialog,
                icon: const Icon(Icons.play_arrow_rounded),
                label: const Text('Open cooking steps'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
