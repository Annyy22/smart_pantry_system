import 'dart:async';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:share_plus/share_plus.dart';

import '../../core/theme/app_theme.dart';
import '../../data/models/models.dart';
import '../../viewmodels/viewmodels.dart';
import '../widgets/common_widgets.dart';
import '../widgets/recipe_image.dart';
import '../widgets/ingredient_thumbnail.dart';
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
  final GlobalKey _ingredientsSectionKey = GlobalKey();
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
    await Navigator.push<bool>(
      context,
      MaterialPageRoute(
        builder: (_) => EnhancedCookingGuideScreen(recipe: _recipe),
      ),
    );
    if (!mounted) return;
    await context.read<PantryViewModel>().load(forceRefresh: true);
    await context.read<RecipeViewModel>().refreshRecommendations();
    final ingredientsContext = _ingredientsSectionKey.currentContext;
    if (ingredientsContext != null) {
      await Scrollable.ensureVisible(
        ingredientsContext,
        duration: const Duration(milliseconds: 350),
        curve: Curves.easeOutCubic,
        alignment: 0.08,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final recipe = _recipe;
    final loading =
        _loadingDetails || context.watch<RecipeViewModel>().isLoading;
    final recommendation = context.watch<RecipeViewModel>().insightFor(recipe);
    return Scaffold(
      backgroundColor: AppColors.cream,
      appBar: AppBar(
        backgroundColor: AppColors.cream,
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
                          height: 320,
                          decoration: BoxDecoration(
                            color: AppColors.paper,
                            borderRadius: BorderRadius.circular(26),
                            border: Border.all(color: AppColors.ink, width: 1.6),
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
                                  height: 320,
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
                            ?.copyWith(fontWeight: FontWeight.w900, color: AppColors.ink),
                      ),
                      const SizedBox(height: 8),
                      Row(
                        children: [
                          Expanded(
                            child: Column(
                              children: [
                                const Icon(Icons.schedule, size: 18, color: AppColors.primary),
                                const SizedBox(height: 4),
                                Text(recipe.timeLabel, textAlign: TextAlign.center, style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700)),
                              ],
                            ),
                          ),
                          Expanded(
                            child: Column(
                              children: [
                                const Icon(Icons.signal_cellular_alt, size: 18, color: AppColors.primary),
                                const SizedBox(height: 4),
                                Text(recipe.difficulty, textAlign: TextAlign.center, style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700)),
                              ],
                            ),
                          ),
                          Expanded(
                            child: Column(
                              children: [
                                const Icon(Icons.local_fire_department_outlined, size: 18, color: AppColors.primary),
                                const SizedBox(height: 4),
                                Text(
                                  recipe.protein != null && recipe.protein! >= 20 ? 'High protein' : 'Balanced',
                                  textAlign: TextAlign.center,
                                  style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      Text(
                        recipe.description.trim().isEmpty
                            ? 'Recipe details and cooking guidance for ' + recipe.title + '.'
                            : recipe.description,
                        style: const TextStyle(
                          color: AppColors.muted,
                          height: 1.45,
                        ),
                      ),
                      const SizedBox(height: 20),
                      KeyedSubtree(
                        key: _ingredientsSectionKey,
                        child: const _SketchSectionHeading(title: 'Ingredients', doodle: '🥕'),
                      ),
                      const SizedBox(height: 10),
                      Container(
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: AppColors.paper,
                          borderRadius: BorderRadius.circular(18),
                          border: Border.all(color: AppColors.ink.withValues(alpha: .12), width: 1),
                        ),
                        child: Column(
                          children: [
                            for (var i = 0; i < recipe.ingredients.length; i++) ...[
                              if (i > 0) const Divider(height: 14, thickness: .5),
                              Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Row(
                                    children: [
                                      IngredientThumbnail(
                                        name: recipe.ingredients[i].name,
                                        size: 48,
                                        borderRadius: 12,
                                      ),
                                      const SizedBox(width: 12),
                                      Expanded(
                                        child: Text(
                                          recipe.ingredients[i].name,
                                          maxLines: 2,
                                          overflow: TextOverflow.ellipsis,
                                          style: const TextStyle(fontWeight: FontWeight.w700),
                                        ),
                                      ),
                                      const SizedBox(width: 8),
                                      Text(
                                        recipe.isHowToCook
                                            ? 'Original amount'
                                            : '${quantityLabel(recipe.ingredients[i].quantity * _scale)} ${recipe.ingredients[i].unit}',
                                        textAlign: TextAlign.end,
                                        style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 12),
                                      ),
                                    ],
                                  ),
                                  for (final pantryMatch in (recommendation?.pantryMatches ?? const <PantryIngredientMatch>[]).where((match) => match.name.trim().toLowerCase() == recipe.ingredients[i].name.trim().toLowerCase()))
                                    Padding(
                                      padding: const EdgeInsets.only(left: 60, top: 3),
                                      child: Row(
                                        children: [
                                          const Icon(Icons.kitchen_outlined, size: 13, color: AppColors.green),
                                          const SizedBox(width: 5),
                                          Expanded(
                                            child: Text(
                                              'In pantry: ${quantityLabel(pantryMatch.pantryQuantity)} ${pantryMatch.pantryUnit} · Recipe needs ${quantityLabel(pantryMatch.recipeQuantity * _scale)} ${pantryMatch.recipeUnit}',
                                              style: const TextStyle(fontSize: 11, color: AppColors.green, fontWeight: FontWeight.w700),
                                            ),
                                          ),
                                          if (pantryMatch.quantitySufficient != null)
                                            Icon(
                                              pantryMatch.quantitySufficient! ? Icons.check_circle : Icons.info_outline,
                                              size: 14,
                                              color: AppColors.green,
                                            ),
                                        ],
                                      ),
                                    ),
                                ],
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
          ),
        ],
      ),
      bottomNavigationBar: SafeArea(
        minimum: const EdgeInsets.fromLTRB(18, 8, 18, 14),
        child: SizedBox(
          width: double.infinity,
          child: FilledButton.icon(
            onPressed: loading || recipe.instructions.isEmpty ? null : _startCooking,
            icon: const Icon(Icons.play_arrow_rounded),
            label: const Text('Start Cooking'),
          ),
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
