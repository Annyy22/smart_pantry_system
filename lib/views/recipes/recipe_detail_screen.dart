import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:share_plus/share_plus.dart';

import '../../core/theme/app_theme.dart';
import '../../data/models/models.dart';
import '../../viewmodels/viewmodels.dart';
import '../widgets/common_widgets.dart';
import 'cooking_guide_screen.dart';

class RecipeDetailScreen extends StatefulWidget {
  const RecipeDetailScreen({required this.recipe, super.key});
  final Recipe recipe;

  @override
  State<RecipeDetailScreen> createState() => _RecipeDetailScreenState();
}

class _RecipeDetailScreenState extends State<RecipeDetailScreen> {
  Recipe? _loadedRecipe;
  late double _servings;

  Recipe get _recipe => _loadedRecipe ?? widget.recipe;
  double get _scale =>
      _recipe.baseServings <= 0 ? 1 : _servings / _recipe.baseServings;

  @override
  void initState() {
    super.initState();
    _servings = widget.recipe.baseServings;
    WidgetsBinding.instance.addPostFrameCallback((_) => _loadDetails());
  }

  Future<void> _loadDetails() async {
    final detail = await context.read<RecipeViewModel>().loadDetails(widget.recipe.id);
    if (!mounted || detail == null) return;
    setState(() {
      _loadedRecipe = detail;
      _servings = detail.baseServings;
    });
  }

  Future<void> _shareRecipe() async {
    final recipe = _recipe;
    final buffer = StringBuffer()
      ..writeln(recipe.title)
      ..writeln()
      ..writeln(
        recipe.description.isEmpty
            ? 'Shared from Smart Pantry.'
            : recipe.description,
      )
      ..writeln()
      ..writeln('Servings: ${_servings.toInt()}')
      ..writeln('Time: ${recipe.prepTime + recipe.cookTime} min')
      ..writeln('Difficulty: ${recipe.difficulty}')
      ..writeln()
      ..writeln('Ingredients:');

    for (final ingredient in recipe.ingredients) {
      buffer.writeln(
        '- ${quantityLabel(ingredient.quantity * _scale)} '
        '${ingredient.unit} ${ingredient.name}',
      );
    }

    if (recipe.instructions.isNotEmpty) {
      buffer
        ..writeln()
        ..writeln('Instructions:');
      for (final entry in recipe.instructions.indexed) {
        buffer.writeln('${entry.$1 + 1}. ${entry.$2}');
      }
    }

    await SharePlus.instance.share(
      ShareParams(
        subject: recipe.title,
        text: buffer.toString().trim(),
      ),
    );
  }

