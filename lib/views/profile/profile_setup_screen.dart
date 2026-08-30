import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/theme/app_theme.dart';
import '../../data/models/models.dart';
import '../../viewmodels/viewmodels.dart';
import '../widgets/common_widgets.dart';

class ProfileSetupScreen extends StatefulWidget {
  const ProfileSetupScreen({super.key, required this.onCompleted});

  final VoidCallback onCompleted;

  @override
  State<ProfileSetupScreen> createState() => _ProfileSetupScreenState();
}

class _ProfileSetupScreenState extends State<ProfileSetupScreen> {
  final _pageController = PageController();
  final _name = TextEditingController();
  final _allergies = TextEditingController();
  final _restrictions = TextEditingController();
  final Set<String> _cuisines = {};
  final Set<String> _meals = {};

  bool _initialized = false;
  int _step = 0;
  String _healthGoal = 'maintenance';
  int _maxPrepTime = 60;
  int _warningDays = 3;
  bool _notifications = true;

  static const _cuisineOptions = [
    'Malaysian',
    'Chinese',
    'Indian',
    'Italian',
    'Japanese',
    'Korean',
    'Western',
  ];

  static const _mealOptions = [
    'breakfast',
    'lunch',
    'dinner',
    'snack',
  ];

  void _initialize(Profile profile) {
    if (_initialized) return;
    _initialized = true;
    _name.text = profile.displayName;
    _allergies.text = profile.allergies.join(', ');
    _restrictions.text = profile.dietaryRestrictions.join(', ');
    _cuisines.addAll(profile.preferredCuisines);
    _meals.addAll(profile.preferredMealTypes);
    _healthGoal = profile.healthGoal;
    _maxPrepTime = profile.maxPrepTime;
    _warningDays = profile.expiryWarningDays;
    _notifications = profile.notificationEnabled;
  }

  List<String> _asList(String text) => text
      .split(',')
      .map((value) => value.trim())
      .where((value) => value.isNotEmpty)
      .toList();

  void _next() {
    if (_step == 0 && _name.text.trim().length < 2) {
      showError(context, 'Please enter your display name.');
      return;
    }
    setState(() => _step += 1);
    _pageController.animateToPage(
      _step,
      duration: const Duration(milliseconds: 260),
      curve: Curves.easeOut,
    );
  }

  void _back() {
    setState(() => _step -= 1);
    _pageController.animateToPage(
      _step,
      duration: const Duration(milliseconds: 260),
      curve: Curves.easeOut,
    );
  }

  Future<void> _finish(Profile current) async {
    final profile = Profile(
      id: current.id,
      displayName: _name.text.trim(),
      avatarUrl: current.avatarUrl,
      allergies: _asList(_allergies.text),
      dietaryRestrictions: _asList(_restrictions.text),
      preferredCuisines: _cuisines.toList(),
      preferredMealTypes: _meals.toList(),
      healthGoal: _healthGoal,
      expiryWarningDays: _warningDays,
      notificationEnabled: _notifications,
      healthConnectEnabled: current.healthConnectEnabled,
      maxPrepTime: _maxPrepTime,
    );
    final vm = context.read<ProfileViewModel>();
    final completed = await vm.completeOnboarding(profile);
    if (!mounted) return;
    if (completed) {
      widget.onCompleted();
    } else {
      showError(context, vm.error);
    }
  }

