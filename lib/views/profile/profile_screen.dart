import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:provider/provider.dart';

import '../../core/theme/app_theme.dart';
import '../../data/models/models.dart';
import '../../viewmodels/viewmodels.dart';
import '../widgets/common_widgets.dart';

class ProfileScreen extends StatefulWidget {
  const ProfileScreen({super.key});

  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  final _name = TextEditingController();
  Uint8List? _photo;
  String _photoExtension = 'jpg';
  final _allergies = TextEditingController();
  final _restrictions = TextEditingController();
  final _favoriteFoods = TextEditingController();
  final _dislikedFoods = TextEditingController();
  bool _initialized = false;
  String _goal = '';
  String _dietaryLifestyle = '';
  String _spiceLevel = '';
  String _oilLevel = '';
  String _saltLevel = '';
  int _servingPreference = 0;
  bool _dailyMealReminders = true;
  int _warningDays = 3;
  bool _notifications = true;
  int _maxPrepTime = 0;
  final Set<String> _cuisines = {};
  final Set<String> _meals = {};
  final Set<String> _goals = {};
  static const _allergyOptions = ['Dairy', 'Peanuts', 'Tree nuts', 'Gluten', 'Shellfish', 'Eggs', 'Milk', 'Soy', 'Wheat', 'Fish', 'Sesame'];
  static const _restrictionOptions = ['Halal', 'Vegetarian', 'Vegan', 'Gluten-free', 'Dairy-free', 'Low-sodium'];
  final Set<String> _selectedAllergies = {};
  final Set<String> _selectedRestrictions = {};

  void _initialize(Profile profile, {bool force = false}) {
    if (_initialized && !force) return;
    _initialized = true;
    _name.text = profile.displayName;
    _selectedAllergies
      ..clear()
      ..addAll(_allergyOptions.where((option) => profile.allergies.any((value) => value.toLowerCase() == option.toLowerCase())));
    _allergies.text = profile.allergies.where((value) => !_allergyOptions.any((option) => value.toLowerCase() == option.toLowerCase())).join(', ');
    _selectedRestrictions
      ..clear()
      ..addAll(_restrictionOptions.where((option) => profile.dietaryRestrictions.any((value) => value.toLowerCase() == option.toLowerCase())));
    _restrictions.text = profile.dietaryRestrictions.where((value) => !_restrictionOptions.any((option) => value.toLowerCase() == option.toLowerCase())).join(', ');
    _favoriteFoods.text = '';
    _dislikedFoods.text = '';
    _goal = profile.healthGoal;
    _dietaryLifestyle = profile.dietaryLifestyle;
    _spiceLevel = profile.spiceLevel;
    _oilLevel = profile.oilLevel;
    _saltLevel = profile.saltLevel;
    _servingPreference = profile.servingPreference;
    _dailyMealReminders = profile.dailyMealReminders;
    _warningDays = profile.expiryWarningDays;
    _notifications = profile.notificationEnabled;
    _maxPrepTime = profile.maxPrepTime;
    _cuisines
      ..clear()
      ..addAll(profile.preferredCuisines);
    _meals
      ..clear()
      ..addAll(profile.preferredMealTypes);
    _goals
      ..clear()
      ..addAll(profile.goals);
  }

  List<String> _list(String value) => value
      .split(',')
      .map((item) => item.trim())
      .where((item) => item.isNotEmpty)
      .toList();

  Future<void> _save(Profile current) async {
    if (_name.text.trim().isEmpty) {
      showError(context, 'Please enter your name.');
      return;
    }
    final vm = context.read<ProfileViewModel>();
    String? avatarUrl = current.avatarUrl;
    if (_photo != null) {
      avatarUrl = await vm.uploadAvatar(_photo!, _photoExtension);
      if (!mounted) return;
      if (avatarUrl == null) {
        showError(context, vm.error);
        return;
      }
    }
    final value = current.copyWith(
      avatarUrl: avatarUrl,
      preferences: {...current.preferences}..remove('bio'),
      displayName: _name.text.trim(),
      favoriteFoods: current.favoriteFoods,
      dislikedFoods: current.dislikedFoods,
      allergies: [..._selectedAllergies, ..._list(_allergies.text)],
      dietaryRestrictions: _selectedRestrictions.isEmpty
          ? current.dietaryRestrictions
          : _selectedRestrictions.toList(),
      dietaryLifestyle: _dietaryLifestyle,
      preferredCuisines: _cuisines.isEmpty
          ? current.preferredCuisines
          : _cuisines.toList(),
      preferredMealTypes: _meals.toList(),
      goals: _goals.toList(),
      healthGoal: _goal.trim().isEmpty ? 'maintenance' : _goal,
      spiceLevel: _spiceLevel.trim().isEmpty ? 'medium' : _spiceLevel,
      oilLevel: _oilLevel,
      saltLevel: _saltLevel,
      expiryWarningDays: _warningDays,
      notificationEnabled: _notifications,
      dailyMealReminders: _dailyMealReminders,
      maxPrepTime: _maxPrepTime,
      servingPreference: _servingPreference,
    );
    final ok = await vm.save(value);
    if (!mounted) return;
    if (ok) {
      Navigator.pop(context);
      ScaffoldMessenger.of(context)
          .showSnackBar(const SnackBar(content: Text('Profile updated.')));
    } else {
      showError(context, vm.error);
    }
  }

