import 'dart:async';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:share_plus/share_plus.dart';

import '../../core/theme/app_theme.dart';
import '../../data/models/models.dart';
import '../../viewmodels/viewmodels.dart';
import '../widgets/common_widgets.dart';
import '../widgets/recipe_image.dart';
import 'enhanced_cooking_guide_screen.dart';

class RecipeDetailScreen extends StatefulWidget {
  const RecipeDetailScreen({required this.recipe, super.key});
  final Recipe recipe;

  @override
  State<RecipeDetailScreen> createState() => _RecipeDetailScreenState();
}

class _RecipeDetailScreenState extends State<RecipeDetailScreen> {
  Recipe? _loadedRecipe;
  bool _loadingDetails = false;
  String? _detailError;
  bool _liking = false;
  bool _showHeart = false;
  Timer? _heartTimer;
  late double _servings;

  Recipe get _recipe => _loadedRecipe ?? widget.recipe;
  @override
  void dispose() {
    _heartTimer?.cancel();
    super.dispose();
  }

  double get _scale =>
      _recipe.baseServings <= 0 ? 1 : _servings / _recipe.baseServings;

  @override
  void initState() {
    super.initState();
    _servings = widget.recipe.baseServings;
    WidgetsBinding.instance.addPostFrameCallback((_) => _loadDetails());
  }

  Future<void> _loadDetails() async {
    if (!mounted) return;
    setState(() {
      _loadingDetails = true;
      _detailError = null;
    });
    try {
      final detail =
          await context.read<RecipeViewModel>().loadDetails(widget.recipe.id);
      if (!mounted) return;
      if (detail == null) throw StateError('Recipe unavailable');
      setState(() {
        _loadedRecipe = detail;
        _servings = detail.baseServings > 0 ? detail.baseServings : 1;
      });
      // History is best-effort: a signed-out or offline user can still view recipes.
      unawaited(_recordRecipeViewSafely(detail.id));
    } catch (_) {
      if (mounted)
        setState(() => _detailError =
            'Could not refresh recipe details. Showing the available recipe.');
    } finally {
      if (mounted) setState(() => _loadingDetails = false);
    }
  }

  Future<void> _recordRecipeViewSafely(String recipeId) async {
    try {
      await context.read<RecipeViewModel>().recordRecipeView(recipeId);
    } catch (_) {
      // Recipe viewing must not fail just because history cannot be saved.
    }
  }

