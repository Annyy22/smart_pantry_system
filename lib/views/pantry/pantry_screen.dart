import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../../core/theme/app_theme.dart';
import '../../data/models/models.dart';
import '../../viewmodels/viewmodels.dart';
import '../widgets/common_widgets.dart';
import '../widgets/ingredient_thumbnail.dart';

class PantryScreen extends StatefulWidget {
  const PantryScreen({
    super.key,
    this.autoStartScan = false,
    this.scanOnly = false,
  });

  final bool autoStartScan;
  final bool scanOnly;

  @override
  State<PantryScreen> createState() => _PantryScreenState();
}

class _PantryScreenState extends State<PantryScreen> {
  bool _autoTrackExpiry = true;
  bool _expiryPreferenceLoaded = false;
  bool _scanInProgress = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final pantry = context.read<PantryViewModel>();
      pantry.load(forceRefresh: true);
      final profile = context.read<ProfileViewModel>();
      if (profile.profile == null && !profile.isLoading) profile.load();
      if (widget.autoStartScan) _scan(context, directCamera: true);
      _recoverLostPickerData();
    });
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final profile = context.read<ProfileViewModel>().profile;
    if (!_expiryPreferenceLoaded && profile != null) {
      _autoTrackExpiry = profile.preferences['auto_track_expiry'] != false;
      _expiryPreferenceLoaded = true;
    }
  }

  Future<void> _setAutoTrackExpiry(bool enabled) async {
    final previous = _autoTrackExpiry;
    setState(() => _autoTrackExpiry = enabled);
    final profileVm = context.read<ProfileViewModel>();
    if (profileVm.profile == null) {
      await profileVm.load(forceRefresh: true);
    }
    final profile = profileVm.profile;
    if (profile == null) {
      if (mounted) {
        setState(() => _autoTrackExpiry = previous);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(profileVm.error ?? 'Could not load your expiry preference.'),
          ),
        );
      }
      return;
    }
    final saved = await profileVm.save(
      profile.copyWith(
        preferences: {
          ...profile.preferences,
          'auto_track_expiry': enabled,
        },
      ),
    );
    if (!saved && mounted) {
      setState(() => _autoTrackExpiry = previous);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(profileVm.error ?? 'Could not save your expiry preference.'),
        ),
      );
    }
  }

  Future<void> _openForm(
    BuildContext context, [
    PantryItem? item,
    bool confirmBeforeSave = false,
    String? reviewMessage,
  ]) async {
    final pantry = context.read<PantryViewModel>();
    final saved = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (_) => ChangeNotifierProvider.value(
        value: pantry,
        child: PantryItemForm(
          item: item,
          autoTrackExpiryDefault: _autoTrackExpiry,
          confirmBeforeSave: confirmBeforeSave,
          reviewMessage: reviewMessage,
        ),
      ),
    );
    if (saved == true && context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Pantry item saved.')),
      );
      context.read<RecipeViewModel>().refreshRecommendations();
    }
  }

  Future<void> _chooseAddMethod(BuildContext context) async {
    final method = await showModalBottomSheet<String>(
      context: context,
      showDragHandle: true,
      builder: (sheetContext) => SafeArea(
        child: Wrap(
          children: [
            const ListTile(
              title: Text('Add purchase', style: TextStyle(fontWeight: FontWeight.w900)),
              subtitle: Text('Choose how to add groceries to your pantry.'),
            ),
            ListTile(
              leading: const Icon(Icons.edit_outlined),
              title: const Text('Add manually'),
              onTap: () => Navigator.pop(sheetContext, 'manual'),
            ),
            ListTile(
              leading: const Icon(Icons.document_scanner_outlined),
              title: const Text('Scan ingredients'),
              subtitle: const Text('Use a photo to identify food items.'),
              onTap: () => Navigator.pop(sheetContext, 'scan'),
            ),
          ],
        ),
      ),
    );
    if (!context.mounted || method == null) return;
    if (method == 'scan') {
      await _scan(context);
    } else {
      await _openForm(context);
    }
  }

  PantryItem _scanDefaults(RecognizedPantryIngredient detected, String imageName) {
    final name = detected.name;
    final lower = name.trim().toLowerCase();
    var category = 'other';
    var unit = 'piece';
    int? shelfDays;

    const vegetables = {
      'spinach',
      'lettuce',
      'broccoli',
      'cabbage',
      'carrot',
      'tomato',
      'cucumber',
      'pepper',
      'onion',
      'garlic',
      'potato',
      'vegetable',
    };
    const fruits = {
      'apple',
      'banana',
      'orange',
      'mango',
      'grape',
      'berry',
      'watermelon',
      'papaya',
      'pineapple',
      'fruit',
    };
    const meat = {
      'chicken',
      'beef',
      'pork',
      'fish',
      'salmon',
      'prawn',
      'shrimp',
      'meat',
      'lamb',
    };
    const dairy = {'milk', 'cheese', 'yogurt', 'butter', 'cream', 'dairy'};
    const grains = {
      'rice',
      'flour',
      'oat',
      'pasta',
      'noodle',
      'bread',
      'grain'
    };
    const spices = {'salt', 'pepper', 'spice', 'curry powder', 'paprika'};

    bool matches(Set<String> words) => words.any(lower.contains);
    if (matches(vegetables)) {
      category = 'vegetables';
      shelfDays = 5;
    } else if (matches(fruits)) {
      category = 'fruits';
      shelfDays = 7;
    } else if (matches(meat)) {
      category = 'meat';
      unit = 'g';
      shelfDays = 2;
    } else if (matches(dairy)) {
      category = 'dairy';
      unit = lower.contains('milk') ? 'ml' : 'g';
      shelfDays = 7;
    } else if (matches(grains)) {
      category = 'grains';
      unit = lower.contains('bread') ? 'piece' : 'g';
      shelfDays = lower.contains('bread') ? 5 : 90;
    } else if (matches(spices)) {
      category = 'spices';
      unit = 'g';
      shelfDays = 180;
    }

    final now = DateTime.now();
    final estimatedExpiry = shelfDays != null
        ? now.add(Duration(days: shelfDays))
        : _pantryEstimatedExpiry(name, now);
    return PantryItem(
      id: 'new',
      name: name,
      quantity: detected.estimatedQuantity ?? 1,
      unit: detected.unit ?? unit,
      purchaseDate: now,
      expiryDate: _autoTrackExpiry ? estimatedExpiry : null,
      category: category,
      source: 'ai_scan',
      remark: 'AI scan from $imageName. Verify the item details. Any expiry date is a general estimate, not a package date; check the label and storage conditions.',
    );
  }

  void _closeScanOnly(BuildContext context) {
    if (widget.scanOnly && context.mounted && Navigator.of(context).canPop()) {
      Navigator.of(context).pop();
    }
  }

  Future<void> _recoverLostPickerData() async {
    try {
      final response = await ImagePicker().retrieveLostData();
      final files = response.files;
      if (!mounted || files == null || files.isEmpty) return;
      await _processPickedImage(files.first);
    } catch (error) {
      debugPrint('Could not recover the interrupted Pantry photo: $error');
    }
  }

  Future<void> _scan(BuildContext context, {bool directCamera = false}) async {
    if (_scanInProgress) return;
    _scanInProgress = true;
    try {
      final source = directCamera
          ? ImageSource.camera
          : await showModalBottomSheet<ImageSource>(
              context: context,
              showDragHandle: true,
              builder: (context) => SafeArea(
                child: Wrap(
                  children: [
                    const ListTile(
                      title: Text(
                        'AI Ingredient Scan',
                        style: TextStyle(fontWeight: FontWeight.w800),
                      ),
                      subtitle: Text(
                        'Take a photo of your groceries. AI will identify visible food items for you to review.',
                      ),
                    ),
                    ListTile(
                      leading: const Icon(Icons.camera_alt_outlined),
                      title: const Text('Take a photo'),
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
      if (source == null) {
        _closeScanOnly(context);
        return;
      }

      final image = await ImagePicker().pickImage(
        source: source,
        maxWidth: 1600,
        maxHeight: 1600,
        imageQuality: 80,
        requestFullMetadata: false,
      );
      if (image == null || !mounted) {
        _closeScanOnly(context);
        return;
      }
      await _processPickedImage(image);
    } on PlatformException catch (error) {
      if (mounted) {
        final message = error.code == 'camera_access_denied'
            ? 'Camera permission is denied. Allow Smart Pantry to use the camera in Android Settings.'
            : error.code == 'photo_access_denied'
                ? 'Photo access is denied. Allow Smart Pantry to access photos in Android Settings.'
                : 'Could not open the camera or photo gallery. Please try again.';
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(message)),
        );
      }
      _closeScanOnly(context);
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Pantry photo scan failed: $error')),
        );
      }
      _closeScanOnly(context);
    } finally {
      _scanInProgress = false;
    }
  }

  Future<void> _processPickedImage(XFile image) async {
    if (!mounted) return;
    final vm = context.read<PantryViewModel>();
    try {
      final bytes = await image.readAsBytes();
      if (bytes.isEmpty) {
        throw const FormatException('The selected photo is empty. Please choose another photo.');
      }
      if (bytes.length > 8 * 1024 * 1024) {
        throw const FormatException('This photo is too large. Choose a smaller photo and try again.');
      }
      final mimeType = image.mimeType ??
          switch (image.name.split('.').last.toLowerCase()) {
            'png' => 'image/png',
            'webp' => 'image/webp',
            'heic' || 'heif' => 'image/heic',
            'gif' => 'image/gif',
            _ => 'image/jpeg',
          };

      var loadingVisible = true;
      showDialog<void>(
        context: context,
        barrierDismissible: false,
        builder: (_) => const _PantryPhotoProcessingDialog(),
      );
      List<RecognizedPantryIngredient>? recognized;
      try {
        recognized = await vm.recognize(bytes, mimeType);
      } finally {
        if (mounted && loadingVisible) {
          Navigator.of(context, rootNavigator: true).pop();
          loadingVisible = false;
        }
      }
      if (!mounted) return;
      if (recognized == null || recognized.isEmpty) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              vm.error ??
                  'AI could not identify any food in this photo. Try a clearer photo.',
            ),
          ),
        );
        _closeScanOnly(context);
        return;
      }

      final selected = await _reviewScanResults(
        context,
        recognized,
        image.name,
      );
      if (!mounted || selected == null || selected.isEmpty) {
        _closeScanOnly(context);
        return;
      }

      var savedCount = 0;
      for (final detectedItem in selected) {
        final item = _scanDefaults(detectedItem, image.name);
        if (await vm.save(item, isNew: true)) savedCount++;
      }

      if (!mounted) return;
      if (savedCount > 0) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              '$savedCount ${savedCount == 1 ? 'item' : 'items'} added to your pantry. You can edit quantity or expiry anytime.',
            ),
          ),
        );
        context.read<RecipeViewModel>().refreshRecommendations();
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(vm.error ?? 'Could not save the scanned items.')),
        );
      }
      _closeScanOnly(context);
    } catch (error) {
      if (!mounted) return;
      final message = error is FormatException
          ? error.message
          : error.toString().contains('TimeoutException')
              ? 'Ingredient recognition took too long. Please try again with a clearer photo.'
              : 'We could not process this photo. Check your connection and try again, or add the ingredient manually.';
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(message)),
      );
      _closeScanOnly(context);
    }
  }

  Future<List<RecognizedPantryIngredient>?> _reviewScanResults(
    BuildContext context,
    List<RecognizedPantryIngredient> detected,
    String imageName,
  ) {
    return showModalBottomSheet<List<RecognizedPantryIngredient>>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      showDragHandle: true,
      builder: (_) => _ScanReviewSheet(detected: detected),
    );
  }

  Future<void> _autoDetectMissingExpiry(BuildContext context) async {
    final vm = context.read<PantryViewModel>();
    final missing = vm.items.where((item) => item.expiryDate == null).toList();
    if (missing.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('All pantry items already have an expiry date.')),
      );
      return;
    }

    final estimates = <PantryItem>[];
    final unable = <String>[];
    var usedTodayAsPurchaseDate = 0;
    for (final item in missing) {
      // When the purchase date is unknown, use today only as a rough starting
      // point and clearly label the result as an estimate in the saved note.
      final purchaseDate = item.purchaseDate ?? DateTime.now();
      if (item.purchaseDate == null) usedTodayAsPurchaseDate++;
      final estimate = _pantryEstimatedExpiry(item.name, purchaseDate);
      if (estimate == null) {
        unable.add(item.name);
      } else {
        estimates.add(PantryItem(
          id: item.id,
          userId: item.userId,
          pantryId: item.pantryId,
          ingredientId: item.ingredientId,
          name: item.name,
          quantity: item.quantity,
          unit: item.unit,
          purchaseDate: item.purchaseDate,
          expiryDate: estimate,
          category: item.category,
          brand: item.brand,
          remark: [
            if (item.remark?.trim().isNotEmpty == true) item.remark!.trim(),
            'Estimated expiry only; verify the package label and storage conditions.',
            'For sauces and spreads, this assumes opening on the purchase date; adjust it if opened later.',
            if (item.purchaseDate == null)
              'Purchase date was unknown; estimate uses today as the starting date.',
          ].join(' '),
          lowStockThreshold: item.lowStockThreshold,
          source: 'manual',
        ));
      }
    }

    if (!context.mounted) return;
    var saved = 0;
    for (final item in estimates) {
      if (await vm.save(item, isNew: false)) saved++;
    }
    if (!context.mounted) return;
    final details = <String>[
      '$saved expiry date(s) estimated and saved.',
      if (usedTodayAsPurchaseDate > 0)
        '$usedTodayAsPurchaseDate estimate(s) use today because the purchase date is unknown.',
      if (unable.isNotEmpty)
        'Could not estimate: ${unable.join(', ')}. Add a purchase date or package date manually.',
      'Estimates are not a food-safety guarantee; check the label.',
    ].join(' ');
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(details), duration: const Duration(seconds: 7)),
    );
    context.read<RecipeViewModel>().refreshRecommendations();
  }

  Future<void> _deleteExpired(BuildContext context) async {
    final vm = context.read<PantryViewModel>();
    if (vm.expiredCount == 0) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('No expired items found.')),
      );
      return;
    }

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Delete Expired Items?'),
        content: Text(
          'You have ${vm.expiredCount} expired ${vm.expiredCount == 1 ? 'item' : 'items'} in your pantry. Are you sure you want to delete all expired items?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Cancel'),
          ),
          FilledButton.icon(
            onPressed: () => Navigator.pop(dialogContext, true),
            icon: const Icon(Icons.delete_outline),
            label: const Text('Confirm delete'),
          ),
        ],
      ),
    );

    if (confirmed != true || !context.mounted) return;
    final deleted = await vm.deleteExpired();
    if (!context.mounted) return;
    if (deleted != null) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            deleted == 0
                ? 'No expired items found.'
                : '$deleted expired ${deleted == 1 ? 'item' : 'items'} deleted.',
          ),
        ),
      );
      context.read<RecipeViewModel>().refreshRecommendations();
    }
  }

  @override
  Widget build(BuildContext context) {
    if (widget.scanOnly) {
      return const Scaffold(
        backgroundColor: AppColors.cream,
        body: Center(child: CircularProgressIndicator()),
      );
    }
    final vm = context.watch<PantryViewModel>();
    return NestedScrollView(
      physics: const AlwaysScrollableScrollPhysics(),
      headerSliverBuilder: (context, innerBoxIsScrolled) => [
        SliverToBoxAdapter(child: Padding(
              padding: const EdgeInsets.fromLTRB(18, 8, 18, 10),
              child: Column(
                children: [
                  Row(
                    children: [
                      const Expanded(child: Text('Your Pantry', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w900))),
                      IconButton(
                        tooltip: 'Delete expired items',
                        onPressed: () => _deleteExpired(context),
                        icon: const Icon(Icons.delete_sweep_outlined),
                      ),
                    ],
                  ),
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.center,
                    children: [
                      Expanded(
                        child: SwitchListTile.adaptive(
                          contentPadding: EdgeInsets.zero,
                          dense: true,
                          value: _autoTrackExpiry,
                          title: const Text(
                            'Auto-track expiry',
                            style: TextStyle(fontWeight: FontWeight.w800),
                          ),
                          subtitle: const Text(
                            'Automatically estimate missing dates for new and existing pantry items.',
                            style: TextStyle(fontSize: 11, color: AppColors.muted),
                          ),
                          onChanged: (enabled) async {
                            await _setAutoTrackExpiry(enabled);
                            if (enabled && mounted && _autoTrackExpiry) {
                              await _autoDetectMissingExpiry(context);
                            }
                          },
                        ),
                      ),
                      IconButton(
                        tooltip: 'About auto-track expiry',
                        visualDensity: VisualDensity.compact,
                        onPressed: () => showDialog<void>(
                          context: context,
                          builder: (dialogContext) => AlertDialog(
                            title: const Text('About auto-track expiry'),
                            content: const Text(
                              'When enabled, Smart Pantry estimates missing expiry dates for existing items and automatically tracks dates for newly added items. Estimates use the recorded purchase date when available; if it is missing, today is used as a rough starting point. For sauces and spreads, the estimate assumes opening on the purchase date. Enter the purchase or package date manually for a more accurate estimate. Estimates are not a food-safety guarantee; always check the package label and storage conditions.',
                            ),
                            actions: [
                              TextButton(
                                onPressed: () => Navigator.pop(dialogContext),
                                child: const Text('Got it'),
                              ),
                            ],
                          ),
                        ),
                        icon: const Icon(Icons.help_outline, size: 20),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      Expanded(
                        child: FilledButton.icon(
                          onPressed: () => _openForm(context),
                          icon: const Icon(Icons.edit_outlined),
                          label: const Text('Add manually'),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: OutlinedButton.icon(
                          onPressed: () => _scan(context),
                          icon: const Icon(Icons.document_scanner_outlined),
                          label: const Text('Scan item'),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: Row(
                      children: {
                        'all': 'All ${vm.items.length}',
                        'fresh': 'Fresh ${vm.freshCount}',
                        'expiring': 'Expiring ${vm.expiringCount}',
                        'expired': 'Expired ${vm.expiredCount}',
                        'low': 'Low ${vm.lowStockCount}',
                      }
                          .entries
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
            )),
      ],
      body: RefreshIndicator(
                onRefresh: () async {
                  final recipes = context.read<RecipeViewModel>();
                  await vm.load(forceRefresh: true);
                  await recipes.refreshRecommendations(
                      refreshCatalogue: true, varySuggestions: true);
                },
                child: vm.visibleItems.isEmpty
                    ? CustomScrollView(
                        physics: const AlwaysScrollableScrollPhysics(),
                        slivers: [
                          SliverFillRemaining(
                            hasScrollBody: false,
                            child: vm.isLoading
                                ? const Center(
                                    child: CircularProgressIndicator())
                                : vm.error != null
                                    ? EmptyState(
                                        icon: Icons.error_outline,
                                        title: 'Could not load pantry',
                                        message: vm.error!,
                                        action: FilledButton.icon(
                                          onPressed: () =>
                                              vm.load(forceRefresh: true),
                                          icon: const Icon(Icons.refresh),
                                          label: const Text('Try again'),
                                        ),
                                      )
                                    : vm.items.isNotEmpty
                                        ? EmptyState(
                                            icon: Icons.search_off_outlined,
                                            title: 'No matching items',
                                            message:
                                                'No items match this filter.',
                                            action: FilledButton.icon(
                                              onPressed: () {
                                                vm.filter('all');
                                              },
                                              icon:
                                                  const Icon(Icons.clear_all),
                                              label: const Text('Show all items'),
                                            ),
                                          )
                                        : EmptyState(
                                            icon: Icons.kitchen_outlined,
                                            title: 'Your pantry is empty',
                                            message:
                                                'Add a purchase manually or scan a photo. If you expected saved items, confirm you are signed in with the same account that added them, then refresh.',
                                            action: FilledButton.icon(
                                              onPressed: () =>
                                                  _chooseAddMethod(context),
                                              icon: const Icon(Icons.add),
                                              label:
                                                  const Text('Add first item'),
                                            ),
                                          ),
                          )
                        ],
                      )
                    : ListView.separated(
                        physics: const AlwaysScrollableScrollPhysics(),
                        padding: const EdgeInsets.fromLTRB(18, 8, 18, 110),
                        separatorBuilder: (_, __) => const SizedBox(height: 10),
                        itemCount: vm.visibleItems.length,
                        itemBuilder: (context, index) {
                          final item = vm.visibleItems[index];
                          return _PantryTile(
                            item: item,
                            onTap: () => _openForm(context, item),
                            onQuantityChange: (quantity) async {
                              await vm.save(
                                PantryItem(
                                  id: item.id,
                                  userId: item.userId,
                                  pantryId: item.pantryId,
                                  ingredientId: item.ingredientId,
                                  name: item.name,
                                  quantity: quantity,
                                  unit: item.unit,
                                  purchaseDate: item.purchaseDate,
                                  expiryDate: item.expiryDate,
                                  category: item.category,
                                  brand: item.brand,
                                  remark: item.remark,
                                  lowStockThreshold: item.lowStockThreshold,
                                  source: item.source == 'auto_expiry' ? 'manual' : item.source,
                                ),
                                isNew: false,
                              );
                            },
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
                                      child: const Text('Confirm delete'),
                                    ),
                                  ],
                                ),
                              );
                              if (confirmed == true) {
                                await vm.delete(item.id);
                                if (context.mounted) {
                                  context
                                      .read<RecipeViewModel>()
                                      .refreshRecommendations();
                                }
                              }
                            },
                          );
                        },
                      ),
              ),
    );
  }
}

class _PantryTile extends StatelessWidget {
  const _PantryTile({
    required this.item,
    required this.onTap,
    required this.onQuantityChange,
    required this.onDelete,
  });

  final PantryItem item;
  final VoidCallback onTap;
  final Future<void> Function(double quantity) onQuantityChange;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final (label, color) = switch (item.expiryStatus) {
      ExpiryStatus.fresh => ('Fresh', AppColors.green),
      ExpiryStatus.expiringSoon => ('Expiring soon', AppColors.amber),
      ExpiryStatus.expired => ('Expired', AppColors.red),
      ExpiryStatus.unknown => ('No expiry', AppColors.muted),
    };
    return Container(
      decoration: BoxDecoration(
        color: AppColors.paper,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: AppColors.ink, width: 1.4),
        boxShadow: const [
          BoxShadow(
            color: AppColors.peach,
            blurRadius: 0,
            offset: Offset(3, 4),
          ),
        ],
      ),
      child: Material(
        color: Colors.transparent,
        borderRadius: BorderRadius.circular(20),
        child: InkWell(
          borderRadius: BorderRadius.circular(20),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            child: Row(
              children: [
                Stack(
                  children: [
                    IngredientThumbnail(
                      name: item.name,
                      size: 58,
                      borderRadius: 16,
                    ),
                    if (item.isLowStock)
                      const Positioned(
                        right: 0,
                        top: 0,
                        child: Icon(
                          Icons.inventory_2_outlined,
                          color: AppColors.red,
                          size: 17,
                        ),
                      ),
                  ],
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        item.name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontWeight: FontWeight.w800,
                          fontSize: 16,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        item.category,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(color: AppColors.muted, fontSize: 12),
                      ),
                      const SizedBox(height: 4),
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
                SizedBox(
                  width: 126,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      Row(
                        children: [
                          IconButton(
                            tooltip: 'Decrease quantity',
                            visualDensity: VisualDensity.compact,
                            padding: EdgeInsets.zero,
                            constraints: const BoxConstraints.tightFor(width: 30, height: 34),
                            onPressed: item.quantity <= 1
                                ? null
                                : () => onQuantityChange((item.quantity - 1).toDouble()),
                            icon: const Icon(Icons.remove_circle_outline, size: 19),
                          ),
                          Expanded(
                            child: Text(
                              '${quantityLabel(item.quantity)} ${item.unit}',
                              textAlign: TextAlign.center,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontWeight: FontWeight.w800,
                                fontSize: 11,
                              ),
                            ),
                          ),
                          IconButton(
                            tooltip: 'Increase quantity',
                            visualDensity: VisualDensity.compact,
                            padding: EdgeInsets.zero,
                            constraints: const BoxConstraints.tightFor(width: 30, height: 34),
                            onPressed: () => onQuantityChange(item.quantity + 1),
                            icon: const Icon(Icons.add_circle_outline, size: 19),
                          ),
                        ],
                      ),
                      IconButton(
                        tooltip: 'Remove',
                        visualDensity: VisualDensity.compact,
                        onPressed: onDelete,
                        icon: const Icon(Icons.delete_outline),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Broad planning estimates inspired by published food-storage guidance.
/// They are not manufacturer dates. Unknown items intentionally return null.
DateTime? _pantryEstimatedExpiry(String name, DateTime? purchaseDate) {
  if (purchaseDate == null) return null;
  final lower = name.trim().toLowerCase();
  // Conservative reminder windows measured from the recorded purchase date.
  // For sauces and spreads, the estimate assumes opening on that date and
  // refrigeration where appropriate; it is not a package best-before date.
  final days = lower.contains('mayonnaise') || lower == 'mayo'
      ? 60
      : lower.contains('hot sauce')
          ? 180
          : lower.contains('mustard')
              ? 180
              : lower.contains('soy sauce')
                  ? 180
                  : lower.contains('peanut butter')
                      ? 90
                      : (lower.contains('mixed vegetable') ||
                              lower.contains('mixed vegetables'))
                          ? 3
                          : lower.contains('parsley')
                              ? 5
                              : lower.contains('scallion') ||
                                      lower.contains('spring onion')
                                  ? 7
                                  : lower.contains('bread')
                                      ? 5
                                      : (lower.contains('chicken') ||
                                              lower.contains('beef') ||
                                              lower.contains('pork') ||
                                              lower.contains('fish') ||
                                              lower.contains('prawn') ||
                                              lower.contains('shrimp') ||
                                              lower.contains('meat'))
                                          ? 2
                                          : (lower.contains('tomato') ||
                                                  lower.contains('cucumber') ||
                                                  lower.contains('pepper') ||
                                                  lower.contains('berry') ||
                                                  lower.contains('strawberry') ||
                                                  lower.contains('spinach') ||
                                                  lower.contains('lettuce') ||
                                                  lower.contains('mushroom'))
                                              ? 3
                                              : (lower.contains('milk') ||
                                                      lower.contains('yogurt') ||
                                                      lower.contains('tofu'))
                                                  ? 5
                                                  : lower.contains('egg')
                                                      ? 21
                                                      : (lower.contains('carrot') ||
                                                              lower.contains('potato') ||
                                                              lower.contains('garlic') ||
                                                              lower.contains('onion') ||
                                                              lower.contains('apple') ||
                                                              lower.contains('orange'))
                                                          ? 14
                                                          : (lower.contains('rice') ||
                                                                  lower.contains('flour') ||
                                                                  lower.contains('pasta') ||
                                                                  lower.contains('noodle') ||
                                                                  lower.contains('salt') ||
                                                                  lower.contains('spice'))
                                                              ? 90
                                                              : null;
  if (days == null) return null;
  return purchaseDate.add(Duration(days: days));
}

class PantryItemForm extends StatefulWidget {
  const PantryItemForm({
    super.key,
    this.item,
    this.autoTrackExpiryDefault = true,
    this.confirmBeforeSave = false,
    this.reviewMessage,
  });

  final PantryItem? item;
  final bool autoTrackExpiryDefault;
  final bool confirmBeforeSave;
  final String? reviewMessage;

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
  bool _autoTrackExpiry = true;

  DateTime? get _estimatedExpiryDate {
    final purchaseDate = _purchaseDate;
    if (purchaseDate == null || _name.text.trim().isEmpty) return null;
    return _pantryEstimatedExpiry(_name.text, purchaseDate);
  }

  bool get _isNew => widget.item == null || widget.item!.id == 'new';

  @override
  void initState() {
    super.initState();
    final item = widget.item;
    _name = TextEditingController(text: item?.name ?? '');
    _quantity = TextEditingController(
      text: item == null ? '1' : quantityLabel(item.quantity),
    );
    _unit = TextEditingController(text: item?.unit ?? 'piece');
    _brand = TextEditingController(text: item?.brand ?? '');
    _threshold = TextEditingController(
      text: item == null ? '0' : quantityLabel(item.lowStockThreshold),
    );
    _remark = TextEditingController(text: item?.remark ?? '');
    _category = _categories.contains(item?.category) ? item!.category : 'other';
    _purchaseDate = item?.purchaseDate ?? (_isNew ? DateTime.now() : null);
    _expiryDate = item?.expiryDate;
    _autoTrackExpiry = item == null
        ? widget.autoTrackExpiryDefault
        : item.source == 'auto_expiry' ||
            (item.source == 'ai_scan' && widget.autoTrackExpiryDefault) ||
            (item.expiryDate == null && widget.autoTrackExpiryDefault);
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

  Future<void> _chooseDateTime(bool expiry) async {
    final initial = expiry
        ? (_expiryDate ?? DateTime.now().add(const Duration(days: 7)))
        : (_purchaseDate ?? DateTime.now());
    final date = await showDatePicker(
      context: context,
      initialDate: initial,
      firstDate: DateTime(2020),
      lastDate: DateTime.now().add(const Duration(days: 3650)),
    );
    if (date == null || !mounted) return;
    final time = await showTimePicker(
      context: context,
      initialTime: TimeOfDay.fromDateTime(initial),
      helpText: expiry ? 'Choose expiry time' : 'Choose purchase time',
    );
    if (time == null) return;
    final value =
        DateTime(date.year, date.month, date.day, time.hour, time.minute);
    setState(() {
      if (expiry) {
        // A manually selected package expiry date is authoritative.
        _expiryDate = value;
        _autoTrackExpiry = false;
      } else {
        _purchaseDate = value;
        // Recalculate the linked expiry estimate whenever the purchase date
        // changes while automatic tracking is enabled.
        if (_autoTrackExpiry) {
          _expiryDate = _pantryEstimatedExpiry(_name.text, value);
        }
      }
    });
  }

  PantryItem _buildItem() {
    final existing = widget.item;
    return PantryItem(
      id: existing?.id ?? 'new',
      userId: existing?.userId,
      pantryId: existing?.pantryId,
      ingredientId: existing?.ingredientId,
      name: _name.text.trim(),
      quantity: double.parse(_quantity.text),
      unit: _unit.text.trim(),
      purchaseDate: _purchaseDate,
      expiryDate: _autoTrackExpiry ? _estimatedExpiryDate : _expiryDate,
      category: _category,
      brand: _brand.text.trim(),
      remark: _remark.text.trim(),
      lowStockThreshold: double.parse(
        _threshold.text.isEmpty ? '0' : _threshold.text,
      ),
      // Expiry tracking is a preference, not a source. The database accepts
      // manual, ai_scan, shopping_list, and cooking_adjustment only.
      source: existing?.source == 'ai_scan' ? 'ai_scan' : 'manual',
    );
  }

  Future<bool> _confirm(PantryItem item) async {
    if (!widget.confirmBeforeSave) return true;
    return await showDialog<bool>(
          context: context,
          builder: (dialogContext) => AlertDialog(
            title: const Text('Ready to add to Pantry?'),
            content: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Would you like to change anything before adding this item to your pantry?',
                ),
                const SizedBox(height: 14),
                _ReviewRow(label: 'Item', value: item.name),
                _ReviewRow(
                  label: 'Quantity',
                  value: '${quantityLabel(item.quantity)} ${item.unit}',
                ),
                _ReviewRow(label: 'Category', value: item.category),
                _ReviewRow(
                  label: 'Purchased',
                  value: item.purchaseDate == null
                      ? 'Not set'
                      : DateFormat('d MMM yyyy, h:mm a')
                          .format(item.purchaseDate!.toLocal()),
                ),
                _ReviewRow(
                  label: 'Expiry',
                  value: item.expiryDate == null
                      ? 'Not set'
                      : DateFormat('d MMM yyyy, h:mm a')
                          .format(item.expiryDate!.toLocal()),
                ),
              ],
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(dialogContext, false),
                child: const Text('Keep editing'),
              ),
              FilledButton.icon(
                onPressed: () => Navigator.pop(dialogContext, true),
                icon: const Icon(Icons.check),
                label: const Text('Add to Pantry'),
              ),
            ],
          ),
        ) ??
        false;
  }

  Future<void> _save() async {
    if (!_key.currentState!.validate()) return;
    final item = _buildItem();
    if (!await _confirm(item)) return;
    if (!mounted) return;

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
    final isReview =
        widget.confirmBeforeSave || widget.item?.source == 'ai_scan';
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
                      isReview
                          ? 'Review pantry item'
                          : _isNew
                              ? 'Add pantry item'
                              : 'Edit pantry item',
                      style:
                          Theme.of(context).textTheme.headlineSmall?.copyWith(
                                fontWeight: FontWeight.w800,
                              ),
                    ),
                  ),
                  IconButton(
                    onPressed: () => Navigator.pop(context),
                    icon: const Icon(Icons.close),
                  ),
                ],
              ),
              if (widget.reviewMessage != null ||
                  widget.item?.source == 'ai_scan')
                Container(
                  margin: const EdgeInsets.only(top: 10, bottom: 14),
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: AppColors.cream,
                    borderRadius: BorderRadius.circular(16),
                  ),
                  child: Row(
                    children: [
                      const Icon(Icons.auto_awesome, color: AppColors.green),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          widget.reviewMessage ??
                              'AI filled these details. Verify them before saving.',
                        ),
                      ),
                    ],
                  ),
                ),
              const SizedBox(height: 8),
              TextFormField(
                controller: _name,
                decoration:
                    const InputDecoration(labelText: 'Ingredient name *'),
                onChanged: (_) {
                  if (_autoTrackExpiry) setState(() {});
                },
                validator: (v) => v?.trim().isEmpty == true ? 'Required' : null,
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: TextFormField(
                      controller: _quantity,
                      keyboardType:
                          const TextInputType.numberWithOptions(decimal: true),
                      decoration:
                          const InputDecoration(labelText: 'Quantity *'),
                      validator: (v) => (double.tryParse(v ?? '') ?? 0) <= 0
                          ? 'Invalid'
                          : null,
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: DropdownButtonFormField<String>(
                      initialValue: const ['piece', 'g', 'kg', 'ml', 'L', 'pack', 'bottle', 'cup', 'tbsp', 'tsp']
                              .contains(_unit.text)
                          ? _unit.text
                          : 'piece',
                      decoration: const InputDecoration(labelText: 'Unit *'),
                      items: const ['piece', 'g', 'kg', 'ml', 'L', 'pack', 'bottle', 'cup', 'tbsp', 'tsp']
                          .map((unit) => DropdownMenuItem(value: unit, child: Text(unit)))
                          .toList(),
                      onChanged: (value) {
                        if (value != null) _unit.text = value;
                      },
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
              const SizedBox(height: 14),
              _DateTimeField(
                label: 'Purchase date & time',
                value: _purchaseDate,
                icon: Icons.shopping_bag_outlined,
                onTap: () => _chooseDateTime(false),
              ),
              const SizedBox(height: 10),
              SwitchListTile.adaptive(
                contentPadding: EdgeInsets.zero,
                dense: true,
                value: _autoTrackExpiry,
                title: const Text(
                  'Auto-track expiry',
                  style: TextStyle(fontWeight: FontWeight.w700),
                ),
                subtitle: const Text(
                  'Expiry is recalculated from the latest purchase date and estimated shelf life. Turn this off to enter a package expiry date manually.',
                  style: TextStyle(fontSize: 12, color: AppColors.muted),
                ),
                onChanged: (enabled) => setState(() {
                  _autoTrackExpiry = enabled;
                  if (enabled) _expiryDate = null;
                }),
              ),
              if (!_autoTrackExpiry)
                _DateTimeField(
                  label: 'Expiry date',
                  value: _expiryDate,
                  icon: Icons.event_outlined,
                  onTap: () => _chooseDateTime(true),
                  allowClear: true,
                  onClear: () => setState(() => _expiryDate = null),
                ),
              if (_autoTrackExpiry)
                Padding(
                  padding: const EdgeInsets.only(top: 4),
                  child: Text(
                    _estimatedExpiryDate == null
                        ? 'No estimate is available for this ingredient. Enter the expiry date manually.'
                        : 'Estimated expiry: ${DateFormat('d MMM yyyy').format(_estimatedExpiryDate!.toLocal())}. This date updates when you change the purchase date.',
                    style: const TextStyle(fontSize: 11, color: AppColors.muted),
                  ),
                ),
              if (_autoTrackExpiry && _estimatedExpiryDate != null)
                const Padding(
                  padding: EdgeInsets.only(top: 4),
                  child: Text(
                    'This is an estimate, not the manufacturer’s expiry date. Check the package when available.',
                    style: TextStyle(fontSize: 11, color: AppColors.muted),
                  ),
                ),
              const SizedBox(height: 10),
              ExpansionTile(
                tilePadding: EdgeInsets.zero,
                title: const Text(
                  'More details (optional)',
                  style: TextStyle(fontWeight: FontWeight.w700),
                ),
                children: [
                  TextFormField(
                    controller: _brand,
                    decoration: const InputDecoration(labelText: 'Brand'),
                  ),
                  const SizedBox(height: 12),
                  TextFormField(
                    controller: _threshold,
                    keyboardType:
                        const TextInputType.numberWithOptions(decimal: true),
                    decoration:
                        const InputDecoration(labelText: 'Low-stock threshold'),
                    validator: (v) =>
                        (double.tryParse(v ?? '') ?? -1) < 0 ? 'Invalid' : null,
                  ),
                  const SizedBox(height: 12),
                  TextFormField(
                    controller: _remark,
                    maxLines: 3,
                    decoration: const InputDecoration(labelText: 'Remark'),
                  ),
                ],
              ),
              const SizedBox(height: 20),
              SizedBox(
                width: double.infinity,
                child: FilledButton.icon(
                  onPressed: loading ? null : _save,
                  icon: const Icon(Icons.check_circle_outline),
                  label: Text(
                    loading
                        ? 'Saving…'
                        : widget.confirmBeforeSave
                            ? 'Review & add to pantry'
                            : 'Save ingredient',
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _DateTimeField extends StatelessWidget {
  const _DateTimeField({
    required this.label,
    required this.value,
    required this.icon,
    required this.onTap,
    this.allowClear = false,
    this.onClear,
  });

  final String label;
  final DateTime? value;
  final IconData icon;
  final VoidCallback onTap;
  final bool allowClear;
  final VoidCallback? onClear;

  @override
  Widget build(BuildContext context) => Container(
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
            Icon(icon, color: AppColors.primary),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(label,
                      style: const TextStyle(
                          color: AppColors.muted, fontSize: 11)),
                  Text(
                    value == null
                        ? 'Not set'
                        : DateFormat('d MMM yyyy, h:mm a')
                            .format(value!.toLocal()),
                    style: const TextStyle(fontWeight: FontWeight.w700),
                  ),
                ],
              ),
            ),
            if (allowClear && value != null)
              IconButton(
                tooltip: 'Clear',
                onPressed: onClear,
                icon: const Icon(Icons.close, size: 18),
              ),
            TextButton(onPressed: onTap, child: const Text('Change')),
          ],
        ),
      );
}

class _ReviewRow extends StatelessWidget {
  const _ReviewRow({required this.label, required this.value});
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(bottom: 5),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SizedBox(
              width: 80,
              child:
                  Text(label, style: const TextStyle(color: AppColors.muted)),
            ),
            Expanded(
              child: Text(value,
                  style: const TextStyle(fontWeight: FontWeight.w700)),
            ),
          ],
        ),
      );
}