  @override
  void dispose() {
    _pageController.dispose();
    _name.dispose();
    _allergies.dispose();
    _restrictions.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final vm = context.watch<ProfileViewModel>();
    final profile = vm.profile;
    if (profile == null) {
      return Scaffold(
        body: Center(
          child: vm.isLoading
              ? const CircularProgressIndicator()
              : FilledButton(
                  onPressed: vm.load,
                  child: const Text('Load profile setup'),
                ),
        ),
      );
    }
    _initialize(profile);

    return Scaffold(
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 560),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(22, 18, 22, 24),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const BrandMark(),
                  const SizedBox(height: 18),
                  Row(
                    children: List.generate(
                      3,
                      (index) => Expanded(
                        child: AnimatedContainer(
                          duration: const Duration(milliseconds: 200),
                          height: 6,
                          margin: EdgeInsets.only(right: index == 2 ? 0 : 8),
                          decoration: BoxDecoration(
                            color: index <= _step
                                ? AppColors.primary
                                : AppColors.peach,
                            borderRadius: BorderRadius.circular(20),
                          ),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 10),
                  Text(
                    'Step ${_step + 1} of 3',
                    textAlign: TextAlign.right,
                    style: const TextStyle(color: AppColors.muted),
                  ),
                  const SizedBox(height: 12),
                  Expanded(
                    child: PageView(
                      controller: _pageController,
                      physics: const NeverScrollableScrollPhysics(),
                      children: [
                        _FoodProfileStep(
                          name: _name,
                          allergies: _allergies,
                          restrictions: _restrictions,
                        ),
                        _MealPreferencesStep(
                          cuisines: _cuisines,
                          meals: _meals,
                          onChanged: () => setState(() {}),
                        ),
                        _LifestyleStep(
                          healthGoal: _healthGoal,
                          maxPrepTime: _maxPrepTime,
                          warningDays: _warningDays,
                          notifications: _notifications,
                          onGoalChanged: (value) =>
                              setState(() => _healthGoal = value),
                          onPrepTimeChanged: (value) =>
                              setState(() => _maxPrepTime = value),
                          onWarningDaysChanged: (value) =>
                              setState(() => _warningDays = value),
                          onNotificationsChanged: (value) =>
                              setState(() => _notifications = value),
                        ),
                      ],
                    ),
                  ),
                  if (vm.error != null) ...[
                    const SizedBox(height: 8),
                    Text(
                      vm.error!,
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        color: Theme.of(context).colorScheme.error,
                      ),
                    ),
                  ],
                  const SizedBox(height: 14),
                  Row(
                    children: [
                      if (_step > 0)
                        Expanded(
                          child: OutlinedButton(
                            onPressed: vm.isLoading ? null : _back,
                            child: const Text('Back'),
                          ),
                        ),
                      if (_step > 0) const SizedBox(width: 12),
                      Expanded(
                        flex: 2,
                        child: FilledButton(
                          onPressed: vm.isLoading
                              ? null
                              : _step == 2
                                  ? () => _finish(profile)
                                  : _next,
                          child: Text(
                            vm.isLoading
                                ? 'Saving…'
                                : _step == 2
                                    ? 'Complete setup'
                                    : 'Continue',
                          ),
                        ),
                      ),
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
}

class _FoodProfileStep extends StatelessWidget {
  const _FoodProfileStep({
    required this.name,
    required this.allergies,
    required this.restrictions,
  });

  final TextEditingController name;
  final TextEditingController allergies;
  final TextEditingController restrictions;

  @override
  Widget build(BuildContext context) => ListView(
        children: [
          const Icon(Icons.person_heart_outlined,
              size: 66, color: AppColors.primary),
          const SizedBox(height: 12),
          Text(
            'Set up your food profile',
            textAlign: TextAlign.center,
            style: Theme.of(context)
                .textTheme
                .headlineSmall
                ?.copyWith(fontWeight: FontWeight.w800),
          ),
          const SizedBox(height: 8),
          const Text(
            'Tell Smart Pantry who you are and which ingredients should be avoided.',
            textAlign: TextAlign.center,
            style: TextStyle(color: AppColors.muted),
          ),
          const SizedBox(height: 24),
          TextField(
            controller: name,
            decoration: const InputDecoration(labelText: 'Display name'),
          ),
          const SizedBox(height: 14),
          TextField(
            controller: allergies,
            decoration: const InputDecoration(
              labelText: 'Food allergies',
              helperText: 'Example: peanuts, shellfish, milk',
            ),
          ),
          const SizedBox(height: 14),
          TextField(
            controller: restrictions,
            decoration: const InputDecoration(
              labelText: 'Dietary lifestyle or restrictions',
              helperText: 'Example: halal, vegetarian, gluten-free',
            ),
          ),
        ],
      );
}

class _MealPreferencesStep extends StatelessWidget {
  const _MealPreferencesStep({
    required this.cuisines,
    required this.meals,
    required this.onChanged,
  });

  final Set<String> cuisines;
  final Set<String> meals;
  final VoidCallback onChanged;

  @override
  Widget build(BuildContext context) => ListView(
        children: [
          const Icon(Icons.restaurant_menu,
              size: 66, color: AppColors.primary),
          const SizedBox(height: 12),
          Text(
            'What do you enjoy eating?',
            textAlign: TextAlign.center,
            style: Theme.of(context)
                .textTheme
                .headlineSmall
                ?.copyWith(fontWeight: FontWeight.w800),
          ),
          const SizedBox(height: 8),
          const Text(
            'Your choices improve personalised recipe recommendations.',
            textAlign: TextAlign.center,
            style: TextStyle(color: AppColors.muted),
          ),
          const SizedBox(height: 26),
          const Text('Preferred cuisines',
              style: TextStyle(fontWeight: FontWeight.w800)),
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: _ProfileSetupScreenState._cuisineOptions.map((value) {
              return FilterChip(
                label: Text(value),
                selected: cuisines.contains(value),
                onSelected: (selected) {
                  selected ? cuisines.add(value) : cuisines.remove(value);
                  onChanged();
                },
              );
            }).toList(),
          ),
          const SizedBox(height: 24),
          const Text('Preferred meal types',
              style: TextStyle(fontWeight: FontWeight.w800)),
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: _ProfileSetupScreenState._mealOptions.map((value) {
              return FilterChip(
                label: Text(value[0].toUpperCase() + value.substring(1)),
                selected: meals.contains(value),
                onSelected: (selected) {
                  selected ? meals.add(value) : meals.remove(value);
                  onChanged();
                },
              );
            }).toList(),
          ),
        ],
      );
}

class _LifestyleStep extends StatelessWidget {
  const _LifestyleStep({
    required this.healthGoal,
    required this.maxPrepTime,
    required this.warningDays,
    required this.notifications,
    required this.onGoalChanged,
    required this.onPrepTimeChanged,
    required this.onWarningDaysChanged,
    required this.onNotificationsChanged,
  });

  final String healthGoal;
  final int maxPrepTime;
  final int warningDays;
  final bool notifications;
  final ValueChanged<String> onGoalChanged;
  final ValueChanged<int> onPrepTimeChanged;
  final ValueChanged<int> onWarningDaysChanged;
  final ValueChanged<bool> onNotificationsChanged;

  @override
  Widget build(BuildContext context) => ListView(
        children: [
          const Icon(Icons.tune, size: 66, color: AppColors.primary),
          const SizedBox(height: 12),
          Text(
            'Personalise your Smart Pantry',
            textAlign: TextAlign.center,
            style: Theme.of(context)
                .textTheme
                .headlineSmall
                ?.copyWith(fontWeight: FontWeight.w800),
          ),
          const SizedBox(height: 24),
          DropdownButtonFormField<String>(
            initialValue: healthGoal,
            decoration: const InputDecoration(labelText: 'Health goal'),
            items: const [
              DropdownMenuItem(
                  value: 'maintenance', child: Text('Maintain health')),
              DropdownMenuItem(
                  value: 'weight_loss', child: Text('Eat healthier')),
              DropdownMenuItem(
                  value: 'muscle_gain', child: Text('Gain muscle')),
              DropdownMenuItem(
                  value: 'low_fat', child: Text('Lower fat intake')),
            ],
            onChanged: (value) =>
                onGoalChanged(value ?? 'maintenance'),
          ),
          const SizedBox(height: 14),
          DropdownButtonFormField<int>(
            initialValue: maxPrepTime,
            decoration:
                const InputDecoration(labelText: 'Maximum cooking time'),
            items: const [
              DropdownMenuItem(value: 20, child: Text('Up to 20 minutes')),
              DropdownMenuItem(value: 30, child: Text('Up to 30 minutes')),
              DropdownMenuItem(value: 45, child: Text('Up to 45 minutes')),
              DropdownMenuItem(value: 60, child: Text('Up to 60 minutes')),
              DropdownMenuItem(value: 90, child: Text('Up to 90 minutes')),
            ],
            onChanged: (value) => onPrepTimeChanged(value ?? 60),
          ),
          const SizedBox(height: 18),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            value: notifications,
            onChanged: onNotificationsChanged,
            title: const Text('Expiry and low-stock notifications'),
          ),
          if (notifications)
            ListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('Warn me before food expires'),
              subtitle: Slider(
                value: warningDays.toDouble(),
                min: 1,
                max: 14,
                divisions: 13,
                label: '$warningDays days',
                onChanged: (value) =>
                    onWarningDaysChanged(value.round()),
              ),
              trailing: Text('$warningDays days'),
            ),
        ],
      );
}