  Future<void> _confirmCooking() async {
    // Keep the dialog's portion selector inside the dialog state. Updating the
    // page State alone does not rebuild an already-open dialog route.
    var selectedServings = _servings < 1 ? 1.0 : _servings;
    final confirmedServings = await showDialog<double>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (dialogContext, setDialogState) => AlertDialog(
          title: const Text('Confirm Portion Size'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Text(
                'Choose how many servings you cooked. Pantry quantities will be deducted using this portion size.',
              ),
              const SizedBox(height: 20),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                decoration: BoxDecoration(
                  color: const Color(0xFFFFF2EA),
                  borderRadius: BorderRadius.circular(18),
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    IconButton.filledTonal(
                      onPressed: selectedServings <= 1
                          ? null
                          : () => setDialogState(() => selectedServings -= 1),
                      icon: const Icon(Icons.remove),
                    ),
                    SizedBox(
                      width: 112,
                      child: Column(
                        children: [
                          Text(
                            '${selectedServings.toInt()}',
                            style: const TextStyle(
                              fontWeight: FontWeight.w900,
                              fontSize: 28,
                            ),
                          ),
                          Text(
                            selectedServings == 1 ? 'serving' : 'servings',
                            style: const TextStyle(color: AppColors.muted),
                          ),
                        ],
                      ),
                    ),
                    IconButton.filledTonal(
                      onPressed: () =>
                          setDialogState(() => selectedServings += 1),
                      icon: const Icon(Icons.add),
                    ),
                  ],
                ),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext),
              child: const Text('Not yet'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(dialogContext, selectedServings),
              child: const Text('I cooked this'),
            ),
          ],
        ),
      ),
    );

    if (confirmedServings == null || !mounted) return;
    setState(() => _servings = confirmedServings);

    final vm = context.read<RecipeViewModel>();
    final ok = await vm.confirmCooking(_recipe, confirmedServings);
    if (!mounted) return;
    if (ok) {
      await Future.wait([
        context.read<PantryViewModel>().load(),
        context.read<ShoppingViewModel>().load(),
      ]);

      // Cooking history is supplementary to the recipe detail route. A missing
      // provider must never prevent the user from viewing or confirming a recipe.
      try {
        await context.read<CookingHistoryViewModel>().load();
      } catch (_) {
        // The history screen reloads itself when opened.
      }

      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Cooking confirmed for ${confirmedServings.toInt()} ${confirmedServings == 1 ? 'serving' : 'servings'}. Pantry quantities and shortages were updated.',
          ),
        ),
      );
    } else {
      showError(context, vm.error);
    }
  }

  Future<void> _addMissingToShoppingList() async {
    final vm = context.read<RecipeViewModel>();
    final added = await vm.addMissingToShoppingList(_recipe, _servings);
    if (!mounted) return;
    if (added == null) {
      showError(context, vm.error);
      return;
    }
    await context.read<ShoppingViewModel>().load();
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          added == 0
              ? 'You already have enough ingredients for this recipe.'
              : '$added missing ingredient${added == 1 ? '' : 's'} added to the shopping list.',
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final recipe = _recipe;
    final loading = context.watch<RecipeViewModel>().isLoading;
    final insight = context.watch<RecipeViewModel>().insightFor(recipe);
    return Scaffold(
      appBar: AppBar(
        title: const Text('Recipe details'),
        actions: [
          IconButton(
            tooltip: 'Share recipe',
            onPressed: loading ? null : _shareRecipe,
            icon: const Icon(Icons.share_outlined),
          ),
        ],
      ),
      body: Column(
        children: [
          if (loading) const LinearProgressIndicator(minHeight: 2),
          Expanded(
            child: ListView(
              padding: const EdgeInsets.only(bottom: 110),
              children: [
                Container(
                  height: 230,
                  decoration: const BoxDecoration(
                    gradient: LinearGradient(
                      colors: [Color(0xFFEFA77E), Color(0xFFFFE9DB)],
                    ),
                  ),
                  child: recipe.imageUrl?.isNotEmpty == true
                      ? Image.network(
                          recipe.imageUrl!,
                          fit: BoxFit.cover,
                          errorBuilder: (_, __, ___) => const Center(
                            child: Icon(
                              Icons.ramen_dining,
                              size: 105,
                              color: AppColors.primary,
                            ),
                          ),
                        )
                      : const Center(
                          child: Icon(
                            Icons.ramen_dining,
                            size: 105,
                            color: AppColors.primary,
                          ),
                        ),
                ),
                Padding(
                  padding: const EdgeInsets.all(20),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        recipe.title,
                        style: Theme.of(context).textTheme.headlineMedium?.copyWith(
                              fontWeight: FontWeight.w800,
                            ),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        recipe.description,
                        style: const TextStyle(
                          color: AppColors.muted,
                          height: 1.4,
                        ),
                      ),
                      const SizedBox(height: 18),
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: [
                          Chip(
                            avatar: const Icon(Icons.schedule, size: 18),
                            label: Text('${recipe.prepTime + recipe.cookTime} min'),
                          ),
                          Chip(
                            avatar: const Icon(
                              Icons.signal_cellular_alt,
                              size: 18,
                            ),
                            label: Text(recipe.difficulty),
                          ),
                          Chip(
                            avatar: const Icon(Icons.people_outline, size: 18),
                            label: Text('${_servings.toInt()} servings'),
                          ),
                          if (recipe.calories != null)
                            Chip(
                              avatar: const Icon(
                                Icons.local_fire_department_outlined,
                                size: 18,
                              ),
                              label: Text('${recipe.calories} kcal'),
                            ),
                          if (recipe.protein != null)
                            Chip(
                              avatar: const Icon(Icons.fitness_center, size: 18),
                              label: Text(
                                '${quantityLabel(recipe.protein! * _scale)} g protein',
                              ),
                            ),
                        ],
                      ),
                      if (insight != null) ...[
                        const SizedBox(height: 16),
                        Card(
                          color: const Color(0xFFE7F3EA),
                          child: Padding(
                            padding: const EdgeInsets.all(16),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  '${insight.score.toStringAsFixed(0)}% personalised match',
                                  style: const TextStyle(
                                    color: AppColors.green,
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),
                                const SizedBox(height: 6),
                                ...insight.reasons.map((reason) => Text('• $reason')),
                              ],
                            ),
                          ),
                        ),
                      ],
                      const SizedBox(height: 24),
                      Row(
                        children: [
                          const Expanded(child: SectionTitle('Ingredients')),
                          IconButton.filledTonal(
                            onPressed: _servings <= 1
                                ? null
                                : () => setState(() => _servings--),
                            icon: const Icon(Icons.remove),
                          ),
                          Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 12),
                            child: Text(
                              '${_servings.toInt()}',
                              style: const TextStyle(fontWeight: FontWeight.w800),
                            ),
                          ),
                          IconButton.filledTonal(
                            onPressed: () => setState(() => _servings++),
                            icon: const Icon(Icons.add),
                          ),
                        ],
                      ),
                      const SizedBox(height: 10),
                      ...recipe.ingredients.map(
                        (ingredient) => Card(
                          child: ListTile(
                            leading: const CircleAvatar(
                              backgroundColor: AppColors.peach,
                              child: Icon(
                                Icons.restaurant,
                                color: AppColors.primary,
                              ),
                            ),
                            title: Text(
                              ingredient.name,
                              style: const TextStyle(fontWeight: FontWeight.w700),
                            ),
                            trailing: Text(
                              '${quantityLabel(ingredient.quantity * _scale)} ${ingredient.unit}',
                              style: const TextStyle(fontWeight: FontWeight.w800),
                            ),
                            subtitle: ingredient.note == null
                                ? null
                                : Text(ingredient.note!),
                          ),
                        ),
                      ),
                      const SizedBox(height: 24),
                      Row(
                        children: [
                          const Expanded(child: SectionTitle('Instructions')),
                          FilledButton.tonalIcon(
                            onPressed: recipe.instructions.isEmpty
                                ? null
                                : () => Navigator.push<void>(
                                      context,
                                      MaterialPageRoute(
                                        builder: (_) =>
                                            CookingGuideScreen(recipe: recipe),
                                      ),
                                    ),
                            icon: const Icon(Icons.animation),
                            label: const Text('Animated Guide'),
                          ),
                        ],
                      ),
                      const SizedBox(height: 10),
                      ...recipe.instructions.indexed.map(
                        (entry) => Padding(
                          padding: const EdgeInsets.only(bottom: 14),
                          child: Card(
                            child: Padding(
                              padding: const EdgeInsets.all(16),
                              child: Row(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  CircleAvatar(
                                    radius: 17,
                                    backgroundColor: AppColors.primary,
                                    foregroundColor: Colors.white,
                                    child: Text(
                                      '${entry.$1 + 1}',
                                      style: const TextStyle(
                                        fontWeight: FontWeight.w800,
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 14),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          'Step ${entry.$1 + 1}',
                                          style: const TextStyle(
                                            fontWeight: FontWeight.w800,
                                            fontSize: 16,
                                          ),
                                        ),
                                        const SizedBox(height: 6),
                                        Text(
                                          entry.$2,
                                          style: const TextStyle(height: 1.5),
                                        ),
                                      ],
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
      bottomNavigationBar: SafeArea(
        minimum: const EdgeInsets.all(16),
        child: Row(
          children: [
            Expanded(
              child: OutlinedButton.icon(
                onPressed: loading ? null : _addMissingToShoppingList,
                icon: const Icon(Icons.add_shopping_cart),
                label: const Text('Add missing'),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: FilledButton.icon(
                onPressed: loading ? null : _confirmCooking,
                icon: const Icon(Icons.check_circle_outline),
                label: Text(loading ? 'Updating…' : 'I cooked this'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