  Future<void> _likeRecipe() async {
    if (_liking) return;
    final library = context.read<RecipeLibraryViewModel>();
    _liking = true;
    final success =
        library.isLiked(_recipe.id) || await library.toggleLiked(_recipe.id);
    _liking = false;
    if (!mounted) return;
    if (!success) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
          content: Text('Could not like this recipe. Please try again.')));
      return;
    }
    setState(() => _showHeart = true);
    _heartTimer?.cancel();
    _heartTimer = Timer(const Duration(milliseconds: 800), () {
      if (mounted) setState(() => _showHeart = false);
    });
  }

  Future<void> _saveRecipe() async {
    final library = context.read<RecipeLibraryViewModel>();
    final ok = await library.toggleSaved(_recipe.id);
    if (!mounted) return;
    if (!ok) {
      showError(context, library.error);
    }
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
      ..writeln('Time: ${recipe.timeLabel}')
      ..writeln('Difficulty: ${recipe.difficulty}')
      ..writeln()
      ..writeln('Ingredients:');

    for (final ingredient in recipe.ingredients) {
      buffer.writeln(
        recipe.isHowToCook
            ? '- ${ingredient.name}'
            : '- ${quantityLabel(ingredient.quantity * _scale)} ${ingredient.unit} ${ingredient.name}',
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
      ShareParams(subject: recipe.title, text: buffer.toString().trim()),
    );
  }

  Future<void> _startCooking() async {
    if (_recipe.instructions.isEmpty) return;
    await Navigator.push<void>(
      context,
      MaterialPageRoute(
        builder: (_) => EnhancedCookingGuideScreen(recipe: _recipe),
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
              Text(
                _recipe.isHowToCook
                    ? 'Choose how many servings you cooked. This recipe uses original quantities: history will be saved, but update pantry amounts manually after cooking.'
                    : 'Choose how many servings you cooked. Pantry quantities will be deducted using this portion size.',
              ),
              const SizedBox(height: 20),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 8,
                ),
                decoration: BoxDecoration(
                  color: AppColors.cream,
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
            _recipe.isHowToCook
                ? 'Cooking saved to history. Update used pantry quantities manually.'
                : 'Cooking confirmed for ${confirmedServings.toInt()} ${confirmedServings == 1 ? 'serving' : 'servings'}. Pantry quantities and shortages were updated.',
          ),
        ),
      );
    } else {
      showError(context, vm.error);
    }
  }

  Future<void> _addMissingToShoppingList() async {
    if (_recipe.isHowToCook) {
      final shopping = context.read<ShoppingViewModel>();
      await showModalBottomSheet<void>(
        context: context,
        isScrollControlled: true,
        useSafeArea: true,
        builder: (_) => ChangeNotifierProvider.value(
          value: shopping,
          child: _SourceShoppingEditor(recipe: _recipe),
        ),
      );
      return;
    }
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
    final loading =
        _loadingDetails || context.watch<RecipeViewModel>().isLoading;
    final insight = context.watch<RecipeViewModel>().insightFor(recipe);
    return Scaffold(
      backgroundColor: const Color(0xFFFFF8EE),
      appBar: AppBar(
        backgroundColor: const Color(0xFFFFF8EE),
        surfaceTintColor: Colors.transparent,
        title: const Text('Recipe Details', style: TextStyle(color: Color(0xFF43251F), fontWeight: FontWeight.w900)),
        actions: [
          Builder(
            builder: (context) {
              final library = context.watch<RecipeLibraryViewModel>();
              final saved = library.isSaved(recipe.id);
              final liked = library.isLiked(recipe.id);
              return Row(
                children: [
                  IconButton(
                    tooltip: liked ? 'Unlike recipe' : 'Like recipe',
                    onPressed: loading ? null : _likeRecipe,
                    icon: Icon(
                      liked ? Icons.favorite : Icons.favorite_border,
                    ),
                  ),
                  IconButton(
                    tooltip: saved ? 'Remove saved recipe' : 'Save recipe',
                    onPressed: loading ? null : _saveRecipe,
                    icon: Icon(
                      saved ? Icons.bookmark : Icons.bookmark_border,
                    ),
                  ),
                  IconButton(
                    tooltip: 'Share recipe',
                    onPressed: loading ? null : _shareRecipe,
                    icon: const Icon(Icons.share_outlined),
                  ),
                ],
              );
            },
          ),
        ],
      ),
      body: Column(
        children: [
          if (loading) const LinearProgressIndicator(minHeight: 2),
          if (_detailError != null)
            ListTile(
              title: Text(_detailError!),
              trailing: TextButton(
                  onPressed: _loadDetails, child: const Text('Retry')),
            ),
          Expanded(
            child: ListView(
              padding: const EdgeInsets.only(bottom: 110),
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(18, 12, 18, 4),
                  child: GestureDetector(
                    key: const ValueKey('recipe-detail-hero'),
                    onDoubleTap: _likeRecipe,
                    child: Stack(
                      alignment: Alignment.center,
                      children: [
                        Container(
                          height: 238,
                          decoration: BoxDecoration(
                            color: AppColors.cream,
                            borderRadius: BorderRadius.circular(26),
                            border: Border.all(
                              color: const Color(0xFF43251F),
                              width: 2.2,
                            ),
                            boxShadow: const [
                              BoxShadow(
                                color: Color(0x1F43251F),
                                blurRadius: 0,
                                offset: Offset(3, 4),
                              ),
                            ],
                          ),
                          child: ClipRRect(
                            borderRadius: BorderRadius.circular(23),
                            child: Stack(
                              fit: StackFit.expand,
                              children: [
                                RecipeImage(
                                  title: recipe.title,
                                  imageUrl: recipe.imageUrl,
                                  ingredientNames: recipe.ingredients
                                      .map((ingredient) => ingredient.name),
                                  width: double.infinity,
                                  height: 238,
                                ),
                                Positioned(
                                  left: 12,
                                  top: 12,
                                  child: DecoratedBox(
                                    decoration: BoxDecoration(
                                      color: AppColors.cream,
                                      borderRadius: BorderRadius.circular(14),
                                      border: Border.all(
                                        color: const Color(0xFF43251F),
                                        width: 1.4,
                                      ),
                                    ),
                                    child: const Padding(
                                      padding: EdgeInsets.symmetric(
                                        horizontal: 10,
                                        vertical: 6,
                                      ),
                                      child: Text(
                                        'HOME-COOKED FAVOURITE',
                                        style: TextStyle(
                                          fontSize: 10,
                                          fontWeight: FontWeight.w900,
                                          letterSpacing: .4,
                                          color: Color(0xFF43251F),
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                        IgnorePointer(
                          child: AnimatedOpacity(
                            opacity: _showHeart ? 1 : 0,
                            duration: const Duration(milliseconds: 180),
                            child: const Icon(
                              Icons.favorite,
                              size: 90,
                              color: Colors.redAccent,
                            ),
                          ),
                        ),
                      ],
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
                        style: Theme.of(context)
                            .textTheme
                            .headlineMedium
                            ?.copyWith(fontWeight: FontWeight.w900, color: const Color(0xFF43251F)),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        recipe.description.trim().isEmpty
                            ? 'Recipe details and cooking guidance for ${recipe.title}.'
                            : recipe.description,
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
                            label: Text(recipe.timeLabel),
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
                              avatar: const Icon(
                                Icons.fitness_center,
                                size: 18,
                              ),
                              label: Text(
                                '${quantityLabel(recipe.protein! * _scale)} g protein',
                              ),
                            ),
                        ],
                      ),
                      if (insight != null) ...[
                        const SizedBox(height: 16),
                        Card(
                          color: AppColors.cream,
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
                                ...insight.reasons.map(
                                  (reason) => Text('• $reason'),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ],
                      if (recipe.isHowToCook) ...[
                        const SizedBox(height: 16),
                        const Text(
                          'Classic Home Cooking',
                          style: TextStyle(fontWeight: FontWeight.w700),
                        ),
                        const Text(
                          'Original portion guide. Quantities are displayed based on the master chef recipe.',
                          style: TextStyle(color: AppColors.muted),
                        ),
                      ],
                      const SizedBox(height: 24),
                      Row(
                        children: [
                          const Expanded(child: _SketchSectionHeading(title: 'Ingredients', doodle: '🥕')),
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
                              style: const TextStyle(
                                fontWeight: FontWeight.w800,
                              ),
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
                          color: AppColors.cream,
                          elevation: 0,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(18),
                            side: const BorderSide(color: Color(0xFF43251F), width: 1.35),
                          ),
                          child: ListTile(
                            leading: Container(
                              width: 42,
                              height: 42,
                              decoration: BoxDecoration(
                                color: AppColors.cream,
                                borderRadius: BorderRadius.circular(14),
                                border: Border.all(color: const Color(0xFF43251F), width: 1.3),
                              ),
                              child: const Icon(Icons.restaurant, color: Color(0xFF43251F)),
                            ),
                            title: Text(
                              ingredient.name,
                              style: const TextStyle(
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            trailing: Text(
                              recipe.isHowToCook
                                  ? 'Original amount'
                                  : '${quantityLabel(ingredient.quantity * _scale)} ${ingredient.unit}',
                              style: const TextStyle(
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                            subtitle: ingredient.note == null
                                ? null
                                : Text(ingredient.note!),
                          ),
                        ),
                      ),
                      const SizedBox(height: 24),
                      const _SketchSectionHeading(title: 'Cooking Guide', doodle: '🍜'),
                      const SizedBox(height: 10),
                      if (recipe.instructions.isNotEmpty) ...[
                        const Text(
                          'Follow the steps below, or use the cooking guide when you are ready.',
                          style: TextStyle(
                            color: AppColors.muted,
                            height: 1.4,
                          ),
                        ),
                        const SizedBox(height: 14),
                        ...recipe.instructions.indexed.map(
                          (entry) => Padding(
                            padding: const EdgeInsets.only(bottom: 10),
                            child: Card(
                              color: AppColors.cream,
                              elevation: 0,
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(18),
                                side: const BorderSide(color: Color(0xFF43251F), width: 1.4),
                              ),
                              child: Padding(
                                padding: const EdgeInsets.all(14),
                                child: Row(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Container(
                                      width: 36,
                                      height: 36,
                                      alignment: Alignment.center,
                                      decoration: BoxDecoration(
                                        color: const Color(0xFFC94735),
                                        borderRadius: BorderRadius.circular(12),
                                        border: Border.all(color: const Color(0xFF43251F), width: 1.4),
                                      ),
                                      child: Text(
                                        '${entry.$1 + 1}',
                                        style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w900, fontSize: 16),
                                      ),
                                    ),
                                    const SizedBox(width: 12),
                                    Expanded(
                                      child: Text(
                                        entry.$2,
                                        style: const TextStyle(height: 1.5),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(height: 10),
                        SizedBox(
                          width: double.infinity,
                          child: OutlinedButton.icon(
                            onPressed: loading ? null : _confirmCooking,
                            icon: const Icon(Icons.check_circle_outline),
                            label: const Text('Finished — Mark as Cooked'),
                          ),
                        ),
                      ],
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
                icon: const Icon(Icons.add_shopping_cart_rounded),
                label: Text(
                  recipe.isHowToCook ? 'Plan Shopping' : 'Buy Missing Ingredients',
                ),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: FilledButton.icon(
                onPressed:
                    loading || recipe.instructions.isEmpty ? null : _startCooking,
                icon: const Icon(Icons.play_arrow_rounded),
                label: const Text('Start Cooking'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _SketchSectionHeading extends StatelessWidget {
  const _SketchSectionHeading({required this.title, required this.doodle});

  final String title;
  final String doodle;

  @override
  Widget build(BuildContext context) => Row(
        children: [
          Container(
            width: 38,
            height: 38,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: AppColors.cream,
              borderRadius: BorderRadius.circular(13),
              border: Border.all(color: const Color(0xFF43251F), width: 1.5),
            ),
            child: Text(doodle, style: const TextStyle(fontSize: 21)),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              title,
              style: const TextStyle(
                color: Color(0xFF43251F),
                fontSize: 22,
                fontWeight: FontWeight.w900,
                letterSpacing: -.3,
              ),
            ),
          ),
          Container(
            width: 42,
            height: 2,
            decoration: BoxDecoration(
              color: const Color(0xFFC94735),
              borderRadius: BorderRadius.circular(4),
            ),
          ),
        ],
      );
}

class _SourceShoppingEditor extends StatefulWidget {
  const _SourceShoppingEditor({required this.recipe});
  final Recipe recipe;
  @override
  State<_SourceShoppingEditor> createState() => _SourceShoppingEditorState();
}

class _SourceShoppingEditorState extends State<_SourceShoppingEditor> {
  final _form = GlobalKey<FormState>();
  late final _names = widget.recipe.ingredients
      .map((i) => TextEditingController(text: i.name))
      .toList();
  late final _quantities =
      widget.recipe.ingredients.map((_) => TextEditingController()).toList();
  late final _units = widget.recipe.ingredients
      .map((_) => TextEditingController(text: 'piece'))
      .toList();
  final Set<int> _selected = {};
  bool _saving = false;
  @override
  void dispose() {
    for (final c in [..._names, ..._quantities, ..._units]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _save() async {
    if (!_form.currentState!.validate()) return;
    setState(() => _saving = true);
    final vm = context.read<ShoppingViewModel>();
    for (final index in _selected.toList()) {
      final ok = await vm.add(
        _names[index].text.trim(),
        double.parse(_quantities[index].text),
        _units[index].text.trim(),
        recipeId: widget.recipe.id,
      );
      if (!mounted) return;
      if (!ok) {
        setState(() => _saving = false);
        showError(context, vm.error);
        return;
      }
      setState(() => _selected.remove(index));
    }
    if (mounted) Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) => SafeArea(
        child: Padding(
          padding: EdgeInsets.fromLTRB(
            20,
            12,
            20,
            MediaQuery.viewInsetsOf(context).bottom + 16,
          ),
          child: SizedBox(
            height: MediaQuery.sizeOf(context).height * .75,
            child: Column(
              children: [
                Row(
                  children: [
                    const Expanded(
                      child: Text(
                        'Plan shopping',
                        style: TextStyle(
                            fontSize: 20, fontWeight: FontWeight.w800),
                      ),
                    ),
                    IconButton(
                      tooltip: 'Close',
                      onPressed: _saving ? null : () => Navigator.pop(context),
                      icon: const Icon(Icons.close),
                    ),
                  ],
                ),
                const Text(
                  'Select what you need and enter the amount to buy. Check the original recipe for quantities and tools.',
                ),
                Expanded(
                  child: Form(
                    key: _form,
                    child: ListView(
                      children: [
                        for (var i = 0; i < _names.length; i++)
                          Card(
                            child: Padding(
                              padding: const EdgeInsets.all(10),
                              child: Column(
                                children: [
                                  CheckboxListTile(
                                    value: _selected.contains(i),
                                    title:
                                        Text(widget.recipe.ingredients[i].name),
                                    onChanged: _saving
                                        ? null
                                        : (value) => setState(() {
                                              value == true
                                                  ? _selected.add(i)
                                                  : _selected.remove(i);
                                            }),
                                  ),
                                  if (_selected.contains(i)) ...[
                                    TextFormField(
                                      controller: _names[i],
                                      decoration: const InputDecoration(
                                        labelText: 'Item name',
                                      ),
                                      validator: (v) =>
                                          v == null || v.trim().isEmpty
                                              ? 'Enter a name'
                                              : null,
                                    ),
                                    Row(
                                      children: [
                                        Expanded(
                                          child: TextFormField(
                                            controller: _quantities[i],
                                            keyboardType: const TextInputType
                                                .numberWithOptions(
                                              decimal: true,
                                            ),
                                            decoration: const InputDecoration(
                                              labelText: 'Quantity',
                                            ),
                                            validator: (v) {
                                              final n =
                                                  double.tryParse(v ?? '');
                                              return n == null ||
                                                      !n.isFinite ||
                                                      n <= 0
                                                  ? 'Enter a positive amount'
                                                  : null;
                                            },
                                          ),
                                        ),
                                        const SizedBox(width: 8),
                                        Expanded(
                                          child: TextFormField(
                                            controller: _units[i],
                                            decoration: const InputDecoration(
                                              labelText: 'Unit',
                                            ),
                                            validator: (v) =>
                                                v == null || v.trim().isEmpty
                                                    ? 'Enter a unit'
                                                    : null,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ],
                                ],
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                ),
                FilledButton(
                  onPressed: _saving || _selected.isEmpty ? null : _save,
                  child: Text(_saving ? 'Adding…' : 'Add selected items'),
                ),
              ],
            ),
          ),
        ),
      );
}
