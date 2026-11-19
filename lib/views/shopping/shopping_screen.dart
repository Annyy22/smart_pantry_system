import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import '../../core/theme/app_theme.dart';
import '../../data/models/models.dart';
import '../../viewmodels/viewmodels.dart';
import '../widgets/common_widgets.dart';
import '../widgets/ingredient_thumbnail.dart';
import 'voice_shopping_sheet.dart';

class ShoppingScreen extends StatefulWidget {
  const ShoppingScreen({super.key});

  @override
  State<ShoppingScreen> createState() => _ShoppingScreenState();
}

class _ShoppingScreenState extends State<ShoppingScreen> {
  final Set<String> _selected = {};

  void _toggleSelection(String id) {
    setState(() {
      _selected.contains(id) ? _selected.remove(id) : _selected.add(id);
    });
  }

  void _selectAll(List<ShoppingItem> items) {
    setState(() {
      if (_selected.length == items.length) {
        _selected.clear();
      } else {
        _selected
          ..clear()
          ..addAll(items.map((item) => item.id));
      }
    });
  }

  Future<void> _openEditor(BuildContext context, [ShoppingItem? item]) async {
    final shopping = context.read<ShoppingViewModel>();
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (_) => ChangeNotifierProvider.value(
        value: shopping,
        child: _ShoppingItemEditor(item: item),
      ),
    );
  }

  Future<void> _openVoiceShopping(BuildContext context) async {
    final shopping = context.read<ShoppingViewModel>();
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      showDragHandle: true,
      builder: (_) => ChangeNotifierProvider.value(
        value: shopping,
        child: const VoiceShoppingSheet(),
      ),
    );
  }

  Future<void> _addFromPhoto(BuildContext context) async {
    final image = await ImagePicker().pickImage(
      source: ImageSource.camera,
      maxWidth: 1600,
      maxHeight: 1600,
      imageQuality: 80,
      requestFullMetadata: false,
    );
    if (image == null || !context.mounted) return;

    final messenger = ScaffoldMessenger.of(context);
    final pantry = context.read<PantryViewModel>();
    try {
      final bytes = await image.readAsBytes();
      if (bytes.isEmpty) throw Exception('The photo is empty. Please try again.');
      if (bytes.length > 8 * 1024 * 1024) {
        throw Exception('The photo is too large. Please take another photo.');
      }
      final mimeType = image.mimeType ??
          switch (image.name.split('.').last.toLowerCase()) {
            'png' => 'image/png',
            'webp' => 'image/webp',
            'heic' || 'heif' => 'image/heic',
            _ => 'image/jpeg',
          };
      var loadingVisible = true;
      showDialog<void>(
        context: context,
        barrierDismissible: false,
        builder: (_) => const _PhotoProcessingDialog(),
      );
      List<RecognizedPantryIngredient>? detected;
      try {
        detected = await pantry.recognize(bytes, mimeType);
      } finally {
        if (context.mounted && loadingVisible) {
          Navigator.of(context, rootNavigator: true).pop();
          loadingVisible = false;
        }
      }
      if (!context.mounted) return;
      if (detected == null || detected.isEmpty) {
        messenger.showSnackBar(
          SnackBar(content: Text(pantry.error ?? 'No food ingredients were recognised.')),
        );
        return;
      }

      final reviewed = await showDialog<List<_ShoppingPhotoDraft>>(
        context: context,
        builder: (_) => _ShoppingPhotoReviewDialog(detected: detected!),
      );
      if (reviewed == null || reviewed.isEmpty || !context.mounted) return;

      final shopping = context.read<ShoppingViewModel>();
      var added = 0;
      for (final draft in reviewed) {
        final quantity = double.parse(draft.quantity);
        if (await shopping.add(draft.name, quantity, draft.unit)) added++;
      }
      if (context.mounted) {
        messenger.showSnackBar(
          SnackBar(content: Text('$added ${added == 1 ? 'ingredient' : 'ingredients'} added to Shopping List.')),
        );
      }
    } catch (error) {
      if (context.mounted) {
        messenger.showSnackBar(
          SnackBar(content: Text('Could not add ingredients from photo: $error')),
        );
      }
    }
  }

  Future<void> _reviewPurchasedItems(BuildContext context) async {
    final shopping = context.read<ShoppingViewModel>();
    final purchased =
        shopping.items.where((item) => item.isPurchased).toList();
    if (purchased.isEmpty) return;

    final added = await showModalBottomSheet<int>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      showDragHandle: true,
      builder: (_) => MultiProvider(
        providers: [
          ChangeNotifierProvider.value(
            value: context.read<PantryViewModel>(),
          ),
          ChangeNotifierProvider.value(value: shopping),
        ],
        child: _PurchasedPantryReviewSheet(items: purchased),
      ),
    );

    if (added == null || added == 0 || !context.mounted) return;
    context.read<RecipeViewModel>().refreshRecommendations();
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          added == 1
              ? '1 purchased item was added to Pantry.'
              : '$added purchased items were added to Pantry.',
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final vm = context.watch<ShoppingViewModel>();
    final active = vm.items.where((item) => !item.isPurchased).toList();
    final purchased = vm.items.where((item) => item.isPurchased).toList();
    _selected.removeWhere((id) => !vm.items.any((item) => item.id == id));
    final selectionMode = _selected.isNotEmpty;

    Widget body;
    if (vm.isLoading && vm.items.isEmpty) {
      body = const Center(child: CircularProgressIndicator());
    } else if (vm.items.isEmpty && vm.error != null) {
      body = CustomScrollView(
        physics: const AlwaysScrollableScrollPhysics(),
        slivers: [
          SliverFillRemaining(
            hasScrollBody: false,
            child: EmptyState(
              icon: Icons.error_outline,
              title: 'Could not load shopping list',
              message: vm.error!,
              action: FilledButton.icon(
                onPressed: vm.load,
                icon: const Icon(Icons.refresh),
                label: const Text('Try again'),
              ),
            ),
          ),
        ],
      );
    } else if (vm.items.isEmpty) {
      body = const CustomScrollView(
        physics: AlwaysScrollableScrollPhysics(),
        slivers: [
          SliverFillRemaining(
            hasScrollBody: false,
            child: _ShoppingEmptyState(),
          ),
        ],
      );
    } else {
      final listChildren = <Widget>[
        Row(
          children: [
            Expanded(
              child: _Summary(
                label: 'To Buy',
                value: active.length,
                color: AppColors.primary,
                icon: Icons.shopping_basket_outlined,
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: _Summary(
                label: 'Purchased',
                value: purchased.length,
                color: AppColors.green,
                icon: Icons.check_circle_outline,
              ),
            ),
          ],
        ),
        const SizedBox(height: 18),
        Row(
          children: [
            const Expanded(child: SectionTitle('My Shopping List')),
            TextButton.icon(
              onPressed: () => _selectAll(vm.items),
              icon: Icon(
                _selected.length == vm.items.length
                    ? Icons.deselect
                    : Icons.select_all,
              ),
              label: Text(
                _selected.length == vm.items.length ? 'Clear' : 'Select All',
              ),
            ),
          ],
        ),
      ];

      if (selectionMode) {
        listChildren.add(
          Card(
            color: AppColors.cream,
            child: Padding(
              padding: const EdgeInsets.symmetric(
                horizontal: 12,
                vertical: 8,
              ),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      '${_selected.length} selected',
                      style: const TextStyle(
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                  TextButton.icon(
                    onPressed: () async {
                      final ok = await vm.completeSelected(_selected);
                      if (ok && mounted) {
                        setState(() => _selected.clear());
                      }
                    },
                    icon: const Icon(Icons.done_all),
                    label: const Text('Complete'),
                  ),
                  IconButton(
                    tooltip: 'Delete selected',
                    onPressed: () async {
                      final ok = await vm.deleteSelected(_selected);
                      if (ok && mounted) {
                        setState(() => _selected.clear());
                      }
                    },
                    icon: const Icon(Icons.delete_outline),
                  ),
                ],
              ),
            ),
          ),
        );
      }

      listChildren.add(const SizedBox(height: 10));

      for (final item in active) {
        listChildren.add(
          _ShoppingTile(
            item: item,
            onToggle: () => vm.toggle(item),
            onEdit: () => _openEditor(context, item),
            onDelete: () => vm.delete(item.id),
            selected: _selected.contains(item.id),
            selectionMode: selectionMode,
            onSelect: () => _toggleSelection(item.id),
          ),
        );
      }

      if (purchased.isNotEmpty) {
        listChildren.addAll([
          const SizedBox(height: 22),
          const SectionTitle('Purchased'),
          const SizedBox(height: 4),
          const Text(
            'Move purchased items to Pantry when you bring them home.',
            style: TextStyle(color: AppColors.muted, fontSize: 11),
          ),
          const SizedBox(height: 10),
        ]);

        for (final item in purchased) {
          listChildren.add(
            _ShoppingTile(
              item: item,
              onToggle: () => vm.toggle(item),
              onEdit: () => _openEditor(context, item),
              onDelete: () => vm.delete(item.id),
              onMoveToPantry: () => _reviewPurchasedItems(context),
              selected: _selected.contains(item.id),
              selectionMode: selectionMode,
              onSelect: () => _toggleSelection(item.id),
            ),
          );
        }
      }

      body = ListView(
        padding: const EdgeInsets.fromLTRB(18, 10, 18, 100),
        children: listChildren,
      );
    }

    return Stack(
      children: [
        RefreshIndicator(
          onRefresh: vm.load,
          child: body,
        ),
        Positioned(
          left: 18,
          bottom: 18,
          child: FilledButton.tonalIcon(
            onPressed: () => _openVoiceShopping(context),
            icon: const Icon(Icons.mic_none_rounded),
            label: const Text('Hold to talk'),
            style: FilledButton.styleFrom(
              minimumSize: const Size(128, 56),
              shape: const StadiumBorder(),
            ),
          ),
        ),
        Positioned(
          right: 18,
          bottom: 18,
          child: FloatingActionButton.extended(
            heroTag: 'shopping-add',
            onPressed: () => _openEditor(context),
            icon: const Icon(Icons.add),
            label: const Text('Add item'),
          ),
        ),
        Positioned(
          right: 158,
          bottom: 22,
          child: FloatingActionButton.small(
            heroTag: 'shopping-photo-add',
            tooltip: 'Add from photo',
            onPressed: () => _addFromPhoto(context),
            child: const Icon(Icons.camera_alt_outlined),
          ),
        ),
      ],
    );
  }
}

