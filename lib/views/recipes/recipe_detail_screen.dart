import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/theme/app_theme.dart';
import '../../data/models/models.dart';
import '../../viewmodels/viewmodels.dart';
import '../widgets/common_widgets.dart';

class RecipeDetailScreen extends StatefulWidget {
  const RecipeDetailScreen({required this.recipe, super.key});
  final Recipe recipe;

  @override
  State<RecipeDetailScreen> createState() => _RecipeDetailScreenState();
}

class _RecipeDetailScreenState extends State<RecipeDetailScreen> {
  late double _servings = widget.recipe.baseServings;

  double get _scale => _servings / widget.recipe.baseServings;

  Future<void> _confirmCooking() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Confirm Portion Size'),
        content: Column(mainAxisSize: MainAxisSize.min, children: [
          const Text('Pantry ingredients are deducted only after you confirm cooking.'),
          const SizedBox(height: 18),
          Row(mainAxisAlignment: MainAxisAlignment.center, children: [
            IconButton.filledTonal(
              onPressed: _servings <= 1 ? null : () => setState(() => _servings--),
              icon: const Icon(Icons.remove),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 22),
              child: Text('${_servings.toInt()} servings',
                  style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 18)),
            ),
            IconButton.filledTonal(
              onPressed: () => setState(() => _servings++),
              icon: const Icon(Icons.add),
            ),
          ]),
        ]),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Not yet')),
          FilledButton(onPressed: () => Navigator.pop(context, true), child: const Text('I cooked this')),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    final vm = context.read<RecipeViewModel>();
    final ok = await vm.confirmCooking(widget.recipe, _servings);
    if (!mounted) return;
    if (ok) {
      await Future.wait([
        context.read<PantryViewModel>().load(),
        context.read<ShoppingViewModel>().load(),
      ]);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
        content: Text('Cooking confirmed. Pantry quantities and shortages were updated.'),
      ));
    } else {
      showError(context, vm.error);
    }
  }

  @override
  Widget build(BuildContext context) {
    final recipe = widget.recipe;
    final loading = context.watch<RecipeViewModel>().isLoading;
    return Scaffold(
      appBar: AppBar(title: const Text('Recipe details')),
      body: ListView(padding: const EdgeInsets.only(bottom: 110), children: [
        Container(
          height: 230,
          decoration: const BoxDecoration(
            gradient: LinearGradient(colors: [Color(0xFFEFA77E), Color(0xFFFFE9DB)]),
          ),
          child: const Center(child: Icon(Icons.ramen_dining, size: 105, color: AppColors.primary)),
        ),
        Padding(
          padding: const EdgeInsets.all(20),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(recipe.title,
                style: Theme.of(context).textTheme.headlineMedium?.copyWith(fontWeight: FontWeight.w800)),
            const SizedBox(height: 8),
            Text(recipe.description, style: const TextStyle(color: AppColors.muted, height: 1.4)),
            const SizedBox(height: 18),
            Wrap(spacing: 8, runSpacing: 8, children: [
              Chip(avatar: const Icon(Icons.schedule, size: 18), label: Text('${recipe.prepTime + recipe.cookTime} min')),
              Chip(avatar: const Icon(Icons.signal_cellular_alt, size: 18), label: Text(recipe.difficulty)),
              Chip(avatar: const Icon(Icons.people_outline, size: 18), label: Text('${_servings.toInt()} servings')),
              if (recipe.calories != null) Chip(avatar: const Icon(Icons.local_fire_department_outlined, size: 18), label: Text('${recipe.calories} kcal')),
            ]),
            const SizedBox(height: 24),
            Row(children: [
              const Expanded(child: SectionTitle('Ingredients')),
              IconButton.filledTonal(onPressed: _servings <= 1 ? null : () => setState(() => _servings--), icon: const Icon(Icons.remove)),
              Padding(padding: const EdgeInsets.symmetric(horizontal: 12), child: Text('${_servings.toInt()}', style: const TextStyle(fontWeight: FontWeight.w800))),
              IconButton.filledTonal(onPressed: () => setState(() => _servings++), icon: const Icon(Icons.add)),
            ]),
            const SizedBox(height: 10),
            ...recipe.ingredients.map((ingredient) => Card(
                  child: ListTile(
                    leading: const CircleAvatar(backgroundColor: AppColors.peach, child: Icon(Icons.restaurant, color: AppColors.primary)),
                    title: Text(ingredient.name, style: const TextStyle(fontWeight: FontWeight.w700)),
                    trailing: Text('${quantityLabel(ingredient.quantity * _scale)} ${ingredient.unit}', style: const TextStyle(fontWeight: FontWeight.w800)),
                    subtitle: ingredient.note == null ? null : Text(ingredient.note!),
                  ),
                )),
            const SizedBox(height: 24),
            const SectionTitle('Instructions'),
            const SizedBox(height: 10),
            ...recipe.instructions.indexed.map((entry) => Padding(
                  padding: const EdgeInsets.only(bottom: 14),
                  child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    CircleAvatar(radius: 15, backgroundColor: AppColors.primary, foregroundColor: Colors.white, child: Text('${entry.$1 + 1}', style: const TextStyle(fontSize: 12))),
                    const SizedBox(width: 12),
                    Expanded(child: Text(entry.$2, style: const TextStyle(height: 1.45))),
                  ]),
                )),
          ]),
        ),
      ]),
      bottomNavigationBar: SafeArea(
        minimum: const EdgeInsets.all(16),
        child: FilledButton.icon(
          onPressed: loading ? null : _confirmCooking,
          icon: const Icon(Icons.check_circle_outline),
          label: Text(loading ? 'Updating pantry…' : 'Start cooking'),
        ),
      ),
    );
  }
}