/// Owns the scan-review text controllers for the lifetime of the modal route.
/// Keeping them in this State prevents the route's exit animation from
/// listening to controllers that have already been disposed by the caller.
class _PantryPhotoProcessingDialog extends StatelessWidget {
  const _PantryPhotoProcessingDialog();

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
              SizedBox(width: 42, height: 42, child: CircularProgressIndicator(strokeWidth: 3)),
              SizedBox(height: 18),
              Text('Scanning pantry items…',
                  style: TextStyle(fontWeight: FontWeight.w800, fontSize: 16)),
              SizedBox(height: 6),
              Text('Please wait while Smart Pantry identifies the ingredients in your photo.',
                  textAlign: TextAlign.center,
                  style: TextStyle(color: AppColors.muted, fontSize: 12)),
            ],
          ),
        ),
      );
}

class _ScanReviewSheet extends StatefulWidget {
  const _ScanReviewSheet({required this.detected});

  final List<RecognizedPantryIngredient> detected;

  @override
  State<_ScanReviewSheet> createState() => _ScanReviewSheetState();
}

class _ScanReviewSheetState extends State<_ScanReviewSheet> {
  late final List<TextEditingController> _nameControllers;
  late final List<TextEditingController> _quantityControllers;
  late final List<TextEditingController> _unitControllers;
  late final Set<int> _selected;