class _PhotoProcessingDialog extends StatelessWidget {
  const _PhotoProcessingDialog();

  @override
  Widget build(BuildContext context) => Dialog(
        backgroundColor: AppColors.paper,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        child: const Padding(
          padding: EdgeInsets.symmetric(horizontal: 28, vertical: 26),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              SizedBox(
                width: 42,
                height: 42,
                child: CircularProgressIndicator(strokeWidth: 3),
              ),
              SizedBox(height: 18),
              Text('Identifying ingredients…',
                  style: TextStyle(fontWeight: FontWeight.w800, fontSize: 16)),
              SizedBox(height: 6),
              Text('Please wait while Smart Pantry processes your photo.',
                  textAlign: TextAlign.center,
                  style: TextStyle(color: AppColors.muted, fontSize: 12)),
            ],
          ),
        ),
      );
}

class _ShoppingPhotoDraft {
  _ShoppingPhotoDraft({
    required this.name,
    required this.quantity,
    required this.unit,
  });

  String name;
  String quantity;
  String unit;
}

class _ShoppingPhotoReviewDialog extends StatefulWidget {
  const _ShoppingPhotoReviewDialog({required this.detected});
  final List<RecognizedPantryIngredient> detected;

  @override
  State<_ShoppingPhotoReviewDialog> createState() =>
      _ShoppingPhotoReviewDialogState();
}

