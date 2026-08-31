import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:provider/provider.dart';

import '../../core/theme/app_theme.dart';
import '../../data/models/models.dart';
import '../../viewmodels/viewmodels.dart';
import '../widgets/common_widgets.dart';

class PantryScreen extends StatelessWidget {
  const PantryScreen({super.key});

  Future<void> _openForm(BuildContext context, [PantryItem? item]) async {
    final pantry = context.read<PantryViewModel>();
    final saved = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (_) => ChangeNotifierProvider.value(
        value: pantry,
        child: PantryItemForm(item: item),
      ),
    );
    if (saved == true && context.mounted) {
      ScaffoldMessenger.of(context)
          .showSnackBar(const SnackBar(content: Text('Pantry item saved.')));
    }
  }

  Future<void> _scan(BuildContext context) async {
    final source = await showModalBottomSheet<ImageSource>(
      context: context,
      builder: (context) => SafeArea(
        child: Wrap(
          children: [
            const ListTile(
              title: Text(
                'AI Ingredient Scan',
                style: TextStyle(fontWeight: FontWeight.w800),
              ),
              subtitle: Text(
                'Capture or choose a food image, then verify the detected ingredient.',
              ),
            ),
            ListTile(
              leading: const Icon(Icons.camera_alt_outlined),
              title: const Text('Use camera'),
              onTap: () => Navigator.pop(context, ImageSource.camera),
            ),
            ListTile(
              leading: const Icon(Icons.photo_library_outlined),
              title: const Text('Choose from gallery'),
              onTap: () => Navigator.pop(context, ImageSource.gallery),
            ),
          ],
        ),
      ),
    );
    if (source == null) return;
    final image = await ImagePicker().pickImage(
      source: source,
      imageQuality: 80,
    );
    if (image == null || !context.mounted) return;
    final vm = context.read<PantryViewModel>();
    final recognized = await vm.recognize(
      await image.readAsBytes(),
      image.mimeType ?? 'image/jpeg',
    );
    if (!context.mounted) return;
    if (recognized == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            vm.error ?? 'Recognition unavailable. Verify the item manually.',
          ),
        ),
      );
    }
    await _openForm(
      context,
      PantryItem(
        id: 'new',
        name: recognized ?? '',
        quantity: 1,
        unit: 'piece',
        source: 'ai_scan',
        remark:
            'Image selected: ${image.name}. Verify the recognised item before saving.',
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final vm = context.watch<PantryViewModel>();
    return Stack(
      children: [
        Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(18, 8, 18, 10),
              child: Column(
                children: [
                  TextField(
                    onChanged: vm.search,
                    decoration: const InputDecoration(
                      hintText: 'Search pantry items',
                      prefixIcon: Icon(Icons.search),
                    ),
                  ),
                  const SizedBox(height: 10),
                  SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: Row(
                      children:
                          {
                                'all': 'All ${vm.items.length}',
                                'fresh': 'Fresh ${vm.freshCount}',
                                'expiring': 'Expiring ${vm.expiringCount}',
                                'expired': 'Expired ${vm.expiredCount}',
                                'low': 'Low ${vm.lowStockCount}',
                              }.entries
                              .map(
                                (entry) => Padding(
                                  padding: const EdgeInsets.only(right: 8),
                                  child: ChoiceChip(
                                    label: Text(entry.value),
                                    selected: vm.statusFilter == entry.key,
                                    onSelected: (_) => vm.filter(entry.key),
                                  ),
                                ),
                              )
                              .toList(),
                    ),
                  ),
                ],
              ),
            ),
            Expanded(
              child: vm.isLoading && vm.items.isEmpty
                  ? const Center(child: CircularProgressIndicator())
                  : vm.visibleItems.isEmpty
                  ? EmptyState(
                      icon: Icons.kitchen_outlined,
                      title: 'Your pantry is empty',
                      message: 'Add ingredients manually or scan a food image.',
                      action: FilledButton.icon(
                        onPressed: () => _openForm(context),
                        icon: const Icon(Icons.add),
                        label: const Text('Add first item'),
                      ),
                    )
                  : RefreshIndicator(
                      onRefresh: vm.load,
                      child: ListView.separated(
                        padding: const EdgeInsets.fromLTRB(18, 8, 18, 110),
                        itemCount: vm.visibleItems.length,
                        separatorBuilder: (_, __) => const SizedBox(height: 10),
                        itemBuilder: (context, index) {
                          final item = vm.visibleItems[index];
                          return _PantryTile(
                            item: item,
                            onTap: () => _openForm(context, item),
                            onDelete: () async {
                              final confirmed = await showDialog<bool>(
                                context: context,
                                builder: (context) => AlertDialog(
                                  title: const Text('Remove item?'),
                                  content: Text(
                                    '${item.name} will be removed from your pantry.',
                                  ),
                                  actions: [
                                    TextButton(
                                      onPressed: () =>
                                          Navigator.pop(context, false),
                                      child: const Text('Cancel'),
                                    ),
                                    FilledButton(
                                      onPressed: () =>
                                          Navigator.pop(context, true),
                                      child: const Text('Remove'),
                                    ),
                                  ],
                                ),
                              );
                              if (confirmed == true) await vm.delete(item.id);
                            },
                          );
                        },
                      ),
                    ),
            ),
          ],
        ),
        Positioned(
          right: 18,
          bottom: 18,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              FloatingActionButton.small(
                heroTag: 'scan-pantry',
                onPressed: () => _scan(context),
                backgroundColor: AppColors.green,
                foregroundColor: Colors.white,
                child: const Icon(Icons.document_scanner_outlined),
              ),
              const SizedBox(height: 10),
              FloatingActionButton.extended(
                heroTag: 'add-pantry',
                onPressed: () => _openForm(context),
                icon: const Icon(Icons.add),
                label: const Text('Add item'),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _PantryTile extends StatelessWidget {
  const _PantryTile({
    required this.item,
    required this.onTap,
    required this.onDelete,
  });
  final PantryItem item;
  final VoidCallback onTap;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final (label, color, icon) = switch (item.expiryStatus) {
      ExpiryStatus.fresh => ('Fresh', AppColors.green, Icons.eco),
      ExpiryStatus.expiringSoon => (
        'Expiring soon',
        AppColors.amber,
        Icons.schedule,
      ),
      ExpiryStatus.expired => ('Expired', AppColors.red, Icons.warning_amber),
      ExpiryStatus.unknown => (
        'No expiry',
        AppColors.muted,
        Icons.help_outline,
      ),
    };
    return Card(
      child: InkWell(
        borderRadius: BorderRadius.circular(22),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Row(
            children: [
              CircleAvatar(
                radius: 26,
                backgroundColor: color.withValues(alpha: .12),
                child: Icon(icon, color: color),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            item.name,
                            style: const TextStyle(
                              fontWeight: FontWeight.w800,
                              fontSize: 16,
                            ),
                          ),
                        ),
                        if (item.isLowStock)
                          const Padding(
                            padding: EdgeInsets.only(left: 6),
                            child: Icon(
                              Icons.inventory_2_outlined,
                              color: AppColors.red,
                              size: 18,
                            ),
                          ),
                      ],
                    ),
                    const SizedBox(height: 5),
                    Text(
                      '${quantityLabel(item.quantity)} ${item.unit} • ${item.category}',
                      style: const TextStyle(color: AppColors.muted),
                    ),
                    const SizedBox(height: 7),
                    Text(
                      label,
                      style: TextStyle(
                        color: color,
                        fontWeight: FontWeight.w700,
                        fontSize: 12,
                      ),
                    ),
                  ],
                ),
              ),
              IconButton(
                onPressed: onDelete,
                icon: const Icon(Icons.delete_outline),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class PantryItemForm extends StatefulWidget {
  const PantryItemForm({super.key, this.item});
  final PantryItem? item;

  @override
  State<PantryItemForm> createState() => _PantryItemFormState();
}

class _PantryItemFormState extends State<PantryItemForm> {
  static const _categories = [
    'vegetables',
    'fruits',
    'meat',
    'dairy',
    'grains',
    'spices',
    'beverages',
    'other',
  ];
  final _key = GlobalKey<FormState>();
  late final TextEditingController _name;
  late final TextEditingController _quantity;
  late final TextEditingController _unit;
  late final TextEditingController _brand;
  late final TextEditingController _threshold;
  late final TextEditingController _remark;
  late String _category;
  DateTime? _purchaseDate;
  DateTime? _expiryDate;

  bool get _isNew => widget.item == null || widget.item!.id == 'new';

  @override
  void initState() {
    super.initState();
    final item = widget.item;
    _name = TextEditingController(text: item?.name ?? '');
    _quantity = TextEditingController(
      text: item == null ? '1' : quantityLabel(item.quantity),
    );
    _unit = TextEditingController(text: item?.unit ?? 'g');
    _brand = TextEditingController(text: item?.brand ?? '');
    _threshold = TextEditingController(
      text: item == null ? '0' : quantityLabel(item.lowStockThreshold),
    );
    _remark = TextEditingController(text: item?.remark ?? '');
    _category = _categories.contains(item?.category) ? item!.category : 'other';
    _purchaseDate = item?.purchaseDate;
    _expiryDate = item?.expiryDate;
  }

  @override
  void dispose() {
    for (final controller in [
      _name,
      _quantity,
      _unit,
      _brand,
      _threshold,
      _remark,
    ]) {
      controller.dispose();
    }
    super.dispose();
  }

  Future<void> _chooseDate(bool expiry) async {
    final date = await showDatePicker(
      context: context,
      initialDate: expiry
          ? (_expiryDate ?? DateTime.now().add(const Duration(days: 7)))
          : (_purchaseDate ?? DateTime.now()),
      firstDate: DateTime(2020),
      lastDate: DateTime.now().add(const Duration(days: 3650)),
    );
    if (date == null) return;
    setState(() => expiry ? _expiryDate = date : _purchaseDate = date);
  }

  Future<void> _save() async {
    if (!_key.currentState!.validate()) return;
    final existing = widget.item;
    final item = PantryItem(
      id: existing?.id ?? 'new',
      userId: existing?.userId,
      pantryId: existing?.pantryId,
      ingredientId: existing?.ingredientId,
      name: _name.text,
      quantity: double.parse(_quantity.text),
      unit: _unit.text,
      purchaseDate: _purchaseDate,
      expiryDate: _expiryDate,
      category: _category,
      brand: _brand.text,
      remark: _remark.text,
      lowStockThreshold: double.parse(
        _threshold.text.isEmpty ? '0' : _threshold.text,
      ),
      source: existing?.source ?? 'manual',
    );
    final vm = context.read<PantryViewModel>();
    final ok = await vm.save(item, isNew: _isNew);
    if (!mounted) return;
    if (ok) {
      Navigator.pop(context, true);
    } else {
      showError(context, vm.error);
    }
  }

  @override
  Widget build(BuildContext context) {
    final loading = context.watch<PantryViewModel>().isLoading;
    return Padding(
      padding: EdgeInsets.fromLTRB(
        20,
        20,
        20,
        MediaQuery.viewInsetsOf(context).bottom + 20,
      ),
      child: SingleChildScrollView(
        child: Form(
          key: _key,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      _isNew ? 'Add pantry item' : 'Edit pantry item',
                      style: Theme.of(context).textTheme.headlineSmall
                          ?.copyWith(fontWeight: FontWeight.w800),
                    ),
                  ),
                  IconButton(
                    onPressed: () => Navigator.pop(context),
                    icon: const Icon(Icons.close),
                  ),
                ],
              ),
              if (widget.item?.source == 'ai_scan')
                Container(
                  margin: const EdgeInsets.only(top: 10, bottom: 14),
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: const Color(0xFFE7F3EA),
                    borderRadius: BorderRadius.circular(16),
                  ),
                  child: const Row(
                    children: [
                      Icon(Icons.auto_awesome, color: AppColors.green),
                      SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          'Recognition result: verify or correct every field before saving.',
                        ),
                      ),
                    ],
                  ),
                ),
              const SizedBox(height: 14),
              TextFormField(
                controller: _name,
                decoration: const InputDecoration(
                  labelText: 'Ingredient name *',
                ),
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
                      decoration: const InputDecoration(
                        labelText: 'Quantity *',
                      ),
                      validator: (v) => (double.tryParse(v ?? '') ?? -1) < 0
                          ? 'Invalid'
                          : null,
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: TextFormField(
                      controller: _unit,
                      decoration: const InputDecoration(labelText: 'Unit *'),
                      validator: (v) =>
                          v?.trim().isEmpty == true ? 'Required' : null,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              DropdownButtonFormField<String>(
                initialValue: _category,
                decoration: const InputDecoration(labelText: 'Category'),
                items: _categories
                    .map(
                      (value) =>
                          DropdownMenuItem(value: value, child: Text(value)),
                    )
                    .toList(),
                onChanged: (value) =>
                    setState(() => _category = value ?? 'other'),
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _brand,
                decoration: const InputDecoration(
                  labelText: 'Brand (optional)',
                ),
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: _DateField(
                      label: 'Purchase date',
                      date: _purchaseDate,
                      onTap: () => _chooseDate(false),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: _DateField(
                      label: 'Expiry date',
                      date: _expiryDate,
                      onTap: () => _chooseDate(true),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _threshold,
                keyboardType: const TextInputType.numberWithOptions(
                  decimal: true,
                ),
                decoration: const InputDecoration(
                  labelText: 'Low-stock threshold',
                ),
                validator: (v) =>
                    (double.tryParse(v ?? '') ?? -1) < 0 ? 'Invalid' : null,
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _remark,
                maxLines: 2,
                decoration: const InputDecoration(labelText: 'Notes'),
              ),
              const SizedBox(height: 20),
              FilledButton(
                onPressed: loading ? null : _save,
                child: Text(loading ? 'Saving…' : 'Save item'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _DateField extends StatelessWidget {
  const _DateField({
    required this.label,
    required this.date,
    required this.onTap,
  });
  final String label;
  final DateTime? date;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => InkWell(
    onTap: onTap,
    borderRadius: BorderRadius.circular(18),
    child: InputDecorator(
      decoration: InputDecoration(
        labelText: label,
        suffixIcon: const Icon(Icons.calendar_month_outlined),
      ),
      child: Text(
        date == null ? 'Not set' : '${date!.day}/${date!.month}/${date!.year}',
      ),
    ),
  );
}
