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
  String _goal = 'maintenance';
  String _dietaryLifestyle = 'omnivore';
  String _spiceLevel = 'medium';
  String _oilLevel = 'medium';
  String _saltLevel = 'medium';
  int _servingPreference = 2;
  bool _dailyMealReminders = true;
  bool _healthConnect = false;
  int _warningDays = 3;
  bool _notifications = true;
  int _maxPrepTime = 60;
  final Set<String> _cuisines = {};
  final Set<String> _meals = {};
  final Set<String> _goals = {};

  void _initialize(Profile profile, {bool force = false}) {
    if (_initialized && !force) return;
    _initialized = true;
    _name.text = profile.displayName;
    _allergies.text = profile.allergies.join(', ');
    _restrictions.text = profile.dietaryRestrictions.join(', ');
    _favoriteFoods.text = profile.favoriteFoods.join(', ');
    _dislikedFoods.text = profile.dislikedFoods.join(', ');
    _goal = profile.healthGoal;
    _dietaryLifestyle = profile.dietaryLifestyle;
    _spiceLevel = profile.spiceLevel;
    _oilLevel = profile.oilLevel;
    _saltLevel = profile.saltLevel;
    _servingPreference = profile.servingPreference.clamp(1, 6).toInt();
    _dailyMealReminders = profile.dailyMealReminders;
    _healthConnect = profile.healthConnectEnabled;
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
      favoriteFoods: _list(_favoriteFoods.text),
      dislikedFoods: _list(_dislikedFoods.text),
      allergies: _list(_allergies.text),
      dietaryRestrictions: _list(_restrictions.text),
      dietaryLifestyle: _dietaryLifestyle,
      preferredCuisines: _cuisines.toList(),
      preferredMealTypes: _meals.toList(),
      goals: _goals.toList(),
      healthGoal: _goal,
      spiceLevel: _spiceLevel,
      oilLevel: _oilLevel,
      saltLevel: _saltLevel,
      expiryWarningDays: _warningDays,
      notificationEnabled: _notifications,
      dailyMealReminders: _dailyMealReminders,
      healthConnectEnabled: _healthConnect,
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
    final key = GlobalKey<FormState>();

    final submitted = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Change password'),
        content: Form(
          key: key,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextFormField(
                controller: current,
                obscureText: true,
                decoration: const InputDecoration(
                  labelText: 'Current password',
                ),
                validator: (value) => (value?.isEmpty ?? true)
                    ? 'Enter your current password'
                    : null,
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: next,
                obscureText: true,
                decoration: const InputDecoration(labelText: 'New password'),
                validator: (value) => (value?.length ?? 0) < 8
                    ? 'Use at least 8 characters'
                    : null,
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: confirmation,
                obscureText: true,
                decoration: const InputDecoration(
                  labelText: 'Confirm new password',
                ),
                validator: (value) =>
                    value != next.text ? 'Passwords do not match' : null,
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () {
              if (key.currentState!.validate()) {
                Navigator.pop(dialogContext, true);
              }
            },
            child: const Text('Change password'),
          ),
        ],
      ),
    );

    if (submitted == true && mounted) {
      final vm = context.read<AuthViewModel>();
      final ok = await vm.changePassword(current.text, next.text);
      if (!mounted) return;
      if (ok) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Password changed successfully.')),
        );
      } else {
        showError(context, vm.error);
      }
    }

    current.dispose();
    next.dispose();
    confirmation.dispose();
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
    return Scaffold(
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
                SegmentedButton<String>(
                  segments: const [
                    ButtonSegment(
                      value: 'omnivore',
                      label: Text('Omnivore'),
                    ),
                    ButtonSegment(
                      value: 'vegetarian',
                      label: Text('Vegetarian'),
                    ),
                  ],
                  selected: {_dietaryLifestyle},
                  onSelectionChanged: (values) =>
                      setState(() => _dietaryLifestyle = values.first),
                ),
                const SizedBox(height: 14),
                TextField(
                  controller: _allergies,
                  decoration: const InputDecoration(
                    labelText: 'Allergies',
                    hintText: 'e.g. peanuts, shellfish',
                  ),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: _restrictions,
                  decoration: const InputDecoration(
                    labelText: 'Dietary restrictions',
                    hintText: 'e.g. halal, gluten-free',
                  ),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: _favoriteFoods,
                  decoration: const InputDecoration(
                    labelText: 'Favorite foods',
                    hintText: 'Separate with commas',
                  ),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: _dislikedFoods,
                  decoration: const InputDecoration(
                    labelText: 'Foods you dislike',
                    hintText: 'Separate with commas',
                  ),
                ),
                const SizedBox(height: 16),
                const _PreferenceLabel('Preferred cuisines'),
                Wrap(
                  spacing: 8,
                  runSpacing: 6,
                  children: [
                    for (final value in const [
                      'Malaysian',
                      'Chinese',
                      'Indian',
                      'Italian',
                      'Japanese',
                    ])
                      FilterChip(
                        label: Text(value),
                        selected: _cuisines.contains(value),
                        onSelected: (selected) => setState(
                          () => selected
                              ? _cuisines.add(value)
                              : _cuisines.remove(value),
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: 14),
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
                      FilterChip(
                        label: Text(value),
                        selected: _meals.contains(value),
                        onSelected: (selected) => setState(
                          () => selected
                              ? _meals.add(value)
                              : _meals.remove(value),
                        ),
                      ),
                  ],
                ),
              ],
            ),
            _ProfileSectionCard(
              title: 'Goals',
              children: [
                DropdownButtonFormField<String>(
                  initialValue: _goal,
                  decoration: const InputDecoration(
                    labelText: 'Primary health goal',
                  ),
                  items: const {
                    'weight_loss': 'Eat healthier',
                    'muscle_gain': 'Gain muscle',
                    'maintenance': 'Maintain health',
                    'low_fat': 'Lower fat intake',
                  }
                      .entries
                      .map(
                        (entry) => DropdownMenuItem(
                          value: entry.key,
                          child: Text(entry.value),
                        ),
                      )
                      .toList(),
                  onChanged: (value) =>
                      setState(() => _goal = value ?? 'maintenance'),
                ),
                const SizedBox(height: 14),
                Wrap(
                  spacing: 8,
                  runSpacing: 6,
                  children: [
                    for (final entry in const {
                      'eat_healthier': 'Eat Healthier',
                      'save_money': 'Save Money',
                      'reduce_waste': 'Reduce Waste',
                      'learn_to_cook': 'Learn to Cook',
                      'save_time': 'Save Time',
                    }.entries)
                      FilterChip(
                        label: Text(entry.value),
                        selected: _goals.contains(entry.key),
                        onSelected: (selected) => setState(
                          () => selected
                              ? _goals.add(entry.key)
                              : _goals.remove(entry.key),
                        ),
                      ),
                  ],
                ),
              ],
            ),
            _ProfileSectionCard(
              title: 'Cooking preferences',
              children: [
                DropdownButtonFormField<String>(
                  initialValue: _spiceLevel,
                  decoration: const InputDecoration(labelText: 'Spice level'),
                  items: const [
                    DropdownMenuItem(value: 'mild', child: Text('Mild')),
                    DropdownMenuItem(value: 'medium', child: Text('Medium')),
                    DropdownMenuItem(value: 'hot', child: Text('Hot')),
                  ],
                  onChanged: (value) =>
                      setState(() => _spiceLevel = value ?? 'medium'),
                ),
                const SizedBox(height: 10),
                DropdownButtonFormField<String>(
                  initialValue: _oilLevel,
                  decoration: const InputDecoration(labelText: 'Oil preference'),
                  items: const [
                    DropdownMenuItem(value: 'low', child: Text('Low')),
                    DropdownMenuItem(value: 'medium', child: Text('Medium')),
                    DropdownMenuItem(value: 'high', child: Text('High')),
                  ],
                  onChanged: (value) =>
                      setState(() => _oilLevel = value ?? 'medium'),
                ),
                const SizedBox(height: 10),
                DropdownButtonFormField<String>(
                  initialValue: _saltLevel,
                  decoration: const InputDecoration(labelText: 'Salt preference'),
                  items: const [
                    DropdownMenuItem(value: 'low', child: Text('Low')),
                    DropdownMenuItem(value: 'medium', child: Text('Medium')),
                    DropdownMenuItem(value: 'high', child: Text('High')),
                  ],
                  onChanged: (value) =>
                      setState(() => _saltLevel = value ?? 'medium'),
                ),
                const SizedBox(height: 10),
                DropdownButtonFormField<int>(
                  initialValue: _maxPrepTime,
                  decoration:
                      const InputDecoration(labelText: 'Maximum cooking time'),
                  items: const [
                    DropdownMenuItem(value: 20, child: Text('Up to 20 minutes')),
                    DropdownMenuItem(value: 30, child: Text('Up to 30 minutes')),
                    DropdownMenuItem(value: 45, child: Text('Up to 45 minutes')),
                    DropdownMenuItem(value: 60, child: Text('Up to 60 minutes')),
                    DropdownMenuItem(value: 90, child: Text('Up to 90 minutes')),
                  ],
                  onChanged: (value) =>
                      setState(() => _maxPrepTime = value ?? 60),
                ),
                const SizedBox(height: 16),
                Text(
                  _servingPreference == 6
                      ? 'Household size · 6+ people'
                      : 'Household size · $_servingPreference ${_servingPreference == 1 ? 'person' : 'people'}',
                  style: const TextStyle(fontWeight: FontWeight.w700),
                ),
                Slider(
                  value: _servingPreference.toDouble(),
                  min: 1,
                  max: 6,
                  divisions: 5,
                  label: _servingPreference == 6 ? '6+' : '$_servingPreference',
                  onChanged: (value) =>
                      setState(() => _servingPreference = value.round()),
                ),
              ],
            ),
            _ProfileSectionCard(
              title: 'Notifications & health',
              padding: EdgeInsets.zero,
              children: [
                SwitchListTile(
                  value: _healthConnect,
                  onChanged: (value) => setState(() => _healthConnect = value),
                  title: const Text('Health Connect'),
                  subtitle:
                      const Text('Sync activity for tailored recommendations'),
                ),
                const Divider(height: 1),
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
    );
  }
}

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
          border: Border.all(color: AppColors.ink, width: 1.5),
          boxShadow: const [
            BoxShadow(
              color: Color(0x1F43251F),
              blurRadius: 0,
              offset: Offset(2, 3),
            ),
          ],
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
