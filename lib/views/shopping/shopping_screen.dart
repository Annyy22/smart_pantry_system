import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/theme/app_theme.dart';
import '../../data/models/models.dart';
import '../../viewmodels/viewmodels.dart';
import '../pantry/pantry_screen.dart';
import '../widgets/common_widgets.dart';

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
      builder: (_) => ChangeNotifierProvider.value(
        value: shopping,
        child: _ShoppingItemEditor(item: item),
      ),
    );
  }

  Future<void> _moveToPantry(BuildContext context, ShoppingItem item) async {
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
            source: 'shopping_list',
          ),
        ),
      ),
    );
    if (saved == true && context.mounted) {
      await context.read<ShoppingViewModel>().delete(item.id);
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
              ? ListView(
                  children: [
                    SizedBox(
                      height: MediaQuery.sizeOf(context).height * .6,
                      child: EmptyState(
                        icon: Icons.shopping_basket_outlined,
                        title: 'Your shopping list is empty',
                        message: 'Add items manually or cook a recipe to generate shortages.',
                        action: FilledButton.icon(
                          onPressed: () => _openEditor(context),
                          icon: const Icon(Icons.add),
                          label: const Text('Add an item'),
                        ),
                      ),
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
                          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                          child: Row(
                            children: [
                              Expanded(
                                child: Text(
                                  '${_selected.length} selected',
                                  style: const TextStyle(fontWeight: FontWeight.w800),
                                ),
                              ),
                              TextButton.icon(
                                onPressed: () async {
                                  final ok = await vm.completeSelected(_selected);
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
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
        child: Row(
          children: [
            Checkbox(
              value: selectionMode ? selected : item.isPurchased,
              onChanged: (_) => selectionMode ? onSelect() : onToggle(),
            ),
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
            IconButton(
              onPressed: onEdit,
              icon: const Icon(Icons.edit_outlined),
            ),
            IconButton(
              onPressed: onDelete,
              icon: const Icon(Icons.delete_outline),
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
    child: Form(
      key: _key,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            widget.item == null ? 'Add shopping item' : 'Edit shopping item',
            style: Theme.of(context).textTheme.headlineSmall
                ?.copyWith(fontWeight: FontWeight.w800),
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
          FilledButton(onPressed: _save, child: const Text('Save item')),
        ],
      ),
    ),
  );
}
