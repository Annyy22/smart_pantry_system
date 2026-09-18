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
  final _bio = TextEditingController();
  Uint8List? _photo;
  String _photoExtension = 'jpg';
  final _allergies = TextEditingController();
  final _restrictions = TextEditingController();
  final _favoriteFoods = TextEditingController();
  final _dislikedFoods = TextEditingController();
  bool _initialized = false;
  final bool _editing = true;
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
    _bio.text = (profile.preferences['bio'] ?? '').toString();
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
      preferences: {...current.preferences, 'bio': _bio.text.trim()},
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

  @override
  void dispose() {
    _name.dispose();
    _bio.dispose();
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
        title: const Text('Edit profile'),
        actions: [
          TextButton(
            onPressed: vm.isLoading ? null : () => _save(profile),
            child: Text(vm.isLoading ? 'Saving…' : 'Done'),
          ),
        ],
      ),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(18, 10, 18, 32),
          children: [
            Center(
              child: Column(
                children: [
                  CircleAvatar(
                    radius: 48,
                    backgroundColor: AppColors.peach,
                    backgroundImage: _photo != null
                        ? MemoryImage(_photo!)
                        : (profile.avatarUrl?.isNotEmpty == true
                              ? NetworkImage(profile.avatarUrl!)
                              : null),
                    child:
                        _photo == null && profile.avatarUrl?.isNotEmpty != true
                        ? const Icon(Icons.person, size: 46)
                        : null,
                  ),
                  TextButton(
                    onPressed: vm.isLoading
                        ? null
                        : () async {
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
                                showError(
                                  context,
                                  'Choose a photo smaller than 5 MB.',
                                );
                                return;
                              }
                              setState(() {
                                _photo = bytes;
                                _photoExtension = image.name.split('.').last;
                              });
                            } catch (error) {
                              if (mounted)
                                showError(
                                  context,
                                  'Could not open this photo. Please choose another image.',
                                );
                            }
                          },
                    child: const Text('Change profile photo'),
                  ),
                ],
              ),
            ),
            TextField(
              controller: _bio,
              maxLength: 150,
              maxLines: 3,
              decoration: const InputDecoration(
                labelText: 'Bio',
                hintText: 'Tell us about yourself',
              ),
            ),
            if (_editing) ...[
              const SizedBox(height: 20),
              const SectionTitle('Edit Profile'),
              const SizedBox(height: 6),
              const Text(
                'Update your personal, dietary and cooking preferences.',
                style: TextStyle(color: AppColors.muted),
              ),
              const SizedBox(height: 20),
              const SectionTitle('Personal information'),
              const SizedBox(height: 10),
              TextField(
                controller: _name,
                decoration: const InputDecoration(labelText: 'Display name'),
              ),
              const SizedBox(height: 20),
              const SectionTitle('Food allergies & preferences'),
              const SizedBox(height: 10),
              TextField(
                controller: _allergies,
                decoration: const InputDecoration(
                  labelText: 'Allergies',
                  helperText: 'Separate values with commas',
                ),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: _restrictions,
                decoration: const InputDecoration(
                  labelText: 'Dietary restrictions',
                  helperText: 'Example: halal, vegan, gluten-free',
                ),
              ),
              const SizedBox(height: 12),
              SegmentedButton<String>(
                segments: const [
                  ButtonSegment(
                    value: 'omnivore',
                    icon: Icon(Icons.restaurant),
                    label: Text('Omnivore'),
                  ),
                  ButtonSegment(
                    value: 'vegetarian',
                    icon: Icon(Icons.eco_outlined),
                    label: Text('Vegetarian'),
                  ),
                ],
                selected: {_dietaryLifestyle},
                onSelectionChanged: (values) =>
                    setState(() => _dietaryLifestyle = values.first),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: _favoriteFoods,
                decoration: const InputDecoration(
                  labelText: 'Favorite foods',
                  helperText: 'Separate values with commas',
                ),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: _dislikedFoods,
                decoration: const InputDecoration(
                  labelText: 'Foods you dislike',
                  helperText: 'Separate values with commas',
                ),
              ),
              const SizedBox(height: 16),
              const Text(
                'Preferred cuisines',
                style: TextStyle(fontWeight: FontWeight.w700),
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                children:
                    [
                      'Malaysian',
                      'Chinese',
                      'Indian',
                      'Italian',
                      'Japanese',
                    ].map((value) {
                      return FilterChip(
                        label: Text(value),
                        selected: _cuisines.contains(value),
                        onSelected: (selected) => setState(
                          () => selected
                              ? _cuisines.add(value)
                              : _cuisines.remove(value),
                        ),
                      );
                    }).toList(),
              ),
              const SizedBox(height: 14),
              const Text(
                'Preferred meal types',
                style: TextStyle(fontWeight: FontWeight.w700),
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                children: ['breakfast', 'lunch', 'dinner', 'snack'].map((
                  value,
                ) {
                  return FilterChip(
                    label: Text(value),
                    selected: _meals.contains(value),
                    onSelected: (selected) => setState(
                      () => selected ? _meals.add(value) : _meals.remove(value),
                    ),
                  );
                }).toList(),
              ),
              const SizedBox(height: 20),
              const SectionTitle('Health goal'),
              const SizedBox(height: 10),
              DropdownButtonFormField<String>(
                initialValue: _goal,
                decoration: const InputDecoration(labelText: 'Primary goal'),
                items:
                    const {
                          'weight_loss': 'Eat healthier',
                          'muscle_gain': 'Gain muscle',
                          'maintenance': 'Maintain health',
                          'low_fat': 'Lower fat intake',
                        }.entries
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
              const SizedBox(height: 12),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children:
                    const {
                      'eat_healthier': 'Eat Healthier',
                      'save_money': 'Save Money',
                      'reduce_waste': 'Reduce Waste',
                      'learn_to_cook': 'Learn to Cook',
                      'save_time': 'Save Time',
                    }.entries.map((entry) {
                      return FilterChip(
                        label: Text(entry.value),
                        selected: _goals.contains(entry.key),
                        onSelected: (selected) => setState(
                          () => selected
                              ? _goals.add(entry.key)
                              : _goals.remove(entry.key),
                        ),
                      );
                    }).toList(),
              ),
              const SizedBox(height: 20),
              const SectionTitle('Cooking preferences'),
              const SizedBox(height: 10),
              Row(
                children: [
                  Expanded(
                    child: DropdownButtonFormField<String>(
                      initialValue: _spiceLevel,
                      decoration: const InputDecoration(labelText: 'Spice'),
                      items: const [
                        DropdownMenuItem(value: 'mild', child: Text('Mild')),
                        DropdownMenuItem(
                          value: 'medium',
                          child: Text('Medium'),
                        ),
                        DropdownMenuItem(value: 'hot', child: Text('Hot')),
                      ],
                      onChanged: (value) =>
                          setState(() => _spiceLevel = value ?? 'medium'),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: DropdownButtonFormField<String>(
                      initialValue: _oilLevel,
                      decoration: const InputDecoration(labelText: 'Oil'),
                      items: const [
                        DropdownMenuItem(value: 'low', child: Text('Low')),
                        DropdownMenuItem(
                          value: 'medium',
                          child: Text('Medium'),
                        ),
                        DropdownMenuItem(value: 'high', child: Text('High')),
                      ],
                      onChanged: (value) =>
                          setState(() => _oilLevel = value ?? 'medium'),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: DropdownButtonFormField<String>(
                      initialValue: _saltLevel,
                      decoration: const InputDecoration(labelText: 'Salt'),
                      items: const [
                        DropdownMenuItem(value: 'low', child: Text('Low')),
                        DropdownMenuItem(
                          value: 'medium',
                          child: Text('Medium'),
                        ),
                        DropdownMenuItem(value: 'high', child: Text('High')),
                      ],
                      onChanged: (value) =>
                          setState(() => _saltLevel = value ?? 'medium'),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              DropdownButtonFormField<int>(
                initialValue: _maxPrepTime,
                decoration: const InputDecoration(
                  labelText: 'Maximum total time',
                ),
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
              const SizedBox(height: 14),
              Text(
                _servingPreference == 6
                    ? 'Household size: 6+ people'
                    : 'Household size: $_servingPreference ${_servingPreference == 1 ? 'person' : 'people'}',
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
              const SizedBox(height: 20),
              const SectionTitle('Notification preferences'),
              const SizedBox(height: 10),
              Card(
                child: Column(
                  children: [
                    SwitchListTile(
                      value: _healthConnect,
                      onChanged: (value) =>
                          setState(() => _healthConnect = value),
                      title: const Text('Health Connect'),
                      subtitle: const Text(
                        'Sync activity for tailored nutrition',
                      ),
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
                    ListTile(
                      title: const Text('Expiring-soon threshold'),
                      subtitle: Slider(
                        value: _warningDays.toDouble(),
                        min: 1,
                        max: 14,
                        divisions: 13,
                        label: '$_warningDays days',
                        onChanged: (value) =>
                            setState(() => _warningDays = value.round()),
                      ),
                      trailing: Text('$_warningDays days'),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 22),
              FilledButton.icon(
                onPressed: vm.isLoading ? null : () => _save(profile),
                icon: const Icon(Icons.save_outlined),
                label: Text(vm.isLoading ? 'Saving…' : 'Save profile'),
              ),
            ],
            const SizedBox(height: 22),
            const SectionTitle('Account Settings'),
            const SizedBox(height: 10),
            OutlinedButton.icon(
              onPressed: context.watch<AuthViewModel>().isLoading
                  ? null
                  : _changePassword,
              icon: const Icon(Icons.security_outlined),
              label: const Text('Privacy & Security'),
            ),
            const SizedBox(height: 10),
            OutlinedButton.icon(
              style: OutlinedButton.styleFrom(foregroundColor: AppColors.red),
              onPressed: () => context.read<AuthViewModel>().signOut(),
              icon: const Icon(Icons.logout),
              label: const Text('Log Out'),
            ),
          ],
        ),
      ),
    );
  }
}
