import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/theme/app_theme.dart';
import '../../data/models/models.dart';
import '../../viewmodels/viewmodels.dart';
import '../health/health_screen.dart';
import '../widgets/common_widgets.dart';

class ProfileScreen extends StatefulWidget {
  const ProfileScreen({super.key});

  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  final _name = TextEditingController();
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

  void _initialize(Profile profile) {
    if (_initialized) return;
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
    _cuisines.addAll(profile.preferredCuisines);
    _meals.addAll(profile.preferredMealTypes);
    _goals.addAll(profile.goals);
  }

  List<String> _list(String value) => value
      .split(',')
      .map((item) => item.trim())
      .where((item) => item.isNotEmpty)
      .toList();

  Future<void> _save(Profile current) async {
    final value = current.copyWith(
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
    final vm = context.read<ProfileViewModel>();
    final ok = await vm.save(value);
    if (!mounted) return;
    if (ok) {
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
    return ListView(
      padding: const EdgeInsets.fromLTRB(18, 10, 18, 32),
      children: [
        Card(
          child: Padding(
            padding: const EdgeInsets.all(20),
            child: Row(
              children: [
                CircleAvatar(
                  radius: 34,
                  backgroundColor: AppColors.peach,
                  child: Text(
                    profile.displayName.isEmpty
                        ? 'SP'
                        : profile.displayName.substring(0, 1).toUpperCase(),
                    style: const TextStyle(
                      color: AppColors.primary,
                      fontSize: 24,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        profile.displayName.isEmpty
                            ? 'Smart Pantry User'
                            : profile.displayName,
                        style: const TextStyle(
                          fontWeight: FontWeight.w800,
                          fontSize: 19,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        'Goal: ${profile.healthGoal.replaceAll('_', ' ')}',
                        style: const TextStyle(color: AppColors.muted),
                      ),
                    ],
                  ),
                ),
                IconButton.filledTonal(
                  tooltip: 'Health dashboard',
                  onPressed: () => Navigator.push(
                    context,
                    MaterialPageRoute(builder: (_) => const HealthScreen()),
                  ),
                  icon: const Icon(Icons.favorite_outline),
                ),
              ],
            ),
          ),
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
            helperText: 'Example: vegetarian, halal',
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
          children: ['Malaysian', 'Chinese', 'Indian', 'Italian', 'Japanese']
              .map((value) {
                return FilterChip(
                  label: Text(value),
                  selected: _cuisines.contains(value),
                  onSelected: (selected) => setState(
                    () => selected
                        ? _cuisines.add(value)
                        : _cuisines.remove(value),
                  ),
                );
              })
              .toList(),
        ),
        const SizedBox(height: 14),
        const Text(
          'Preferred meal types',
          style: TextStyle(fontWeight: FontWeight.w700),
        ),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          children: ['breakfast', 'lunch', 'dinner', 'snack'].map((value) {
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
          onChanged: (value) => setState(() => _goal = value ?? 'maintenance'),
        ),
        const SizedBox(height: 20),
        const SectionTitle('Cooking preferences'),
        const SizedBox(height: 10),
        DropdownButtonFormField<int>(
          initialValue: _maxPrepTime,
          decoration: const InputDecoration(labelText: 'Maximum total time'),
          items: const [
            DropdownMenuItem(value: 20, child: Text('Up to 20 minutes')),
            DropdownMenuItem(value: 30, child: Text('Up to 30 minutes')),
            DropdownMenuItem(value: 45, child: Text('Up to 45 minutes')),
            DropdownMenuItem(value: 60, child: Text('Up to 60 minutes')),
            DropdownMenuItem(value: 90, child: Text('Up to 90 minutes')),
          ],
          onChanged: (value) => setState(() => _maxPrepTime = value ?? 60),
        ),
        const SizedBox(height: 20),
        const SectionTitle('Notification preferences'),
        const SizedBox(height: 10),
        Card(
          child: Column(
            children: [
              SwitchListTile(
                value: _notifications,
                onChanged: (value) => setState(() => _notifications = value),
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
        const SizedBox(height: 12),
        OutlinedButton.icon(
          onPressed: context.watch<AuthViewModel>().isLoading
              ? null
              : _changePassword,
          icon: const Icon(Icons.password_outlined),
          label: const Text('Change account password'),
        ),
      ],
    );
  }
}