  Future<void> _changePassword() async {
    final current = TextEditingController();
    final next = TextEditingController();
    final confirmation = TextEditingController();
    final currentKey = GlobalKey<FormState>();
    final newKey = GlobalKey<FormState>();
    var step = 0;
    var busy = false;
    String? formError;

    final changed = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (dialogContext) => StatefulBuilder(
        builder: (dialogContext, setDialogState) => AlertDialog(
          scrollable: true,
          title: Text(step == 0 ? 'Verify current password' : 'Set new password'),
          content: Form(
            key: step == 0 ? currentKey : newKey,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (step == 0) ...[
                  const Text('Enter your current password to continue.'),
                  const SizedBox(height: 16),
                  TextFormField(
                    controller: current,
                    obscureText: true,
                    keyboardType: TextInputType.visiblePassword,
                    textInputAction: TextInputAction.done,
                    enableSuggestions: false,
                    autocorrect: false,
                    decoration: const InputDecoration(labelText: 'Current password'),
                    validator: (value) => (value?.isEmpty ?? true)
                        ? 'Enter your current password'
                        : null,
                  ),
                ] else ...[
                  const Text('Your current password is verified. Enter your new password below.'),
                  const SizedBox(height: 16),
                  TextFormField(
                    controller: next,
                    obscureText: true,
                    keyboardType: TextInputType.visiblePassword,
                    textInputAction: TextInputAction.next,
                    enableSuggestions: false,
                    autocorrect: false,
                    decoration: const InputDecoration(labelText: 'New password'),
                    validator: (value) => (value?.length ?? 0) < 8
                        ? 'Use at least 8 characters'
                        : value == current.text
                            ? 'New password must be different from your current password'
                            : null,
                  ),
                  const SizedBox(height: 12),
                  TextFormField(
                    controller: confirmation,
                    obscureText: true,
                    keyboardType: TextInputType.visiblePassword,
                    textInputAction: TextInputAction.done,
                    enableSuggestions: false,
                    autocorrect: false,
                    decoration: const InputDecoration(labelText: 'Confirm new password'),
                    validator: (value) => value != next.text
                        ? 'Passwords do not match'
                        : null,
                  ),
                ],
                if (formError != null) ...[
                  const SizedBox(height: 10),
                  Align(
                    alignment: Alignment.centerLeft,
                    child: Text(
                      formError!,
                      style: TextStyle(color: Theme.of(dialogContext).colorScheme.error),
                    ),
                  ),
                ],
              ],
            ),
          ),
          actions: [
            Row(
              children: [
                Expanded(
                  child: OutlinedButton(
                    onPressed: busy ? null : () => Navigator.pop(dialogContext, false),
                    child: const Text('Cancel'),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: FilledButton(
                    onPressed: busy
                        ? null
                        : () async {
                            final form = step == 0 ? currentKey : newKey;
                            if (!form.currentState!.validate()) return;
                            setDialogState(() {
                              busy = true;
                              formError = null;
                            });
                            final auth = context.read<AuthViewModel>();
                            if (step == 0) {
                              final verified = await auth.verifyCurrentPassword(current.text);
                              if (!dialogContext.mounted) return;
                              setDialogState(() {
                                busy = false;
                                if (verified) {
                                  step = 1;
                                } else {
                                  formError = auth.error ?? 'Current password is incorrect. Please try again.';
                                }
                              });
                            } else {
                              final updated = await auth.setNewPassword(next.text);
                              if (!dialogContext.mounted) return;
                              if (updated) {
                                Navigator.pop(dialogContext, true);
                              } else {
                                setDialogState(() {
                                  busy = false;
                                  formError = auth.error ?? 'Could not update your password. Please try again.';
                                });
                              }
                            }
                          },
                    child: busy
                        ? const SizedBox.square(
                            dimension: 18,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : Text(step == 0 ? 'Continue' : 'Change Password'),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );

    current.dispose();
    next.dispose();
    confirmation.dispose();

    if (changed == true && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Password changed successfully.')),
      );
    }
  }

  Future<void> _pickPhoto() async {
    final vm = context.read<ProfileViewModel>();
    if (vm.isLoading) return;
    try {
      final image = await ImagePicker().pickImage(
        source: ImageSource.gallery,
        maxWidth: 1024,
        imageQuality: 85,
      );
      if (image == null) return;
      final bytes = await image.readAsBytes();
      if (!mounted) return;
      if (bytes.length > 5 * 1024 * 1024) {
        showError(context, 'Choose a photo smaller than 5 MB.');
        return;
      }
      setState(() {
        _photo = bytes;
        _photoExtension = image.name.split('.').last;
      });
    } catch (_) {
      if (mounted) {
        showError(
          context,
          'Could not open this photo. Please choose another image.',
        );
      }
    }
  }

  @override
  void dispose() {
    _name.dispose();
    _allergies.dispose();
    _restrictions.dispose();
    _favoriteFoods.dispose();
    _dislikedFoods.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final vm = context.watch<ProfileViewModel>();
    final profile = vm.profile;
    if (profile == null) {
      return Center(
        child: vm.isLoading
            ? const CircularProgressIndicator()
            : FilledButton(
                onPressed: vm.load,
                child: const Text('Load profile'),
              ),
      );
    }
    _initialize(profile);
    return Theme(
      data: Theme.of(context).copyWith(
        chipTheme: Theme.of(context).chipTheme.copyWith(
          side: BorderSide(color: AppColors.ink.withValues(alpha: .06), width: .5),
        ),
        inputDecorationTheme: Theme.of(context).inputDecorationTheme.copyWith(
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(16),
            borderSide: BorderSide(color: AppColors.ink.withValues(alpha: .08), width: .6),
          ),
          enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(16),
            borderSide: BorderSide(color: AppColors.ink.withValues(alpha: .08), width: .6),
          ),
          focusedBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(16),
            borderSide: const BorderSide(color: AppColors.primary, width: 1.2),
          ),
        ),
      ),
      child: Scaffold(
      appBar: AppBar(
        title: const Text(
          'Edit Profile',
          style: TextStyle(fontWeight: FontWeight.w800),
        ),
        actions: [
          TextButton(
            onPressed: vm.isLoading ? null : () => _save(profile),
            child: Text(
              vm.isLoading ? 'Saving…' : 'Done',
              style: const TextStyle(fontWeight: FontWeight.w900),
            ),
          ),
          const SizedBox(width: 6),
        ],
      ),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 32),
          children: [
            Center(
              child: Column(
                children: [
                  Stack(
                    clipBehavior: Clip.none,
                    children: [
                      CircleAvatar(
                        radius: 50,
                        backgroundColor: AppColors.cream,
                        backgroundImage: _photo != null
                            ? MemoryImage(_photo!)
                            : (profile.avatarUrl?.isNotEmpty == true
                                ? NetworkImage(profile.avatarUrl!)
                                : null),
                        child:
                            _photo == null && profile.avatarUrl?.isNotEmpty != true
                                ? const Icon(Icons.person, size: 48)
                                : null,
                      ),
                      Positioned(
                        right: -2,
                        bottom: -2,
                        child: CircleAvatar(
                          radius: 16,
                          backgroundColor: Theme.of(context).colorScheme.primary,
                          foregroundColor: Colors.white,
                          child: const Icon(Icons.camera_alt_outlined, size: 17),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  TextButton(
                    onPressed: vm.isLoading ? null : _pickPhoto,
                    child: const Text(
                      'Change profile photo',
                      style: TextStyle(fontWeight: FontWeight.w800),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 8),
            _ProfileSectionCard(
              title: 'Profile',
              children: [
                TextField(
                  controller: _name,
                  decoration: const InputDecoration(
                    labelText: 'Display name',
                    prefixIcon: Icon(Icons.person_outline),
                  ),
                ),
              ],
            ),
            _ProfileSectionCard(
              title: 'Food preferences',
              subtitle: 'Used to personalize recommendations and safety checks.',
              children: [
                const _PreferenceLabel('Diet'),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    _profilePill('Omnivore', _dietaryLifestyle == 'omnivore',
                        () => setState(() => _dietaryLifestyle = 'omnivore')),
                    _profilePill('Vegetarian', _dietaryLifestyle == 'vegetarian',
                        () => setState(() => _dietaryLifestyle = 'vegetarian')),
                  ],
                ),
                const SizedBox(height: 14),
                const Divider(height: 28),
                const _PreferenceLabel('Allergies'),
                Wrap(
                  spacing: 8,
                  runSpacing: 4,
                  children: [
                    for (final option in _allergyOptions)
                      _profilePill(
                        option,
                        _selectedAllergies.contains(option),
                        () => setState(() {
                          if (_selectedAllergies.contains(option)) {
                            _selectedAllergies.remove(option);
                          } else {
                            _selectedAllergies.add(option);
                          }
                        }),
                      ),
                  ],
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: _allergies,
                  decoration: const InputDecoration(
                    labelText: 'Other allergies (optional)',
                    hintText: 'Add any allergy not listed above',
                  ),
                ),
                const SizedBox(height: 14),
                const Divider(height: 28),
                const _PreferenceLabel('Preferred meal types'),
                Wrap(
                  spacing: 8,
                  runSpacing: 6,
                  children: [
                    for (final value in const [
                      'breakfast',
                      'lunch',
                      'dinner',
                      'snack',
                    ])
                      _profilePill(
                        value[0].toUpperCase() + value.substring(1),
                        _meals.contains(value),
                        () => setState(() => _meals.contains(value)
                            ? _meals.remove(value)
                            : _meals.add(value)),
                      ),
                  ],
                ),
              ],
            ),
            _ProfileSectionCard(
              title: 'Goals',
              children: [
                const _PreferenceLabel('Primary health goal'),
                Wrap(
                  spacing: 8,
                  runSpacing: 6,
                  children: [
                    for (final entry in const {
                      'weight_loss': 'Eat Healthier',
                      'muscle_gain': 'Gain Muscle',
                      'maintenance': 'Maintain Health',
                      'low_fat': 'Lower Fat Intake',
                      'heart_health': 'Heart Health',
                      'better_sleep': 'Better Sleep',
                      'energy': 'More Energy',
                      'immunity': 'Support Immunity',
                    }.entries)
                      _profilePill(
                        entry.value,
                        _goal == entry.key,
                        () => setState(() => _goal = entry.key),
                      ),
                  ],
                ),
                const Divider(height: 28),
                const _PreferenceLabel('Other goals'),
                const SizedBox(height: 6),
                Wrap(
                  spacing: 8,
                  runSpacing: 6,
                  children: [
                    for (final entry in const {
                      'eat_healthier': 'Eat Healthier',
                      'reduce_waste': 'Reduce Waste',
                      'learn_to_cook': 'Learn to Cook',
                      'save_time': 'Save Time',
                      'save_money': 'Save Money',
                    }.entries)
                      _profilePill(
                        entry.value,
                        _goals.contains(entry.key),
                        () => setState(() => _goals.contains(entry.key)
                            ? _goals.remove(entry.key)
                            : _goals.add(entry.key)),
                      ),
                  ],
                ),
              ],
            ),
            _ProfileSectionCard(
              title: 'Cooking preferences',
              children: [
                const _PreferenceLabel('Spice level'),
                Wrap(spacing: 8, runSpacing: 8, children: [
                  for (final entry in const {'mild': 'Mild', 'medium': 'Medium', 'hot': 'Hot'}.entries)
                    _profilePill(entry.value, _spiceLevel == entry.key,
                        () => setState(() => _spiceLevel = entry.key)),
                ]),
                const SizedBox(height: 14),
                const _PreferenceLabel('Oil preference'),
                Wrap(spacing: 8, runSpacing: 8, children: [
                  for (final entry in const {'low': 'Low', 'medium': 'Medium', 'high': 'High'}.entries)
                    _profilePill(entry.value, _oilLevel == entry.key,
                        () => setState(() => _oilLevel = entry.key)),
                ]),
                const SizedBox(height: 14),
                const _PreferenceLabel('Salt preference'),
                Wrap(spacing: 8, runSpacing: 8, children: [
                  for (final entry in const {'low': 'Low', 'medium': 'Medium', 'high': 'High'}.entries)
                    _profilePill(entry.value, _saltLevel == entry.key,
                        () => setState(() => _saltLevel = entry.key)),
                ]),
                const SizedBox(height: 14),
                const _PreferenceLabel('Maximum cooking time'),
                Wrap(spacing: 8, runSpacing: 8, children: [
                  for (final entry in const {20: '20 min', 30: '30 min', 45: '45 min', 60: '60 min', 90: '90 min'}.entries)
                    _profilePill(entry.value, _maxPrepTime == entry.key,
                        () => setState(() => _maxPrepTime = entry.key)),
                ]),
              ],
            ),
            _ProfileSectionCard(
              title: 'Notifications & health',
              padding: EdgeInsets.zero,
              children: [
                SwitchListTile(
                  value: _dailyMealReminders,
                  onChanged: (value) =>
                      setState(() => _dailyMealReminders = value),
                  title: const Text('Daily meal reminders'),
                ),
                const Divider(height: 1),
                SwitchListTile(
                  value: _notifications,
                  onChanged: (value) =>
                      setState(() => _notifications = value),
                  title: const Text('Expiry & low-stock alerts'),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 4, 16, 12),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Expiring-soon threshold · $_warningDays days',
                        style: const TextStyle(fontWeight: FontWeight.w700),
                      ),
                      Slider(
                        value: _warningDays.toDouble(),
                        min: 1,
                        max: 14,
                        divisions: 13,
                        label: '$_warningDays days',
                        onChanged: (value) =>
                            setState(() => _warningDays = value.round()),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            _ProfileSectionCard(
              title: 'Account',
              padding: EdgeInsets.zero,
              children: [
                ListTile(
                  leading: const Icon(Icons.lock_outline),
                  title: const Text('Change password'),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: context.watch<AuthViewModel>().isLoading
                      ? null
                      : _changePassword,
                ),
                const Divider(height: 1),
                ListTile(
                  iconColor: AppColors.red,
                  textColor: AppColors.red,
                  leading: const Icon(Icons.logout),
                  title: const Text('Log out'),
                  onTap: () => context.read<AuthViewModel>().signOut(),
                ),
              ],
            ),
          ],
        ),
      ),
      ),
    );
  }
}

Widget _profilePill(String label, bool selected, VoidCallback onTap) =>
    ChoiceChip(
      label: Text(label),
      selected: selected,
      onSelected: (_) => onTap(),
      showCheckmark: true,
      checkmarkColor: const Color(0xFF176B3A),
      selectedColor: const Color(0xFFDDF2E3),
      backgroundColor: const Color(0xFFF3F4F1),
      side: BorderSide.none,
      shape: const StadiumBorder(),
      labelStyle: TextStyle(
        color: selected ? const Color(0xFF176B3A) : const Color(0xFF525B53),
        fontWeight: FontWeight.w600,
      ),
    );

class _PreferenceLabel extends StatelessWidget {
  const _PreferenceLabel(this.text);
  final String text;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(bottom: 8),
        child: Text(
          text,
          style: const TextStyle(fontWeight: FontWeight.w800),
        ),
      );
}

class _ProfileSectionCard extends StatelessWidget {
  const _ProfileSectionCard({
    required this.title,
    required this.children,
    this.subtitle,
    this.padding = const EdgeInsets.all(16),
  });

  final String title;
  final String? subtitle;
  final List<Widget> children;
  final EdgeInsetsGeometry padding;

  @override
  Widget build(BuildContext context) => Container(
        margin: const EdgeInsets.only(bottom: 14),
        decoration: BoxDecoration(
          color: AppColors.paper,
          borderRadius: BorderRadius.circular(20),
        ),
        child: Padding(
          padding: padding,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (padding != EdgeInsets.zero)
                Padding(
                  padding: const EdgeInsets.only(bottom: 12),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        title,
                        style: const TextStyle(
                          fontSize: 17,
                          fontWeight: FontWeight.w900,
                        ),
                      ),
                      if (subtitle != null) ...[
                        const SizedBox(height: 3),
                        Text(
                          subtitle!,
                          style: const TextStyle(
                            color: AppColors.muted,
                            fontSize: 12,
                          ),
                        ),
                      ],
                    ],
                  ),
                )
              else
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
                  child: Text(
                    title,
                    style: const TextStyle(
                      fontSize: 17,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                ),
              ...children,
            ],
          ),
        ),
      );
}