class _ShoppingPhotoReviewDialogState extends State<_ShoppingPhotoReviewDialog> {
  late final List<TextEditingController> _names;
  late final List<TextEditingController> _quantities;
  late final List<TextEditingController> _units;
  late final List<bool> _selected;

  @override
  void initState() {
    super.initState();
    _names = widget.detected.map((e) => TextEditingController(text: e.name)).toList();
    _quantities = widget.detected.map((e) => TextEditingController(
      text: (e.estimatedQuantity ?? 1).toString(),
    )).toList();
    _units = widget.detected.map((e) => TextEditingController(
      text: e.unit?.trim().isNotEmpty == true ? e.unit!.trim() : 'item',
    )).toList();
    _selected = List<bool>.filled(widget.detected.length, true);
  }

  @override
  void dispose() {
    for (final c in [..._names, ..._quantities, ..._units]) {
      c.dispose();
    }
    super.dispose();
  }

  void _submit() {
    final drafts = <_ShoppingPhotoDraft>[];
    for (var i = 0; i < widget.detected.length; i++) {
      if (!_selected[i]) continue;
      final name = _names[i].text.trim();
      final quantity = double.tryParse(_quantities[i].text.trim());
      final unit = _units[i].text.trim();
      if (name.isEmpty || quantity == null || quantity <= 0 || unit.isEmpty) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Enter a valid name, quantity and unit.')),
        );
        return;
      }
      drafts.add(_ShoppingPhotoDraft(
        name: name,
        quantity: quantity.toString(),
        unit: unit,
      ));
    }
    if (drafts.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Select at least one ingredient.')),
      );
      return;
    }
    Navigator.pop(context, drafts);
  }

  @override
  Widget build(BuildContext context) {
    final screenSize = MediaQuery.sizeOf(context);
    final compact = screenSize.width < 400;

    return Dialog(
      backgroundColor: AppColors.paper,
      surfaceTintColor: Colors.transparent,
      insetPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 24),
      clipBehavior: Clip.antiAlias,
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxWidth: 520,
          maxHeight: screenSize.height * 0.82,
        ),
        child: Padding(
          padding: EdgeInsets.fromLTRB(
            compact ? 14 : 20,
            16,
            compact ? 14 : 20,
            12,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  const Expanded(
                    child: Text(
                      'Review detected ingredients',
                      style: TextStyle(
                        fontSize: 20,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                  IconButton(
                    tooltip: 'Close',
                    visualDensity: VisualDensity.compact,
                    onPressed: () => Navigator.pop(context),
                    icon: const Icon(Icons.close),
                  ),
                ],
              ),
              const SizedBox(height: 4),
              const Text(
                'Select the ingredients to add to your Shopping List.',
                style: TextStyle(color: AppColors.muted, fontSize: 12),
              ),
              Align(
                alignment: Alignment.centerRight,
                child: TextButton.icon(
                  onPressed: () => setState(() {
                    final selectAll =
                        !_selected.every((selected) => selected);
                    for (var i = 0; i < _selected.length; i++) {
                      _selected[i] = selectAll;
                    }
                  }),
                  icon: Icon(
                    _selected.every((selected) => selected)
                        ? Icons.deselect
                        : Icons.select_all,
                  ),
                  label: Text(
                    _selected.every((selected) => selected)
                        ? 'Clear all'
                        : 'Select all',
                  ),
                ),
              ),
              const SizedBox(height: 4),
              Expanded(
                child: ListView.separated(
                  padding: EdgeInsets.zero,
                  itemCount: widget.detected.length,
                  keyboardDismissBehavior:
                      ScrollViewKeyboardDismissBehavior.onDrag,
                  separatorBuilder: (_, __) => const Divider(height: 12),
                  itemBuilder: (context, i) => Row(
                    crossAxisAlignment: CrossAxisAlignment.center,
                    children: [
                      SizedBox(
                        width: 32,
                        child: Checkbox(
                          value: _selected[i],
                          materialTapTargetSize:
                              MaterialTapTargetSize.shrinkWrap,
                          onChanged: (value) => setState(
                            () => _selected[i] = value ?? false,
                          ),
                        ),
                      ),
                      const SizedBox(width: 4),
                      Expanded(
                        flex: 5,
                        child: TextField(
                          controller: _names[i],
                          textCapitalization: TextCapitalization.words,
                          textInputAction: TextInputAction.next,
                          style: const TextStyle(fontSize: 13),
                          decoration: InputDecoration(
                            labelText: compact ? 'Name' : 'Ingredient name',
                            isDense: true,
                            contentPadding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 10,
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 6),
                      Expanded(
                        flex: 2,
                        child: TextField(
                          controller: _quantities[i],
                          keyboardType:
                              const TextInputType.numberWithOptions(
                            decimal: true,
                          ),
                          textInputAction: TextInputAction.next,
                          style: const TextStyle(fontSize: 13),
                          decoration: const InputDecoration(
                            labelText: 'Qty',
                            isDense: true,
                            contentPadding: EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 10,
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 6),
                      Expanded(
                        flex: 2,
                        child: TextField(
                          controller: _units[i],
                          textInputAction: TextInputAction.done,
                          style: const TextStyle(fontSize: 13),
                          decoration: const InputDecoration(
                            labelText: 'Unit',
                            isDense: true,
                            contentPadding: EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 10,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 12),
              SafeArea(
                top: false,
                child: Row(
                  children: [
                    Expanded(
                      child: OutlinedButton(
                        onPressed: () => Navigator.pop(context),
                        child: const Text('Cancel'),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      flex: 2,
                      child: FilledButton(
                        onPressed: _submit,
                        child: const Text(
                          'Add selected items',
                          textAlign: TextAlign.center,
                        ),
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
  }
}

class _ShoppingEmptyState extends StatelessWidget {
  const _ShoppingEmptyState();

  @override
  Widget build(BuildContext context) => Center(
    child: Padding(
      padding: const EdgeInsets.fromLTRB(28, 32, 28, 120),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 420),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 92,
              height: 92,
              decoration: const BoxDecoration(
                shape: BoxShape.circle,
                color: AppColors.cream,
              ),
              child: const Icon(
                Icons.shopping_basket_outlined,
                size: 44,
                color: AppColors.primary,
              ),
            ),
            const SizedBox(height: 24),
            Text(
              'Nothing to buy yet',
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.headlineSmall
                  ?.copyWith(fontWeight: FontWeight.w800),
            ),
            const SizedBox(height: 10),
            const Text(
              'Items you add manually and ingredients missing from recipes will appear here. Purchases made outside this list can still be added directly from Pantry.',
              textAlign: TextAlign.center,
              style: TextStyle(color: AppColors.muted, height: 1.45),
            ),
            const SizedBox(height: 18),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
              decoration: BoxDecoration(
                color: AppColors.cream,
                borderRadius: BorderRadius.circular(14),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: const [
                  Icon(
                    Icons.lightbulb_outline,
                    size: 18,
                    color: AppColors.primary,
                  ),
                  SizedBox(width: 8),
                  Flexible(
                    child: Text(
                      'Use + Add item to start your list.',
                      style: TextStyle(fontWeight: FontWeight.w600),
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
}

int _estimatedShelfLifeDays(String name) {
  final lower = name.trim().toLowerCase();
  if (lower.contains('bread')) return 5;
  if (lower.contains('milk') || lower.contains('yogurt')) return 7;
  if (lower.contains('cheese')) return 14;
  if (lower.contains('egg')) return 21;
  if (lower.contains('chicken') || lower.contains('beef') ||
      lower.contains('pork') || lower.contains('fish') ||
      lower.contains('meat') || lower.contains('shrimp') ||
      lower.contains('prawn')) return 2;
  if (lower.contains('spinach') || lower.contains('lettuce') ||
      lower.contains('bok choy') || lower.contains('broccoli') ||
      lower.contains('cabbage') || lower.contains('cucumber') ||
      lower.contains('tomato') || lower.contains('pepper') ||
      lower.contains('onion')) return 5;
  if (lower.contains('carrot') || lower.contains('potato') ||
      lower.contains('garlic')) return 14;
  if (lower.contains('banana') || lower.contains('apple') ||
      lower.contains('orange') || lower.contains('mango') ||
      lower.contains('grape')) return 7;
  if (lower.contains('rice') || lower.contains('flour') ||
      lower.contains('pasta') || lower.contains('noodle')) return 90;
  return 7;
}

DateTime _estimatedExpiry(String name, DateTime purchaseDate) =>
    purchaseDate.add(Duration(days: _estimatedShelfLifeDays(name)));

class _PantryReviewDraft {
  _PantryReviewDraft({
    required this.item,
    required this.purchaseDate,
  }) : expiryDate = _estimatedExpiry(item.name, purchaseDate);

  final ShoppingItem item;
  DateTime purchaseDate;
  DateTime? expiryDate;
  bool expiryEdited = false;
}

class _PurchasedPantryReviewSheet extends StatefulWidget {
  const _PurchasedPantryReviewSheet({required this.items});

  final List<ShoppingItem> items;

  @override
  State<_PurchasedPantryReviewSheet> createState() =>
      _PurchasedPantryReviewSheetState();
}

class _PurchasedPantryReviewSheetState
    extends State<_PurchasedPantryReviewSheet> {
  late final List<_PantryReviewDraft> _drafts;
  bool _saving = false;
  int _totalAdded = 0;

  @override
  void initState() {
    super.initState();
    _drafts = widget.items
        .map(
          (item) => _PantryReviewDraft(
            item: item,
            purchaseDate: item.purchasedAt?.toLocal() ?? DateTime.now(),
          ),
        )
        .toList();
  }

  Future<DateTime?> _showDateTimeEditor({
    required String title,
    required DateTime initial,
  }) async {
    var selectedDate = initial;
    var hour = initial.hour;
    var minute = initial.minute;

    return showModalBottomSheet<DateTime>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      showDragHandle: true,
      builder: (sheetContext) => StatefulBuilder(
        builder: (context, setSheetState) => FractionallySizedBox(
          heightFactor: .92,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(18, 2, 18, 18),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: Theme.of(context).textTheme.titleLarge?.copyWith(
                        fontWeight: FontWeight.w900,
                      ),
                ),
                const SizedBox(height: 8),
                const Text(
                  'Choose the date and time here, then save once.',
                  style: TextStyle(color: AppColors.muted),
                ),
                const SizedBox(height: 8),
                Expanded(
                  child: SingleChildScrollView(
                    child: Column(
                      children: [
                        CalendarDatePicker(
                          initialDate: selectedDate,
                          firstDate: DateTime(2020),
                          lastDate: DateTime.now().add(
                            const Duration(days: 3650),
                          ),
                          onDateChanged: (value) =>
                              setSheetState(() => selectedDate = value),
                        ),
                        const SizedBox(height: 6),
                        Row(
                          children: [
                            Expanded(
                              child: InputDecorator(
                                decoration:
                                    const InputDecoration(labelText: 'Hour'),
                                child: DropdownButtonHideUnderline(
                                  child: DropdownButton<int>(
                                    value: hour,
                                    isExpanded: true,
                                    items: [
                                      for (var value = 0; value < 24; value++)
                                        DropdownMenuItem(
                                          value: value,
                                          child: Text(
                                            value.toString().padLeft(2, '0'),
                                          ),
                                        ),
                                    ],
                                    onChanged: (value) {
                                      if (value != null) {
                                        setSheetState(() => hour = value);
                                      }
                                    },
                                  ),
                                ),
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: InputDecorator(
                                decoration:
                                    const InputDecoration(labelText: 'Minute'),
                                child: DropdownButtonHideUnderline(
                                  child: DropdownButton<int>(
                                    value: minute,
                                    isExpanded: true,
                                    items: [
                                      for (var value = 0; value < 60; value++)
                                        DropdownMenuItem(
                                          value: value,
                                          child: Text(
                                            value.toString().padLeft(2, '0'),
                                          ),
                                        ),
                                    ],
                                    onChanged: (value) {
                                      if (value != null) {
                                        setSheetState(() => minute = value);
                                      }
                                    },
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 14),
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton(
                        onPressed: () => Navigator.pop(sheetContext),
                        child: const Text('Cancel'),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: FilledButton(
                        onPressed: () => Navigator.pop(
                          sheetContext,
                          DateTime(
                            selectedDate.year,
                            selectedDate.month,
                            selectedDate.day,
                            hour,
                            minute,
                          ),
                        ),
                        child: const Text('Save date & time'),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Future<void> _changePurchase(_PantryReviewDraft draft) async {
    final value = await _showDateTimeEditor(
      title: 'When did you buy it?',
      initial: draft.purchaseDate,
    );
    if (value == null || !mounted) return;
    setState(() {
      draft.purchaseDate = value;
      if (!draft.expiryEdited) {
        draft.expiryDate = _estimatedExpiry(draft.item.name, value);
      }
    });
  }

  Future<void> _changeExpiry(_PantryReviewDraft draft) async {
    final value = await _showDateTimeEditor(
      title: 'Expiry date',
      initial: draft.expiryDate ?? _estimatedExpiry(draft.item.name, draft.purchaseDate),
    );
    if (value == null || !mounted) return;
    setState(() {
      draft.expiryDate = value;
      draft.expiryEdited = true;
    });
  }

  Future<void> _addAllToPantry() async {
    if (_saving || _drafts.isEmpty) return;
    setState(() => _saving = true);

    final pantry = context.read<PantryViewModel>();
    final shopping = context.read<ShoppingViewModel>();
    final successfulIds = <String>[];
    String? failure;

    for (final draft in List<_PantryReviewDraft>.from(_drafts)) {
      final ok = await pantry.save(
        PantryItem(
          id: 'new',
          name: draft.item.name,
          quantity: draft.item.quantity,
          unit: draft.item.unit,
          purchaseDate: draft.purchaseDate,
          expiryDate: draft.expiryDate,
          source: 'shopping_list',
        ),
        isNew: true,
      );
      if (!ok) {
        failure = pantry.error ?? 'Could not add this item to Pantry.';
        break;
      }
      successfulIds.add(draft.item.id);
    }

    if (successfulIds.isNotEmpty) {
      final removed = await shopping.deleteSelected(successfulIds);
      if (!mounted) return;
      if (!removed) {
        setState(() => _saving = false);
        showError(
          context,
          shopping.error ??
              'Items were added to Pantry, but the shopping list could not be updated.',
        );
        return;
      }
      _totalAdded += successfulIds.length;
      _drafts.removeWhere(
        (draft) => successfulIds.contains(draft.item.id),
      );
    }

    if (!mounted) return;
    if (_drafts.isEmpty) {
      Navigator.pop(context, _totalAdded);
      return;
    }

    setState(() => _saving = false);
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          successfulIds.isEmpty
              ? (failure ?? 'Could not add items to Pantry.')
              : '${successfulIds.length} item(s) added. '
                  'The remaining item(s) stayed here so you can retry. '
                  '${failure ?? ''}',
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) => Padding(
        padding: EdgeInsets.fromLTRB(
          18,
          0,
          18,
          MediaQuery.viewInsetsOf(context).bottom + 20,
        ),
        child: Column(
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    'Review pantry items',
                    style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                          fontWeight: FontWeight.w900,
                        ),
                  ),
                ),
                IconButton(
                  tooltip: 'Close',
                  onPressed: _saving ? null : () => Navigator.pop(context),
                  icon: const Icon(Icons.close),
                ),
              ],
            ),
            const Align(
              alignment: Alignment.centerLeft,
              child: Text(
                'Expiry is estimated automatically. Change it only if you know the actual date.',
                style: TextStyle(color: AppColors.muted),
              ),
            ),
            const SizedBox(height: 12),
            Expanded(
              child: ListView.separated(
                itemCount: _drafts.length,
                separatorBuilder: (_, __) => const SizedBox(height: 10),
                itemBuilder: (context, index) {
                  final draft = _drafts[index];
                  return Card(
                    child: Padding(
                      padding: const EdgeInsets.all(12),
                      child: Column(
                        children: [
                          Row(
                            children: [
                              IngredientThumbnail(
                                name: draft.item.name,
                                size: 50,
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      draft.item.name,
                                      style: const TextStyle(
                                        fontWeight: FontWeight.w900,
                                      ),
                                    ),
                                    Text(
                                      '${quantityLabel(draft.item.quantity)} '
                                      '${draft.item.unit}',
                                      style: const TextStyle(
                                        color: AppColors.muted,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 10),
                          _PantryReviewDateTimeField(
                            label: 'Bought',
                            value: draft.purchaseDate,
                            onTap: () => _changePurchase(draft),
                          ),
                          const SizedBox(height: 8),
                          _PantryReviewDateTimeField(
                            label: draft.expiryEdited ? 'Expiry' : 'Estimated expiry',
                            value: draft.expiryDate,
                            onTap: () => _changeExpiry(draft),
                          ),
                        ],
                      ),
                    ),
                  );
                },
              ),
            ),
            const SizedBox(height: 12),
            SizedBox(
              width: double.infinity,
              child: FilledButton.icon(
                onPressed: _saving ? null : _addAllToPantry,
                icon: _saving
                    ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: Colors.white,
                        ),
                      )
                    : const Icon(Icons.inventory_2_outlined),
                label: Text(
                  _saving
                      ? 'Adding to Pantry…'
                      : 'Add all ${_drafts.length} to Pantry',
                ),
              ),
            ),
          ],
        ),
      );
}

class _PantryReviewDateTimeField extends StatelessWidget {
  const _PantryReviewDateTimeField({
    required this.label,
    required this.value,
    required this.onTap,
  });

  final String label;
  final DateTime? value;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.fromLTRB(12, 8, 4, 8),
          decoration: BoxDecoration(
            color: AppColors.paper,
            border: Border.all(
              color: AppColors.ink.withValues(alpha: .24),
              width: 1.2,
            ),
            borderRadius: BorderRadius.circular(16),
          ),
          child: Row(
            children: [
              const Icon(
                Icons.event_available_outlined,
                color: AppColors.primary,
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      label,
                      style: const TextStyle(
                        color: AppColors.muted,
                        fontSize: 11,
                      ),
                    ),
                    Text(
                      value == null
                          ? 'Not set'
                          : DateFormat('d MMM yyyy, h:mm a')
                              .format(value!.toLocal()),
                      style: const TextStyle(fontWeight: FontWeight.w800),
                    ),
                  ],
                ),
              ),
              const Padding(
                padding: EdgeInsets.symmetric(horizontal: 8),
                child: Text(
                  'Change',
                  style: TextStyle(
                    color: AppColors.primary,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
            ],
          ),
        ),
      );
}

class _Summary extends StatelessWidget {
  const _Summary({
    required this.label,
    required this.value,
    required this.color,
    required this.icon,
  });
  final String label;
  final int value;
  final Color color;
  final IconData icon;

  @override
  Widget build(BuildContext context) => Card(
        child: Padding(
          padding: const EdgeInsets.all(18),
          child: Row(
            children: [
              CircleAvatar(
                backgroundColor: color.withValues(alpha: .13),
                child: Icon(icon, color: color),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('$value', style: TextStyle(color: color, fontSize: 18, fontWeight: FontWeight.w900)),
                    Text(label, style: const TextStyle(fontWeight: FontWeight.w700)),
                  ],
                ),
              ),
            ],
          ),
        ),
      );
}

class _ShoppingTile extends StatelessWidget {
  const _ShoppingTile({
    required this.item,
    required this.onToggle,
    required this.onEdit,
    required this.onDelete,
    this.onMoveToPantry,
    required this.selected,
    required this.selectionMode,
    required this.onSelect,
  });

  final ShoppingItem item;
  final VoidCallback onToggle;
  final VoidCallback onEdit;
  final VoidCallback onDelete;
  final VoidCallback? onMoveToPantry;
  final bool selected;
  final bool selectionMode;
  final VoidCallback onSelect;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 9),
    child: Container(
      decoration: BoxDecoration(
        color: selected ? AppColors.peach : AppColors.paper,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: AppColors.ink.withValues(alpha: .10),
          width: 1,
        ),
      ),
      child: Material(
        color: Colors.transparent,
        borderRadius: BorderRadius.circular(18),
        child: InkWell(
          borderRadius: BorderRadius.circular(18),
          onTap: selectionMode ? onSelect : onEdit,
          onLongPress: onSelect,
          child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
          child: Row(
            children: [
              Checkbox(
                value: selectionMode ? selected : item.isPurchased,
                onChanged: (_) => selectionMode ? onSelect() : onToggle(),
              ),
              IngredientThumbnail(name: item.name, size: 50),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      item.name,
                      style: TextStyle(
                        fontWeight: FontWeight.w800,
                        decoration: item.isPurchased
                            ? TextDecoration.lineThrough
                            : null,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      '${quantityLabel(item.quantity)} ${item.unit} • ${item.recipeTitle ?? item.source}',
                      style: const TextStyle(
                        color: AppColors.muted,
                        fontSize: 12,
                      ),
                    ),
                  ],
                ),
              ),
              if (onMoveToPantry != null)
                IconButton(
                  tooltip: 'Add to pantry',
                  onPressed: onMoveToPantry,
                  icon: const Icon(
                    Icons.move_to_inbox_outlined,
                    color: AppColors.green,
                  ),
                ),
              PopupMenuButton<String>(
                tooltip: 'More actions',
                onSelected: (value) {
                  if (value == 'edit') onEdit();
                  if (value == 'delete') onDelete();
                },
                itemBuilder: (_) => const [
                  PopupMenuItem(value: 'edit', child: Text('Edit')),
                  PopupMenuItem(value: 'delete', child: Text('Delete')),
                ],
              ),
            ],
          ),
          ),
        ),
      ),
    ),
  );
}

class _ShoppingItemEditor extends StatefulWidget {
  const _ShoppingItemEditor({this.item});
  final ShoppingItem? item;

  @override
  State<_ShoppingItemEditor> createState() => _ShoppingItemEditorState();
}

class _ShoppingItemEditorState extends State<_ShoppingItemEditor> {
  final _key = GlobalKey<FormState>();
  late final TextEditingController _name = TextEditingController(
    text: widget.item?.name ?? '',
  );
  late final TextEditingController _quantity = TextEditingController(
    text: widget.item == null ? '1' : quantityLabel(widget.item!.quantity),
  );
  late final TextEditingController _unit = TextEditingController(
    text: widget.item?.unit ?? 'piece',
  );

  @override
  void dispose() {
    _name.dispose();
    _quantity.dispose();
    _unit.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (!_key.currentState!.validate()) return;
    final vm = context.read<ShoppingViewModel>();
    final ok = widget.item == null
        ? await vm.add(_name.text, double.parse(_quantity.text), _unit.text)
        : await vm.edit(
            ShoppingItem(
              id: widget.item!.id,
              name: _name.text,
              quantity: double.parse(_quantity.text),
              unit: _unit.text,
              isPurchased: widget.item!.isPurchased,
              recipeId: widget.item!.recipeId,
              source: widget.item!.source,
              recipeTitle: widget.item!.recipeTitle,
              purchasedAt: widget.item!.purchasedAt,
            ),
          );
    if (!mounted) return;
    if (ok) {
      Navigator.pop(context);
    } else {
      showError(context, vm.error);
    }
  }

  @override
  Widget build(BuildContext context) => Padding(
    padding: EdgeInsets.fromLTRB(
      20,
      24,
      20,
      MediaQuery.viewInsetsOf(context).bottom + 24,
    ),
    child: SingleChildScrollView(
      child: Form(
        key: _key,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    widget.item == null
                        ? 'Add shopping item'
                        : 'Edit shopping item',
                    style: Theme.of(context).textTheme.headlineSmall
                        ?.copyWith(fontWeight: FontWeight.w800),
                  ),
                ),
                IconButton(
                  tooltip: 'Close',
                  onPressed: () => Navigator.pop(context),
                  icon: const Icon(Icons.close),
                ),
              ],
            ),
            const SizedBox(height: 18),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  flex: 5,
                  child: TextFormField(
                    controller: _name,
                    textCapitalization: TextCapitalization.words,
                    decoration: const InputDecoration(
                      labelText: 'Ingredient name',
                      isDense: true,
                    ),
                    validator: (v) =>
                        v?.trim().isEmpty == true ? 'Required' : null,
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  flex: 2,
                  child: TextFormField(
                    controller: _quantity,
                    keyboardType: const TextInputType.numberWithOptions(
                      decimal: true,
                    ),
                    decoration: const InputDecoration(
                      labelText: 'Qty',
                      isDense: true,
                    ),
                    validator: (v) =>
                        (double.tryParse(v ?? '') ?? 0) <= 0 ? 'Invalid' : null,
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  flex: 2,
                  child: TextFormField(
                    controller: _unit,
                    decoration: const InputDecoration(
                      labelText: 'Unit',
                      isDense: true,
                    ),
                    validator: (v) =>
                        v?.trim().isEmpty == true ? 'Required' : null,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 18),
            FilledButton(
              onPressed: context.watch<ShoppingViewModel>().isLoading
                  ? null
                  : _save,
              child: const Text('Save item'),
            ),
          ],
        ),
      ),
    ),
  );
}
