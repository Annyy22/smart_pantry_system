import 'dart:async';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:share_plus/share_plus.dart';

import '../../core/theme/app_theme.dart';
import '../../data/models/models.dart';
import '../../viewmodels/viewmodels.dart';
import '../widgets/common_widgets.dart';
import '../widgets/recipe_image.dart';
import 'cooking_guide_screen.dart';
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
    } catch (_) {
      if (mounted)
        setState(() => _detailError =
            'Could not refresh recipe details. Showing the available recipe.');
    } finally {
      if (mounted) setState(() => _loadingDetails = false);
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
                GestureDetector(
                  key: const ValueKey('recipe-detail-hero'),
                  onDoubleTap: _likeRecipe,
                  child: Stack(alignment: Alignment.center, children: [
                    Container(
                      height: 230,
                      decoration: const BoxDecoration(
                        gradient: LinearGradient(
                          colors: [Color(0xFFEFA77E), Color(0xFFFFE9DB)],
                        ),
                      ),
                      child: RecipeImage(
                        title: recipe.title,
                        imageUrl: recipe.imageUrl,
                        ingredientNames: recipe.ingredients
                            .map((ingredient) => ingredient.name),
                        width: double.infinity,
                        height: 230,
                      ),
                    ),
                    IgnorePointer(
                        child: AnimatedOpacity(
                      opacity: _showHeart ? 1 : 0,
                      duration: const Duration(milliseconds: 180),
                      child: const Icon(Icons.favorite,
                          size: 90, color: Colors.redAccent),
                    )),
                  ]),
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
                            ?.copyWith(fontWeight: FontWeight.w800),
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
                          'HowToCook · Chinese home cooking',
                          style: TextStyle(fontWeight: FontWeight.w700),
                        ),
                        const Text(
                          'Use the original quantities below. Formula-based amounts cannot be scaled automatically.',
                        ),
                        if (recipe.quantityNotes?.isNotEmpty == true)
                          Card(
                            child: Padding(
                              padding: const EdgeInsets.all(16),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  const Text(
                                    'Quantities from the recipe',
                                    style: TextStyle(
                                      fontWeight: FontWeight.w800,
                                    ),
                                  ),
                                  const SizedBox(height: 8),
                                  SelectableText(recipe.quantityNotes!),
                                ],
                              ),
                            ),
                          ),
                        if (recipe.sourceText != null)
                          ExpansionTile(
                            title: const Text(
                              'Original recipe, quantities & notes',
                            ),
                            children: [
                              Padding(
                                padding: const EdgeInsets.all(12),
                                child: SelectableText(recipe.sourceText!),
                              ),
                            ],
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
                              style: const TextStyle(
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            trailing: Text(
                              recipe.isHowToCook
                                  ? 'See quantities'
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
                      const SectionTitle('Cooking Guide'),
                      const SizedBox(height: 6),
                      const Text(
                        'Follow the visible steps below, or start the interactive guide for animated cooking actions, timers and step-by-step navigation.',
                        style: TextStyle(
                          color: AppColors.muted,
                          height: 1.4,
                        ),
                      ),
                      const SizedBox(height: 14),
                      if (recipe.instructions.isNotEmpty) ...[
                        _CookingGuidePreview(recipe: recipe),
                        const SizedBox(height: 12),
                        SizedBox(
                          width: double.infinity,
                          child: FilledButton.icon(
                            key: const ValueKey('start-cooking-button'),
                            onPressed: loading ? null : _startCooking,
                            icon: const Icon(Icons.play_arrow_rounded),
                            label: const Text('Start Cooking'),
                          ),
                        ),
                        const SizedBox(height: 20),
                        const Text(
                          'Step-by-step guide',
                          style: TextStyle(
                            fontSize: 17,
                            fontWeight: FontWeight.w900,
                          ),
                        ),
                        const SizedBox(height: 10),
                      ],
                      ...recipe.instructions.indexed.map(
                        (entry) {
                          final action =
                              CookingActionDetector.detect(entry.$2);
                          return Padding(
                            padding: const EdgeInsets.only(bottom: 12),
                            child: Card(
                              elevation: 0,
                              child: Padding(
                                padding: const EdgeInsets.all(15),
                                child: Row(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    CircleAvatar(
                                      radius: 18,
                                      backgroundColor: AppColors.primary,
                                      foregroundColor: Colors.white,
                                      child: Text(
                                        '${entry.$1 + 1}',
                                        style: const TextStyle(
                                          fontWeight: FontWeight.w900,
                                        ),
                                      ),
                                    ),
                                    const SizedBox(width: 13),
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          Text(
                                            'Step ${entry.$1 + 1}',
                                            style: const TextStyle(
                                              fontWeight: FontWeight.w900,
                                              fontSize: 16,
                                            ),
                                          ),
                                          const SizedBox(height: 3),
                                          Text(
                                            CookingActionDetector.label(action)
                                                .replaceFirst(
                                                  'Animated action: ',
                                                  '',
                                                ),
                                            style: const TextStyle(
                                              color: AppColors.primary,
                                              fontWeight: FontWeight.w700,
                                              fontSize: 12,
                                            ),
                                          ),
                                          const SizedBox(height: 7),
                                          Text(
                                            entry.$2,
                                            style:
                                                const TextStyle(height: 1.5),
                                          ),
                                        ],
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          );
                        },
                      ),
                      if (recipe.instructions.isNotEmpty) ...[
                        const SizedBox(height: 4),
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
                icon: const Icon(Icons.add_shopping_cart),
                label: Text(
                  recipe.isHowToCook ? 'Plan shopping' : 'Add missing',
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

class _CookingGuidePreview extends StatefulWidget {
  const _CookingGuidePreview({required this.recipe});

  final Recipe recipe;

  @override
  State<_CookingGuidePreview> createState() => _CookingGuidePreviewState();
}

class _CookingGuidePreviewState extends State<_CookingGuidePreview>
    with SingleTickerProviderStateMixin {
  late final AnimationController _animation;

  @override
  void initState() {
    super.initState();
    _animation = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 2200),
    )..repeat();
  }

  @override
  void dispose() {
    _animation.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final instruction = widget.recipe.instructions.first;
    final action = CookingActionDetector.detect(instruction);

    return Container(
      decoration: BoxDecoration(
        color: const Color(0xFFFFF4EC),
        borderRadius: BorderRadius.circular(22),
        border: Border.all(
          color: AppColors.primary.withValues(alpha: .16),
        ),
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            height: 210,
            width: double.infinity,
            child: AnimatedBuilder(
              animation: _animation,
              builder: (context, _) => CustomPaint(
                painter: CookingActionPainter(
                  progress: _animation.value,
                  action: action,
                  instruction: instruction,
                ),
                child: const SizedBox.expand(),
              ),
            ),
          ),
          Container(
            width: double.infinity,
            color: Colors.white.withValues(alpha: .88),
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    const Icon(
                      Icons.animation,
                      size: 18,
                      color: AppColors.primary,
                    ),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text(
                        'Animation preview · Step 1 of ${widget.recipe.instructions.length}',
                        style: const TextStyle(
                          fontWeight: FontWeight.w900,
                        ),
                      ),
                    ),
                    IconButton(
                      tooltip: 'Replay animation',
                      visualDensity: VisualDensity.compact,
                      onPressed: () {
                        _animation
                          ..reset()
                          ..repeat();
                      },
                      icon: const Icon(Icons.replay, size: 19),
                    ),
                  ],
                ),
                Text(
                  CookingActionDetector.label(action)
                      .replaceFirst('Animated action: ', ''),
                  style: const TextStyle(
                    color: AppColors.primary,
                    fontWeight: FontWeight.w700,
                    fontSize: 12,
                  ),
                ),
                const SizedBox(height: 5),
                Text(
                  instruction,
                  maxLines: 3,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(height: 1.4),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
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
