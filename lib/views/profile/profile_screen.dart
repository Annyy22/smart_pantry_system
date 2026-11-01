import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/theme/app_theme.dart';
import '../../data/models/models.dart';
import '../../viewmodels/viewmodels.dart';
import '../health/health_screen.dart';
import '../widgets/common_widgets.dart';
import 'cooking_history_screen.dart';

Future<void> _openCookingHistory(BuildContext context) async {
  final history = context.read<CookingHistoryViewModel>();
  await history.load();
  if (!context.mounted) return;
  await Navigator.push<void>(
    context,
    MaterialPageRoute(
      builder: (_) => ChangeNotifierProvider.value(
        value: history,
        child: const CookingHistoryScreen(),
      ),
    ),
  );
}

Future<void> _openHealthDashboard(BuildContext context) {
  final health = context.read<HealthViewModel>();
  final profile = context.read<ProfileViewModel>();
  return Navigator.push<void>(
    context,
    MaterialPageRoute(
      builder: (_) => MultiProvider(
        providers: [
          ChangeNotifierProvider.value(value: health),
          ChangeNotifierProvider.value(value: profile),
        ],
        child: const HealthScreen(),
      ),
    ),
  );
}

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
  bool _editing = false;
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
      setState(() => _editing = false);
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
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    IconButton.filledTonal(
                      tooltip: 'Health dashboard',
                      onPressed: () => _openHealthDashboard(context),
                      icon: const Icon(Icons.favorite_outline),
                    ),
                    const SizedBox(width: 8),
                    IconButton.filled(
                      tooltip: _editing ? 'Cancel editing' : 'Edit profile',
                      onPressed: () {
                        if (_editing) {
                          _initialize(profile, force: true);
                        }
                        setState(() => _editing = !_editing);
                      },
                      icon: Icon(_editing ? Icons.close : Icons.edit_outlined),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 20),
        const SectionTitle('Health Dashboard'),
        const SizedBox(height: 10),
        Card(
          child: ListTile(
            leading: CircleAvatar(
              backgroundColor: const Color(0xFFE3F2E8),
              foregroundColor: AppColors.green,
              child: Icon(
                profile.healthConnectEnabled
                    ? Icons.favorite
                    : Icons.favorite_outline,
              ),
            ),
            title: Text(
              profile.healthConnectEnabled
                  ? 'Live health data connected'
                  : 'Health Connect is not connected',
              style: const TextStyle(fontWeight: FontWeight.w800),
            ),
            subtitle: const Text(
              'Steps, burned calories and sleep support tailored nutrition.',
            ),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => _openHealthDashboard(context),
          ),
        ),
        const SizedBox(height: 20),
        const SectionTitle('Cooking'),
        const SizedBox(height: 10),
        Consumer<CookingHistoryViewModel>(
          builder: (context, history, _) => Card(
            child: ListTile(
              leading: const CircleAvatar(
                backgroundColor: AppColors.peach,
                foregroundColor: AppColors.primary,
                child: Icon(Icons.history),
              ),
              title: const Text(
                'Cooking History',
                style: TextStyle(fontWeight: FontWeight.w800),
              ),
              subtitle: Text(
                history.entries.isEmpty
                    ? 'Your confirmed cooked recipes will appear here.'
                    : '${history.entries.length} cooked recipe record${history.entries.length == 1 ? '' : 's'}',
              ),
              trailing: const Icon(Icons.chevron_right),
              onTap: () => _openCookingHistory(context),
            ),
          ),
        ),
        const SizedBox(height: 20),
        const SectionTitle('Nutritional Identity'),
        const SizedBox(height: 10),
        _IdentitySummary(
          icon: Icons.restaurant,
          title: 'Dietary Preference',
          value: profile.dietaryLifestyle,
          detail: profile.dietaryRestrictions.isEmpty
              ? 'Standard varied diet'
              : profile.dietaryRestrictions.join(', '),
        ),
        _IdentitySummary(
          icon: Icons.warning_amber_outlined,
          title: 'Food Allergies',
          value: profile.allergies.isEmpty
              ? 'None'
              : profile.allergies.join(', '),
          detail: profile.allergies.isEmpty
              ? 'No documented triggers'
              : 'Avoid these ingredients in recommendations',
        ),
        _IdentitySummary(
          icon: Icons.track_changes,
          title: 'Health Goals',
          value: profile.healthGoal.replaceAll('_', ' '),
          detail: profile.goals.isEmpty
              ? 'Consistency focus'
              : profile.goals
                  .map((goal) => goal.replaceAll('_', ' '))
                  .join(', '),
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
          children: ['Malaysian', 'Chinese', 'Indian', 'Italian', 'Japanese']
              .map((value) {
                return FilterChip(
                  shape: const StadiumBorder(), side: BorderSide.none,
                  backgroundColor: const Color(0xFFF3F4F1), selectedColor: const Color(0xFFDDF2E3),
                  checkmarkColor: const Color(0xFF176B3A),
                  labelStyle: TextStyle(color: _cuisines.contains(value) ? const Color(0xFF176B3A) : const Color(0xFF525B53), fontWeight: FontWeight.w600),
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
              shape: const StadiumBorder(), side: BorderSide.none,
              backgroundColor: const Color(0xFFF3F4F1), selectedColor: const Color(0xFFDDF2E3),
              checkmarkColor: const Color(0xFF176B3A),
              labelStyle: TextStyle(color: _meals.contains(value) ? const Color(0xFF176B3A) : const Color(0xFF525B53), fontWeight: FontWeight.w600),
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
        const SizedBox(height: 12),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: const {
            'eat_healthier': 'Eat Healthier',
            'save_money': 'Save Money',
            'reduce_waste': 'Reduce Waste',
            'learn_to_cook': 'Learn to Cook',
            'save_time': 'Save Time',
          }.entries.map((entry) {
            return FilterChip(
              shape: const StadiumBorder(), side: BorderSide.none,
              backgroundColor: const Color(0xFFF3F4F1), selectedColor: const Color(0xFFDDF2E3),
              checkmarkColor: const Color(0xFF176B3A),
              labelStyle: TextStyle(color: _goals.contains(entry.key) ? const Color(0xFF176B3A) : const Color(0xFF525B53), fontWeight: FontWeight.w600),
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
                  DropdownMenuItem(value: 'medium', child: Text('Medium')),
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
                  DropdownMenuItem(value: 'medium', child: Text('Medium')),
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
                  DropdownMenuItem(value: 'medium', child: Text('Medium')),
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
                subtitle: const Text('Sync activity for tailored nutrition'),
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
    );
  }
}


class _IdentitySummary extends StatelessWidget {
  const _IdentitySummary({
    required this.icon,
    required this.title,
    required this.value,
    required this.detail,
  });

  final IconData icon;
  final String title;
  final String value;
  final String detail;

  @override
  Widget build(BuildContext context) => Card(
        child: ListTile(
          leading: CircleAvatar(
            backgroundColor: const Color(0xFFFFECDD),
            foregroundColor: AppColors.primary,
            child: Icon(icon),
          ),
          title: Text(title, style: const TextStyle(fontWeight: FontWeight.w800)),
          subtitle: Text(detail, maxLines: 2, overflow: TextOverflow.ellipsis),
          trailing: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 130),
            child: Text(
              value,
              textAlign: TextAlign.right,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                color: AppColors.primary,
                fontWeight: FontWeight.w800,
              ),
            ),
          ),
        ),
      );
}
