import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import '../../core/theme/app_theme.dart';
import '../../data/models/models.dart';
import '../../viewmodels/viewmodels.dart';
import '../pantry/pantry_screen.dart';
import '../widgets/common_widgets.dart';
import '../widgets/ingredient_thumbnail.dart';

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

  Future<DateTime?> _chooseDateTime(
    BuildContext context,
    DateTime initial,
  ) async {
    final date = await showDatePicker(
      context: context,
      initialDate: initial,
      firstDate: DateTime(2020),
      lastDate: DateTime.now().add(const Duration(days: 3650)),
    );
    if (date == null || !context.mounted) return null;
    final time = await showTimePicker(
      context: context,
      initialTime: TimeOfDay.fromDateTime(initial),
      helpText: 'Choose purchase time',
    );
    if (time == null) return null;
    return DateTime(date.year, date.month, date.day, time.hour, time.minute);
  }

  Future<DateTime?> _confirmPurchaseTime(BuildContext context) async {
    final now = DateTime.now();
    final choice = await showDialog<String>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Row(
          children: [
            const Expanded(child: Text('Purchase date & time')),
            IconButton(
              tooltip: 'Close',
              onPressed: () => Navigator.pop(dialogContext),
              icon: const Icon(Icons.close),
            ),
          ],
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Smart Pantry will use the current date and time for this purchase. Do you want to change it?',
            ),
            const SizedBox(height: 14),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: const Color(0xFFFFF2EA),
                borderRadius: BorderRadius.circular(14),
              ),
              child: Text(
                DateFormat('d MMM yyyy, h:mm a').format(now),
                style: const TextStyle(fontWeight: FontWeight.w900),
              ),
            ),
          ],
        ),
        actions: [
          Row(
            children: [
              Expanded(
                child: FilledButton(
                  style: FilledButton.styleFrom(
                    minimumSize: const Size(0, 52),
                    backgroundColor: const Color(0xFFE3F2E8),
                    foregroundColor: AppColors.green,
                  ),
                  onPressed: () => Navigator.pop(dialogContext, 'change'),
                  child: const Text(
                    'Change date/time',
                    textAlign: TextAlign.center,
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: FilledButton(
                  style: FilledButton.styleFrom(minimumSize: const Size(0, 52)),
                  onPressed: () => Navigator.pop(dialogContext, 'current'),
                  child: const Text('Use current', textAlign: TextAlign.center),
                ),
              ),
            ],
          ),
        ],
      ),
    );
    if (choice == null || choice == 'cancel' || !context.mounted) return null;
    if (choice == 'current') return now;
    return _chooseDateTime(context, now);
  }

  Future<void> _moveToPantry(BuildContext context, ShoppingItem item) async {
    final purchaseTime = await _confirmPurchaseTime(context);
    if (purchaseTime == null || !context.mounted) return;

    final pantry = context.read<PantryViewModel>();
    final saved = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (_) => ChangeNotifierProvider.value(
        value: pantry,
        child: PantryItemForm(
          item: PantryItem(
            id: 'new',
            name: item.name,
            quantity: item.quantity,
            unit: item.unit,
            purchaseDate: purchaseTime,
            source: 'shopping_list',
          ),
          confirmBeforeSave: true,
          reviewMessage: 'This item came from your shopping list. The purchase date and time are prefilled; change anything before adding it to Pantry.',
        ),
      ),
    );
    if (saved == true && context.mounted) {
      await context.read<ShoppingViewModel>().delete(item.id);
      if (!context.mounted) return;
      context.read<RecipeViewModel>().refreshRecommendations();
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('${item.name} was added to Pantry.')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final vm = context.watch<ShoppingViewModel>();
    final active = vm.items.where((item) => !item.isPurchased).toList();
    final purchased = vm.items.where((item) => item.isPurchased).toList();
    _selected.removeWhere((id) => !vm.items.any((item) => item.id == id));
    final selectionMode = _selected.isNotEmpty;

    return Stack(
      children: [
        RefreshIndicator(
          onRefresh: vm.load,
          child: vm.isLoading && vm.items.isEmpty
              ? const Center(child: CircularProgressIndicator())
              : vm.items.isEmpty
              ? const CustomScrollView(
                  physics: AlwaysScrollableScrollPhysics(),
                  slivers: [
                    SliverFillRemaining(
                      hasScrollBody: false,
                      child: _ShoppingEmptyState(),
                    ),
                  ],
                )
              : ListView(
                  padding: const EdgeInsets.fromLTRB(18, 10, 18, 100),
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: _Summary(
                            label: 'Remaining',
                            value: active.length,
                            color: AppColors.primary,
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: _Summary(
                            label: 'Purchased',
                            value: purchased.length,
                            color: AppColors.green,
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
                            _selected.length == vm.items.length
                                ? 'Clear'
                                : 'Select All',
                          ),
                        ),
                      ],
                    ),
                    if (selectionMode)
                      Card(
                        color: const Color(0xFFFFECDD),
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
                                  final ok = await vm.completeSelected(
                                    _selected,
                                  );
                                  if (ok && mounted) setState(_selected.clear);
                                },
                                icon: const Icon(Icons.done_all),
                                label: const Text('Complete'),
                              ),
                              IconButton(
                                tooltip: 'Delete selected',
                                onPressed: () async {
                                  final ok = await vm.deleteSelected(_selected);
                                  if (ok && mounted) setState(_selected.clear);
                                },
                                icon: const Icon(Icons.delete_outline),
                              ),
                            ],
                          ),
                        ),
                      ),
                    const SizedBox(height: 10),
                    ...active.map(
                      (item) => _ShoppingTile(
                        item: item,
                        onToggle: () => vm.toggle(item),
                        onEdit: () => _openEditor(context, item),
                        onDelete: () => vm.delete(item.id),
                        selected: _selected.contains(item.id),
                        selectionMode: selectionMode,
                        onSelect: () => _toggleSelection(item.id),
                      ),
                    ),
                    if (purchased.isNotEmpty) ...[
                      const SizedBox(height: 22),
                      const SectionTitle('Purchased'),
                      const SizedBox(height: 4),
                      const Text(
                        'Move purchased items to Pantry when you bring them home.',
                        style: TextStyle(color: AppColors.muted, fontSize: 11),
                      ),
                      const SizedBox(height: 10),
                      ...purchased.map(
                        (item) => _ShoppingTile(
                          item: item,
                          onToggle: () => vm.toggle(item),
                          onEdit: () => _openEditor(context, item),
                          onDelete: () => vm.delete(item.id),
                          onMoveToPantry: () => _moveToPantry(context, item),
                          selected: _selected.contains(item.id),
                          selectionMode: selectionMode,
                          onSelect: () => _toggleSelection(item.id),
                        ),
                      ),
                    ],
                  ],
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
      ],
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
                color: AppColors.peach,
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
                color: const Color(0xFFFFF2EA),
                borderRadius: BorderRadius.circular(14),
              ),
              child: const Row(
                mainAxisSize: MainAxisSize.min,
                children: [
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

class _Summary extends StatelessWidget {
  const _Summary({
    required this.label,
    required this.value,
    required this.color,
  });
  final String label;
  final int value;
  final Color color;

  @override
  Widget build(BuildContext context) => Card(
    child: Padding(
      padding: const EdgeInsets.all(18),
      child: Row(
        children: [
          CircleAvatar(
            backgroundColor: color.withValues(alpha: .13),
            child: Text(
              '$value',
              style: TextStyle(color: color, fontWeight: FontWeight.w800),
            ),
          ),
          const SizedBox(width: 12),
          Text(label, style: const TextStyle(fontWeight: FontWeight.w700)),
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
    child: Card(
      color: selected ? const Color(0xFFFFF1E7) : null,
      child: InkWell(
        borderRadius: BorderRadius.circular(18),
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
                    if (item.purchasedAt != null)
                      Text(
                        'Purchased ${DateFormat('d MMM, h:mm a').format(item.purchasedAt!.toLocal())}',
                        style: const TextStyle(
                          color: AppColors.muted,
                          fontSize: 10,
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
            TextFormField(
              controller: _name,
              decoration: const InputDecoration(labelText: 'Item name'),
              validator: (v) => v?.trim().isEmpty == true ? 'Required' : null,
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: TextFormField(
                    controller: _quantity,
                    keyboardType: const TextInputType.numberWithOptions(
                      decimal: true,
                    ),
                    decoration: const InputDecoration(labelText: 'Quantity'),
                    validator: (v) =>
                        (double.tryParse(v ?? '') ?? 0) <= 0 ? 'Invalid' : null,
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: TextFormField(
                    controller: _unit,
                    decoration: const InputDecoration(labelText: 'Unit'),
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