  @override
  void initState() {
    super.initState();
    _nameControllers = widget.detected
        .map((item) => TextEditingController(text: item.name))
        .toList();
    _quantityControllers = widget.detected
        .map((item) => TextEditingController(
              text: item.estimatedQuantity == null
                  ? ''
                  : quantityLabel(item.estimatedQuantity!),
            ))
        .toList();
    _unitControllers = widget.detected
        .map((item) => TextEditingController(text: item.unit ?? 'piece'))
        .toList();
    _selected = Set<int>.from(
      List<int>.generate(widget.detected.length, (index) => index),
    );
  }

  @override
  void dispose() {
    for (final controller in [
      ..._nameControllers,
      ..._quantityControllers,
      ..._unitControllers,
    ]) {
      controller.dispose();
    }
    super.dispose();
  }

  void _submit() {
    final results = <RecognizedPantryIngredient>[];
    for (final index in _selected) {
      final original = widget.detected[index];
      final name = _nameControllers[index].text.trim();
      final quantityText = _quantityControllers[index].text.trim();
      final quantity = double.tryParse(quantityText);
      final unit = _unitControllers[index].text.trim();
      if (name.isEmpty || quantity == null || quantity <= 0 || unit.isEmpty) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Enter a valid ingredient name, quantity and unit for every selected item.'),
          ),
        );
        return;
      }
      results.add(
        RecognizedPantryIngredient(
          name: name,
          estimatedQuantity: quantity,
          unit: unit,
          category: original.category,
          packageInfo: original.packageInfo,
        ),
      );
    }
    Navigator.of(context).pop(results);
  }

  @override
  Widget build(BuildContext context) {
    final media = MediaQuery.of(context);
    final bottomInset = media.viewInsets.bottom;
    final availableHeight = media.size.height - media.padding.top - media.padding.bottom;
    return AnimatedPadding(
      duration: const Duration(milliseconds: 180),
      curve: Curves.easeOut,
      padding: EdgeInsets.only(bottom: bottomInset),
      child: SafeArea(
        top: false,
        child: ConstrainedBox(
          constraints: BoxConstraints(maxHeight: availableHeight * 0.88),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(12, 6, 12, 10),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    const Expanded(
                      child: Text(
                        'Review scanned items',
                        style: TextStyle(fontSize: 19, fontWeight: FontWeight.w800),
                      ),
                    ),
                    Text(
                      '${widget.detected.length} detected',
                      style: const TextStyle(
                        color: AppColors.muted,
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 4),
                const Text(
                  'Check the detected quantity and edit any field before saving.',
                  style: TextStyle(color: AppColors.muted, fontSize: 11),
                ),
                const SizedBox(height: 10),
                Flexible(
                  child: ListView.separated(
                    shrinkWrap: true,
                    keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
                    itemCount: widget.detected.length,
                    separatorBuilder: (_, __) => const SizedBox(height: 6),
                    itemBuilder: (context, index) {
                      return Container(
                        padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 7),
                        decoration: BoxDecoration(
                          color: AppColors.paper,
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(color: AppColors.ink.withValues(alpha: .14)),
                        ),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.center,
                          children: [
                            SizedBox(
                              width: 34,
                              child: Checkbox(
                                visualDensity: VisualDensity.compact,
                                materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                                value: _selected.contains(index),
                                onChanged: (checked) {
                                  setState(() {
                                    if (checked == true) {
                                      _selected.add(index);
                                    } else {
                                      _selected.remove(index);
                                    }
                                  });
                                },
                              ),
                            ),
                            Expanded(
                              flex: 5,
                              child: TextField(
                                controller: _nameControllers[index],
                                textCapitalization: TextCapitalization.words,
                                style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
                                decoration: const InputDecoration(
                                  labelText: 'Name',
                                  labelStyle: TextStyle(fontSize: 11),
                                  isDense: true,
                                  contentPadding: EdgeInsets.symmetric(horizontal: 8, vertical: 10),
                                  border: OutlineInputBorder(),
                                ),
                              ),
                            ),
                            const SizedBox(width: 5),
                            Expanded(
                              flex: 2,
                              child: TextField(
                                controller: _quantityControllers[index],
                                keyboardType: const TextInputType.numberWithOptions(decimal: true),
                                style: const TextStyle(fontSize: 13),
                                textAlign: TextAlign.center,
                                decoration: const InputDecoration(
                                  labelText: 'Qty',
                                  labelStyle: TextStyle(fontSize: 11),
                                  isDense: true,
                                  contentPadding: EdgeInsets.symmetric(horizontal: 4, vertical: 10),
                                  border: OutlineInputBorder(),
                                ),
                              ),
                            ),
                            const SizedBox(width: 5),
                            Expanded(
                              flex: 3,
                              child: TextField(
                                controller: _unitControllers[index],
                                textCapitalization: TextCapitalization.words,
                                style: const TextStyle(fontSize: 12),
                                decoration: const InputDecoration(
                                  labelText: 'Unit',
                                  labelStyle: TextStyle(fontSize: 11),
                                  isDense: true,
                                  contentPadding: EdgeInsets.symmetric(horizontal: 6, vertical: 10),
                                  border: OutlineInputBorder(),
                                ),
                              ),
                            ),
                          ],
                        ),
                      );
                    },
                  ),
                ),
                const SizedBox(height: 10),
                SizedBox(
                  width: double.infinity,
                  child: FilledButton.icon(
                    onPressed: _selected.isEmpty ? null : _submit,
                    icon: const Icon(Icons.add, size: 18),
                    label: Text(
                      'Add ${_selected.length} ${_selected.length == 1 ? 'item' : 'items'} to Pantry',
                    ),
                  ),
                ),
                Center(
                  child: TextButton(
                    onPressed: () => Navigator.of(context).pop(),
                    child: const Text('Cancel'),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
